import Foundation
import IOKit

// MARK: - 5-Point Monotonic Adaptive Lux -> Brightness Curve
struct AdaptiveLuxCurve: Codable, Equatable {
    /// 5 logarithmically spaced indoor-to-daylight anchor illuminance levels (Lux)
    static let anchorLux: [Double] = [2.0, 15.0, 60.0, 250.0, 1000.0]
    static let anchorLogLux: [Double] = anchorLux.map { log10($0 + 1.0) }

    /// Unified perceptual brightness curve (0..100%) shared by MacBook Liquid Retina and gamma-calibrated DDC monitors.
    /// External DDC hardware values are mapped via perceptual gamma (1.85), so identical UI % looks visually matched across screens.
    static let defaultExternalAnchors: [Double] = [22.0, 38.0, 56.0, 74.0, 94.0]
    static let defaultBuiltInAnchors: [Double] = [22.0, 38.0, 56.0, 74.0, 94.0]

    var anchors: [Double]

    init(anchors: [Double]) {
        if anchors.count == Self.anchorLux.count {
            self.anchors = anchors
        } else {
            self.anchors = Self.defaultExternalAnchors
        }
    }

    static func defaultExternal() -> AdaptiveLuxCurve {
        AdaptiveLuxCurve(anchors: defaultExternalAnchors)
    }

    static func defaultBuiltIn() -> AdaptiveLuxCurve {
        AdaptiveLuxCurve(anchors: defaultBuiltInAnchors)
    }

    func isCustomized(comparedTo baseline: AdaptiveLuxCurve) -> Bool {
        zip(anchors, baseline.anchors).contains { abs($0 - $1) >= 1.0 }
    }

    /// Smooth C1 cubic Hermite interpolation across the 5 log-lux anchors
    func evaluate(lux: Double) -> Double {
        let x = log10(max(0.0, lux) + 1.0)
        return evaluate(logLux: x)
    }

    func evaluate(logLux x: Double) -> Double {
        let xs = Self.anchorLogLux
        let ys = anchors

        // Below 2 lx: gently taper down toward pitch darkness
        if x <= xs[0] {
            let span = max(0.01, xs[0])
            let t = max(0.0, (xs[0] - x) / span)
            return max(0.0, min(100.0, ys[0] - t * 9.0))
        }

        // Above 1000 lx: gently rise toward full brightness
        if x >= xs[xs.count - 1] {
            let t = min(1.0, (x - xs[xs.count - 1]) / 0.45)
            return max(0.0, min(100.0, ys[ys.count - 1] + t * (100.0 - ys[ys.count - 1]) * 0.85))
        }

        // Locate segment [i, i+1]
        for i in 0..<(xs.count - 1) {
            if x >= xs[i] && x <= xs[i + 1] {
                let u = (x - xs[i]) / (xs[i + 1] - xs[i])
                let smooth = u * u * (3.0 - 2.0 * u) // smoothstep
                return max(0.0, min(100.0, ys[i] + (ys[i + 1] - ys[i]) * smooth))
            }
        }
        return ys.last ?? 75.0
    }

    /// Locally learns a user's manual brightness drag around the current ambient Lux
    /// without disturbing distant lighting zones (dark edits stay dark; bright edits stay bright).
    mutating func learn(atLux lux: Double, targetBrightness: Double) {
        let x = log10(max(0.0, lux) + 1.0)
        let clampedTarget = max(0.0, min(100.0, targetBrightness))
        let currentPred = evaluate(logLux: x)
        let delta = clampedTarget - currentPred
        guard abs(delta) >= 0.5 else { return }

        let xs = Self.anchorLogLux
        let sigma = 0.46 // localized Gaussian kernel in log10(lux+1) space

        // Find nearest anchor index for monotonicity sweep
        var nearestIdx = 0
        var minDist = Double.greatestFiniteMagnitude
        for i in 0..<xs.count {
            let d = abs(x - xs[i])
            if d < minDist {
                minDist = d
                nearestIdx = i
            }
            let weight = exp(-0.5 * pow(d / sigma, 2.0))
            if weight >= 0.08 {
                anchors[i] = max(0.0, min(100.0, (anchors[i] + delta * weight).rounded()))
            }
        }

        // Enforce strict monotonicity outward from the adjusted zone so brighter rooms never dim the screen
        if nearestIdx + 1 < anchors.count {
            for j in (nearestIdx + 1)..<anchors.count {
                if anchors[j] < anchors[j - 1] + 2.0 {
                    anchors[j] = min(100.0, anchors[j - 1] + 2.0)
                }
            }
        }
        if nearestIdx > 0 {
            for j in stride(from: nearestIdx - 1, through: 0, by: -1) {
                if anchors[j] > anchors[j + 1] - 2.0 {
                    anchors[j] = max(0.0, anchors[j + 1] - 2.0)
                }
            }
        }
    }
}

// MARK: - Zero-Permission Hardware Ambient Light Sensor Reader (Apple Silicon + Intel)
final class AmbientLightSensor {
    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef, CFDictionary) -> Void
    private typealias CopyServicesFn = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyEventFn = @convention(c) (CFTypeRef, Int64, UnsafeRawPointer?, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatValueFn = @convention(c) (CFTypeRef, UInt32) -> Double

    private enum Backend {
        case appleSiliconIOHID(client: CFTypeRef)
        case intelLMU(connection: io_connect_t)
        case unavailable
    }

    private var iokitHandle: UnsafeMutableRawPointer?
    private var createClientFn: CreateClientFn?
    private var setMatchingFn: SetMatchingFn?
    private var copyServicesFn: CopyServicesFn?
    private var copyEventFn: CopyEventFn?
    private var getFloatValueFn: GetFloatValueFn?
    private var backend: Backend = .unavailable

    var isAvailable: Bool {
        if case .unavailable = backend { return false }
        return true
    }

    init() {
        setupAppleSiliconIOHID()
        if case .unavailable = backend {
            setupIntelLMU()
        }
    }

    deinit {
        if case .intelLMU(let conn) = backend {
            IOServiceClose(conn)
        }
        if let h = iokitHandle {
            dlclose(h)
        }
    }

    private func setupAppleSiliconIOHID() {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return }
        iokitHandle = handle

        func sym<T>(_ name: String, as type: T.Type) -> T? {
            guard let ptr = dlsym(handle, name) else { return nil }
            return unsafeBitCast(ptr, to: type)
        }

        createClientFn = sym("IOHIDEventSystemClientCreate", as: CreateClientFn.self)
        setMatchingFn = sym("IOHIDEventSystemClientSetMatching", as: SetMatchingFn.self)
        copyServicesFn = sym("IOHIDEventSystemClientCopyServices", as: CopyServicesFn.self)
        copyEventFn = sym("IOHIDServiceClientCopyEvent", as: CopyEventFn.self)
        getFloatValueFn = sym("IOHIDEventGetFloatValue", as: GetFloatValueFn.self)

        guard let createClientFn, let setMatchingFn, let copyServicesFn,
              let clientUnmanaged = createClientFn(kCFAllocatorDefault) else { return }

        let client = clientUnmanaged.takeRetainedValue()
        let matching: [String: Any] = [
            "PrimaryUsagePage": 0xFF00, // kHIDPage_AppleVendor
            "PrimaryUsage": 0x0004      // kHIDUsage_AppleVendor_AmbientLightSensor
        ]
        setMatchingFn(client, matching as CFDictionary)

        if let servicesUnmanaged = copyServicesFn(client) {
            let services = servicesUnmanaged.takeRetainedValue() as [AnyObject]
            if !services.isEmpty {
                backend = .appleSiliconIOHID(client: client)
            }
        }
    }

    private func setupIntelLMU() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleLMUController"))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        var conn: io_connect_t = 0
        if IOServiceOpen(service, mach_task_self_, 0, &conn) == KERN_SUCCESS {
            backend = .intelLMU(connection: conn)
        }
    }

    /// Returns true if a MacBook lid is physically closed (clamshell mode),
    /// in which case the built-in ambient sensor is covered and should not dim external displays.
    func isClamshellClosed() -> Bool {
        let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else { return false }
        defer { IOObjectRelease(rootDomain) }
        if let prop = IORegistryEntryCreateCFProperty(rootDomain, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool {
            return prop
        }
        return false
    }

    /// Reads current ambient illuminance in Lux (returns nil if sensor unavailable or lid closed).
    func readLux(skipClamshellCheck: Bool = false) -> Double? {
        if !skipClamshellCheck && isClamshellClosed() { return nil }

        switch backend {
        case .appleSiliconIOHID(let client):
            guard let copyServicesFn, let copyEventFn, let getFloatValueFn,
                  let servicesUnmanaged = copyServicesFn(client) else { return nil }
            let services = servicesUnmanaged.takeRetainedValue() as [AnyObject]
            for svc in services {
                // kIOHIDEventTypeAmbientLightSensor = 12; field 0xC0000 = calibrated Lux
                if let evtUnmanaged = copyEventFn(svc as CFTypeRef, 12, nil, 0) {
                    let evt = evtUnmanaged.takeRetainedValue()
                    let lux = getFloatValueFn(evt, 0xC0000)
                    if lux.isFinite && lux >= 0 {
                        return lux
                    }
                }
            }
            return nil

        case .intelLMU(let conn):
            var outputs: [UInt64] = [0, 0]
            var count: UInt32 = 2
            let kr = IOConnectCallMethod(conn, 0, nil, 0, nil, 0, &outputs, &count, nil, nil)
            guard kr == KERN_SUCCESS, count >= 2 else { return nil }
            let avgRaw = Double(outputs[0] &+ outputs[1]) / 2.0
            let normalized = max(0.0, avgRaw / 65536.0)
            let lux = pow(normalized, 1.35) * 1.8
            return lux.isFinite ? lux : nil

        case .unavailable:
            return nil
        }
    }
}
