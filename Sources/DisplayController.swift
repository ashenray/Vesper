import Foundation
import AppKit
import IOKit
import IOKit.pwr_mgt
import CoreGraphics

// MARK: - Native DisplayServices Brightness (Built-in + Apple Studio Display / XDR / LG UltraFine)
final class NativeBrightnessService {
    private typealias GetBrFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrFn = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private typealias CanChangeFn = @convention(c) (CGDirectDisplayID) -> Bool

    private let getFn: GetBrFn?
    private let setFn: SetBrFn?
    private let canChangeFn: CanChangeFn?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
        if let g = dlsym(handle, "DisplayServicesGetBrightness"),
           let s = dlsym(handle, "DisplayServicesSetBrightness") {
            getFn = unsafeBitCast(g, to: GetBrFn.self)
            setFn = unsafeBitCast(s, to: SetBrFn.self)
            canChangeFn = dlsym(handle, "DisplayServicesCanChangeBrightness").map {
                unsafeBitCast($0, to: CanChangeFn.self)
            }
        } else {
            getFn = nil; setFn = nil; canChangeFn = nil
        }
    }

    var builtInDisplayID: CGDirectDisplayID? {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        CGGetOnlineDisplayList(16, &ids, &count)
        for i in 0..<Int(count) {
            if CGDisplayIsBuiltin(ids[i]) != 0 { return ids[i] }
        }
        return nil
    }

    func supportsNativeBrightness(_ id: CGDirectDisplayID) -> Bool {
        if let canChangeFn, !canChangeFn(id) { return false }
        return getBrightness(id) != nil
    }

    func getBrightness(_ id: CGDirectDisplayID) -> Float? {
        guard let getFn else { return nil }
        var val: Float = 0
        return getFn(id, &val) == 0 ? val : nil
    }

    func setBrightness(_ id: CGDirectDisplayID, value: Float) {
        guard let setFn else { return }
        _ = setFn(id, max(0, min(1, value)))
    }
}

// MARK: - Per-Display Software Dimmer Overlay (Night Dimmer + Non-DDC Software Fallback)
final class SoftwareDimmer {
    private var windows: [CGDirectDisplayID: NSWindow] = [:]

    func setDimAmount(_ amount: Double, for displayID: CGDirectDisplayID, maxOpacity: Double = 0.65) {
        let clamped = max(0.0, min(maxOpacity, amount))
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if clamped < 0.01 {
                self.windows[displayID]?.orderOut(nil)
                return
            }
            guard let screen = NSScreen.screens.first(where: { s in
                let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
                return id == displayID
            }) else {
                self.windows[displayID]?.orderOut(nil)
                self.windows.removeValue(forKey: displayID)
                return
            }

            if self.windows[displayID] == nil {
                let w = NSWindow(
                    contentRect: screen.frame,
                    styleMask: [.borderless],
                    backing: .buffered,
                    defer: false
                )
                w.isOpaque = false
                w.hasShadow = false
                w.ignoresMouseEvents = true
                w.level = .screenSaver
                w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
                self.windows[displayID] = w
            }
            self.windows[displayID]?.setFrame(screen.frame, display: true)
            self.windows[displayID]?.backgroundColor = NSColor(white: 0.0, alpha: clamped)
            self.windows[displayID]?.orderFrontRegardless()
        }
    }

    func pruneDisconnected(activeIDs: Set<CGDirectDisplayID>) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for (id, win) in self.windows where !activeIDs.contains(id) {
                win.orderOut(nil)
                self.windows.removeValue(forKey: id)
            }
        }
    }

    func clearAll() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for (_, win) in self.windows { win.orderOut(nil) }
            self.windows.removeAll()
        }
    }
}

// MARK: - Keep Awake (Caffeinate via IOPMAssertion)
final class KeepAwakeManager {
    private var assertionID: IOPMAssertionID = 0
    private(set) var isActive = false

    func setActive(_ active: Bool) {
        if active == isActive { return }
        if active {
            let reason = "Vesper Keep Awake" as CFString
            let rc = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &assertionID
            )
            isActive = (rc == kIOReturnSuccess)
        } else {
            if assertionID != 0 {
                IOPMAssertionRelease(assertionID)
                assertionID = 0
            }
            isActive = false
        }
    }

    deinit { setActive(false) }
}

// MARK: - Dynamic Universal HiDPI Resolution Selector
struct DisplayModeCandidate: Equatable {
    let width: Int
    let height: Int
    let pixelWidth: Int
    let pixelHeight: Int
    let refreshRate: Double
    var isHiDPI: Bool { pixelWidth > width }
    var id: String { "\(width)x\(height)" }
}

struct HiDPIResolution: Identifiable, Equatable {
    let width: Int
    let height: Int
    let isHiDPI: Bool
    let refreshRate: Double
    let shortLabel: String
    let hint: String
    var id: String { "\(width)x\(height)" }
}

enum DynamicHiDPI {
    /// Selects up to `maxCount` clean, evenly distributed HiDPI (or native fallback) presets
    /// for ANY display (4K, 5K, 2K, 1080p, 16:10, 21:9 ultrawide, portrait, or any MacBook/iMac).
    static func selectPresets(
        from allModes: [DisplayModeCandidate],
        current: DisplayModeCandidate,
        isBuiltIn: Bool,
        maxCount: Int
    ) -> [HiDPIResolution] {
        guard !allModes.isEmpty, current.height > 0 else { return [] }

        let targetAspect = Double(current.width) / Double(current.height)
        let isPortrait = current.height > current.width

        // Determine true physical resolution matching orientation (avoid HiDPI 2x oversampled backing widths like 6016 on 4K!)
        let orientedModes = allModes.filter { ($0.height > $0.width) == isPortrait }
        let native1xW = orientedModes.filter { !$0.isHiDPI }.map(\.width).max()
        let maxHiDPIW = orientedModes.filter { $0.isHiDPI }.map(\.width).max()

        // Match aspect ratio tightly (within 3.5%) so notched MacBooks keep full height & ultrawides keep 21:9
        let aspectMatched = orientedModes.filter { m in
            guard m.height > 0 else { return false }
            let r = Double(m.width) / Double(m.height)
            return abs(r - targetAspect) / targetAspect < 0.035
        }
        let pool = aspectMatched.isEmpty ? orientedModes : aspectMatched

        // Deduplicate by logical (width, height), keeping highest refresh rate and preferring HiDPI
        var bestBySize: [String: DisplayModeCandidate] = [:]
        for m in pool {
            if let existing = bestBySize[m.id] {
                if m.isHiDPI != existing.isHiDPI {
                    if m.isHiDPI { bestBySize[m.id] = m }
                } else if m.refreshRate > existing.refreshRate + 0.5 {
                    bestBySize[m.id] = m
                } else if abs(m.refreshRate - existing.refreshRate) <= 0.5 && m.pixelWidth > existing.pixelWidth {
                    bestBySize[m.id] = m
                }
            } else {
                bestBySize[m.id] = m
            }
        }

        // For built-in notched displays, deduplicate by width keeping the tallest (full-screen notched) height
        var candidates: [DisplayModeCandidate]
        if isBuiltIn {
            var bestByWidth: [Int: DisplayModeCandidate] = [:]
            for m in bestBySize.values {
                if let ex = bestByWidth[m.width] {
                    if m.height > ex.height { bestByWidth[m.width] = m }
                } else {
                    bestByWidth[m.width] = m
                }
            }
            candidates = Array(bestByWidth.values)
        } else {
            candidates = Array(bestBySize.values)
        }

        // Respect high-refresh displays (120Hz / 144Hz / 240Hz): prefer modes near the display's max refresh
        let maxHz = candidates.map(\.refreshRate).max() ?? 60.0
        if maxHz >= 59.0 {
            let highHz = candidates.filter { $0.refreshRate >= max(59.0, maxHz - 2.0) || $0.refreshRate == 0 }
            if highHz.count >= 2 { candidates = highHz }
        }

        // Prefer HiDPI modes when at least 2 usable HiDPI modes exist; otherwise allow native 1x too
        let minUsefulW: Int = {
            if isBuiltIn {
                if let mh = maxHiDPIW { return max(1024, Int(Double(mh) * 0.70)) }
                return 1024
            }
            if let n1 = native1xW {
                let ratio = n1 >= 5000 ? 0.39 : 0.49
                return max(isPortrait ? 900 : 1200, Int(Double(n1) * ratio))
            }
            if let mh = maxHiDPIW {
                return max(isPortrait ? 900 : 1200, Int(Double(mh) * 0.62))
            }
            return 1200
        }()

        let hidpiUsable = candidates
            .filter { $0.isHiDPI && $0.width >= minUsefulW }
            .sorted { $0.width < $1.width }

        var working: [DisplayModeCandidate]
        if hidpiUsable.count >= 2 {
            working = hidpiUsable
            // Always offer native 1x resolution (e.g. 3840×2160 on 4K, 3440×1440 on UW) at the top end of the dropdown
            if !isBuiltIn && working.count < maxCount, let n1 = native1xW {
                if let native1x = candidates.first(where: { !$0.isHiDPI && $0.width == n1 && $0.width > (working.last?.width ?? 0) }) {
                    working.append(native1x)
                }
            }
        } else {
            working = candidates
                .filter { $0.width >= minUsefulW }
                .sorted { $0.width < $1.width }
        }

        if working.isEmpty {
            working = candidates.sorted { $0.width < $1.width }
        }
        guard !working.isEmpty else { return [] }

        // Pick up to `maxCount` evenly spaced resolutions while anchoring min, max, and current
        var chosen: [DisplayModeCandidate]
        if working.count <= maxCount {
            chosen = working
        } else if isBuiltIn {
            // For MacBook built-in screens, prefer the top `maxCount` (Larger Text -> Default -> More Space)
            chosen = Array(working.suffix(maxCount))
        } else {
            // Evenly sample across working[0 ... count-1] (e.g., on 4K [1920, 2048, 2304, 2560, 3008] -> [1920, 2304, 2560, 3008])
            var indices = [0, working.count - 1]
            let innerSlots = maxCount - 2
            if innerSlots > 0 {
                // Anchor near 2/3 & 1/2 (classic macOS scaled sweet spots)
                for s in 1...innerSlots {
                    let t = Double(s) / Double(innerSlots + 1)
                    // Slight upward bias (t^0.85) favors 2304/2560 over cramped 2048 on 4K
                    let biased = pow(t, 0.85)
                    let idx = Int((biased * Double(working.count - 1)).rounded())
                    if !indices.contains(idx) { indices.append(idx) }
                }
                var cursor = working.count - 2
                while indices.count < maxCount && cursor > 0 {
                    if !indices.contains(cursor) { indices.append(cursor) }
                    cursor -= 1
                }
            }
            indices.sort()
            chosen = indices.map { working[$0] }
        }

        // Ensure current active mode is represented if it exists in `working`
        if !chosen.contains(where: { $0.id == current.id }),
           let curMatch = working.first(where: { $0.id == current.id }) {
            if chosen.count < maxCount {
                chosen.append(curMatch)
            } else {
                // Replace nearest neighbor (not endpoints unless current is outside)
                let replaceIdx = chosen.indices.min(by: {
                    abs(chosen[$0].width - curMatch.width) < abs(chosen[$1].width - curMatch.width)
                }) ?? 0
                chosen[replaceIdx] = curMatch
            }
            chosen.sort { $0.width < $1.width }
        }

        return chosen.map { m in
            let label = "\(m.width)×\(m.height)"
            let hzStr = m.refreshRate >= 1 ? " · \(Int(m.refreshRate.rounded()))Hz" : ""
            let hiStr = m.isHiDPI ? " HiDPI" : ""
            let hint = "\(label)\(hiStr)\(hzStr)"
            return HiDPIResolution(
                width: m.width,
                height: m.height,
                isHiDPI: m.isHiDPI,
                refreshRate: m.refreshRate,
                shortLabel: label,
                hint: hint
            )
        }
    }

    static func discover(for displayID: CGDirectDisplayID, isBuiltIn: Bool, maxCount: Int) -> (modes: [HiDPIResolution], activeID: String?, activeLabel: String?) {
        guard let cur = CGDisplayCopyDisplayMode(displayID) else { return ([], nil, nil) }
        let curCand = DisplayModeCandidate(
            width: cur.width,
            height: cur.height,
            pixelWidth: cur.pixelWidth,
            pixelHeight: cur.pixelHeight,
            refreshRate: cur.refreshRate
        )
        let activeLabel = "\(cur.width)×\(cur.height)"
        let opts = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        guard let cgModes = CGDisplayCopyAllDisplayModes(displayID, opts) as? [CGDisplayMode] else {
            return ([], curCand.id, activeLabel)
        }
        let all = cgModes.map {
            DisplayModeCandidate(
                width: $0.width,
                height: $0.height,
                pixelWidth: $0.pixelWidth,
                pixelHeight: $0.pixelHeight,
                refreshRate: $0.refreshRate
            )
        }
        let presets = selectPresets(from: all, current: curCand, isBuiltIn: isBuiltIn, maxCount: maxCount)
        return (presets, curCand.id, activeLabel)
    }
}

// MARK: - Models
enum ExternalControlBackend: Equatable {
    case nativeDisplayServices   // Apple Studio Display, Pro Display XDR, LG UltraFine
    case ddc                     // Standard external monitors (Dell, LG, BenQ, ASUS, EIZO, Samsung...)
    case softwareFallback        // Non-DDC monitors, TVs, projectors, M1 HDMI

    var badgeText: String {
        switch self {
        case .nativeDisplayServices: return L("backend.native")
        case .ddc: return L("ddc.connected")
        case .softwareFallback: return L("backend.soft")
        }
    }

    var isHardware: Bool {
        self != .softwareFallback
    }
}

struct ExternalDisplayState: Identifiable, Equatable {
    let id: CGDirectDisplayID
    var name: String
    var backend: ExternalControlBackend
    var brightness: Double = 75
    var brightnessMax: UInt16 = 100
    var contrast: Double = 70
    var contrastMax: UInt16 = 100
    var supportsContrast: Bool = false
    var availableInputs: [MonitorInputSource] = []
    var activeInput: UInt16? = nil
    var availableResolutions: [HiDPIResolution] = []
    var activeResolutionID: String? = nil
    var activeResolutionLabel: String? = nil
}

struct ScenePreset: Identifiable {
    let id: String
    let nameKey: String
    let icon: String
    let brightness: Double
    let contrast: Double
    let extraDim: Double
    var name: String { L(nameKey) }
}

// MARK: - Main Observable Universal Controller
final class DisplayController: ObservableObject {
    static let presets: [ScenePreset] = [
        ScenePreset(id: "office",  nameKey: "preset.office",  icon: "sun.max.fill",      brightness: 75, contrast: 70, extraDim: 0),
        ScenePreset(id: "reading", nameKey: "preset.reading", icon: "book.fill",         brightness: 52, contrast: 65, extraDim: 0),
        ScenePreset(id: "cinema",  nameKey: "preset.cinema",  icon: "film.fill",         brightness: 88, contrast: 75, extraDim: 0),
        ScenePreset(id: "night",   nameKey: "preset.night",   icon: "moon.stars.fill",   brightness: 0,  contrast: 55, extraDim: 0.30),
    ]

    /// Maps Apple-aligned perceptual UI brightness (0..100%) <-> linear DDC hardware VCP 0x10.
    /// Aligns linear 27"+ external DDC monitors to the MacBook logarithmic brightness scale so identical UI %
    /// looks visually balanced AND stays numerically synchronized when Sync is enabled.
    private static let ddcPerceptualGamma: Double = 1.85

    static func ddcRaw(fromPerceptual pct: Double, maxVal: UInt16) -> UInt16 {
        let clamped = max(0.0, min(100.0, pct))
        let linear = pow(clamped / 100.0, ddcPerceptualGamma)
        return UInt16((linear * Double(max(1, maxVal))).rounded())
    }

    static func perceptual(fromDDCRaw raw: UInt16, maxVal: UInt16) -> Double {
        let linear = max(0.0, min(1.0, Double(raw) / Double(max(1, maxVal))))
        return (pow(linear, 1.0 / ddcPerceptualGamma) * 100.0).rounded()
    }

    private let ddcManager = UniversalDDCManager()
    private let nativeBrightness = NativeBrightnessService()
    private let dimmer = SoftwareDimmer()
    private let awake = KeepAwakeManager()

    var onStatusIconNeedUpdate: (() -> Void)?

    // Multi-external display support (0, 1, or N displays!)
    @Published var externalDisplays: [ExternalDisplayState] = []
    @Published var selectedAdvancedDisplayID: CGDirectDisplayID? = nil {
        didSet {
            guard isInitialized else { return }
            syncPublishedCurves()
        }
    }
    @Published var extraDim: Double = 0.0 {
        didSet { onStatusIconNeedUpdate?() }
    }

    // Built-in display (MacBook Air / MacBook Pro / iMac; false on Mac mini / Studio / Clamshell)
    @Published var builtInAvailable: Bool = false
    @Published var builtInName: String = L("display.builtin.default")
    @Published var builtInBrightness: Double = 75
    @Published var isBuiltInBlackout: Bool = false {
        didSet {
            onStatusIconNeedUpdate?()
            if isInitialized { syncPublishedCurves() }
        }
    }
    @Published var builtInResolutions: [HiDPIResolution] = []
    @Published var activeBuiltInResolutionID: String? = nil
    @Published var activeBuiltInResolutionLabel: String? = nil

    @Published var activePresetID: String? = nil

    @Published var syncToMac: Bool = UserDefaults.standard.bool(forKey: "syncToMac") {
        didSet {
            guard isInitialized else { return }
            UserDefaults.standard.set(syncToMac, forKey: "syncToMac")
            defer { syncPublishedCurves() }
            guard syncToMac else { return }
            if builtInAvailable && !isBuiltInBlackout && !externalDisplays.isEmpty {
                for disp in externalDisplays {
                    setExternalBrightness(builtInBrightness, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
                }
                HUDWindow.shared.show(
                    icon: "sun.max.fill",
                    title: L("hud.sync.title"),
                    progress: builtInBrightness / 100.0,
                    subtitle: "\(Int(builtInBrightness))%"
                )
            } else if externalDisplays.count >= 2, let first = externalDisplays.first {
                for disp in externalDisplays.dropFirst() {
                    setExternalBrightness(first.brightness, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
                }
            }
        }
    }

    @Published var sunsetAutoDim: Bool = UserDefaults.standard.bool(forKey: "sunsetAutoDim") {
        didSet {
            guard isInitialized else { return }
            UserDefaults.standard.set(sunsetAutoDim, forKey: "sunsetAutoDim")
            if sunsetAutoDim {
                if ambientAutoBrightness {
                    // Circadian fusion mode: Sunset softly modulates the live Lux curve at night
                    applyAmbientBrightness(forceImmediate: true, showHUD: false)
                    HUDWindow.shared.show(
                        icon: "sunset.fill",
                        title: L("hud.circadian.on.title"),
                        progress: nil,
                        subtitle: L("hud.circadian.on.subtitle")
                    )
                } else {
                    applySunsetBrightness(showHUD: true)
                }
            } else if !suppressToggleHUD {
                if ambientAutoBrightness {
                    applyAmbientBrightness(forceImmediate: true, showHUD: false)
                }
                HUDWindow.shared.show(icon: "sunset", title: L("hud.sunset.off.title"), progress: nil, subtitle: L("hud.sunset.off.subtitle"))
            }
        }
    }

    @Published var ambientSensorAvailable: Bool = false
    @Published var currentAmbientLux: Double? = nil
    @Published var ambientLidClosed: Bool = false
    @Published var hasAmbientCurveCustomization: Bool = false
    @Published var previewExternalCurve: AdaptiveLuxCurve = .defaultExternal()
    @Published var previewBuiltInCurve: AdaptiveLuxCurve = .defaultBuiltIn()

    @Published var ambientAutoBrightness: Bool = UserDefaults.standard.bool(forKey: "ambientAutoBrightness") {
        didSet {
            guard isInitialized else { return }
            UserDefaults.standard.set(ambientAutoBrightness, forKey: "ambientAutoBrightness")
            if ambientAutoBrightness {
                activePresetID = nil
                smoothedLogLux = nil
                ambientPauseUntil = .distantPast
                applyAmbientBrightness(forceImmediate: true, showHUD: true)
            } else {
                if extraDimOwnedBySensor {
                    extraDimOwnedBySensor = false
                    extraDim = 0.0
                    applyExtraDimOverlays()
                }
                if !suppressToggleHUD {
                    HUDWindow.shared.show(icon: "sun.min", title: L("hud.sensor.off.title"), progress: nil, subtitle: L("hud.sensor.off.subtitle"))
                }
            }
        }
    }

    @Published var keepAwake: Bool = false {
        didSet {
            guard isInitialized else { return }
            awake.setActive(keepAwake)
            onStatusIconNeedUpdate?()
        }
    }

    @Published var launchAtLogin: Bool = false

    var totalDisplayCount: Int {
        externalDisplays.count + (builtInAvailable ? 1 : 0)
    }

    var canBlackoutBuiltIn: Bool {
        builtInAvailable && !externalDisplays.isEmpty
    }

    var activeAdvancedDisplay: ExternalDisplayState? {
        if let sel = selectedAdvancedDisplayID, let hit = externalDisplays.first(where: { $0.id == sel }) {
            return hit
        }
        return externalDisplays.first
    }

    private var savedBuiltInBrightness: Float = 0.70
    private var lastObservedBuiltIn: Float = -1
    private var isRampingBuiltIn: Bool = false
    private var screensAsleep: Bool = false
    private var brightnessWriteGen: [CGDirectDisplayID: Int] = [:]
    private var contrastWriteGen: [CGDirectDisplayID: Int] = [:]
    private var inputWriteGen: [CGDirectDisplayID: Int] = [:]
    private var probedDisplaySignatures: Set<String> = []
    private var knownDDCDisplayIDs: Set<CGDirectDisplayID> = []
    private var pendingSunsetApply: Bool = false
    private var pendingAmbientApply: Bool = false
    private var pendingWakeReconcile: Bool = false
    private var wakeRetryCount: Int = 0
    private var wakeWorkItems: [DispatchWorkItem] = []
    private var brightnessDebounce: [CGDirectDisplayID: DispatchWorkItem] = [:]
    private var contrastDebounce: [CGDirectDisplayID: DispatchWorkItem] = [:]
    private var ambientLearnDebounce: [String: DispatchWorkItem] = [:]
    private var pollTimer: Timer?
    private var sunsetTimer: Timer?
    private var ambientTimer: Timer?
    private var builtInRampTimer: Timer?
    private let ambientSensor = AmbientLightSensor()
    private var isInitialized: Bool = false
    private var suppressToggleHUD: Bool = false
    private var isApplyingAmbient: Bool = false
    private var extraDimOwnedBySensor: Bool = false
    private var smoothedLogLux: Double? = nil
    private var ambientPauseUntil: Date = .distantPast
    private var ambientExternalCurves: [String: AdaptiveLuxCurve] = [:]
    private var ambientBuiltInCurve: AdaptiveLuxCurve = .defaultBuiltIn()
    private static let launchAgentLabel = "com.ashenray.vesper"
    private let launchAgentPath = (NSHomeDirectory() as NSString).appendingPathComponent("Library/LaunchAgents/com.ashenray.vesper.plist")

    private static func resolvedLaunchExecutablePath() -> String {
        let installedExe = "/Applications/Vesper.app/Contents/MacOS/Vesper"
        if FileManager.default.isExecutableFile(atPath: installedExe) {
            return installedExe
        }
        return Bundle.main.executablePath ?? installedExe
    }

    static func migrateLegacyBundleIfNeeded() {
        let migrationKey = "vesper.migratedFromLegacyBundleID"
        let legacyBundleID = "com.shen.vesper"
        let defaults = UserDefaults.standard

        if !defaults.bool(forKey: migrationKey) {
            if Bundle.main.bundleIdentifier != legacyBundleID,
               let legacyDefaults = UserDefaults(suiteName: legacyBundleID) {
                let legacyDomain = defaults.persistentDomain(forName: legacyBundleID) ?? [:]
                let keysToMigrate = [
                    "syncToMac",
                    "sunsetAutoDim",
                    "ambientAutoBrightness",
                    "ambientExternalCurvesV2",
                    "ambientBuiltInCurveV2",
                    "vesper.lastUpdateCheckTimestamp",
                    "vesper.cachedLatestReleaseTag",
                    "vesper.cachedLatestReleaseURL",
                ]
                for key in keysToMigrate {
                    if defaults.object(forKey: key) == nil {
                        if let val = legacyDomain[key] ?? legacyDefaults.object(forKey: key) {
                            defaults.set(val, forKey: key)
                        }
                    }
                }
            }
            defaults.set(true, forKey: migrationKey)
        }

        let fm = FileManager.default
        let launchAgentsDir = (NSHomeDirectory() as NSString).appendingPathComponent("Library/LaunchAgents")
        let legacyPlist = (launchAgentsDir as NSString).appendingPathComponent("\(legacyBundleID).plist")
        let currentPlist = (launchAgentsDir as NSString).appendingPathComponent("\(launchAgentLabel).plist")
        if fm.fileExists(atPath: legacyPlist) {
            if !fm.fileExists(atPath: currentPlist) {
                let plist: [String: Any] = [
                    "Label": launchAgentLabel,
                    "ProgramArguments": [resolvedLaunchExecutablePath()],
                    "RunAtLoad": true
                ]
                try? fm.createDirectory(atPath: launchAgentsDir, withIntermediateDirectories: true)
                (plist as NSDictionary).write(toFile: currentPlist, atomically: true)
            }
            try? fm.removeItem(atPath: legacyPlist)
        }
    }

    init(forPreview: Bool = false) {
        if forPreview { return }

        launchAtLogin = FileManager.default.fileExists(atPath: launchAgentPath)
        ambientSensorAvailable = ambientSensor.isAvailable
        if !ambientSensorAvailable && ambientAutoBrightness {
            ambientAutoBrightness = false
            UserDefaults.standard.set(false, forKey: "ambientAutoBrightness")
        }
        loadAmbientCurves()
        if ambientSensorAvailable {
            let lidClosed = ambientSensor.isClamshellClosed()
            ambientLidClosed = lidClosed
            if !lidClosed, let lux = ambientSensor.readLux(skipClamshellCheck: true) {
                currentAmbientLux = lux
                smoothedLogLux = log10(max(0.0, lux) + 1.0)
            }
        }
        pendingSunsetApply = sunsetAutoDim && !ambientAutoBrightness
        pendingAmbientApply = ambientAutoBrightness
        pendingWakeReconcile = syncToMac
        builtInName = Self.detectBuiltInDisplayName()
        isInitialized = true
        refreshHardware(forceCapabilityProbe: true)
        startTimers()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleScreensSleep),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    private func cancelWakeWorkItems() {
        for item in wakeWorkItems { item.cancel() }
        wakeWorkItems.removeAll()
    }

    func cleanup() {
        pollTimer?.invalidate()
        sunsetTimer?.invalidate()
        ambientTimer?.invalidate()
        builtInRampTimer?.invalidate()
        cancelWakeWorkItems()
        for (_, item) in brightnessDebounce { item.cancel() }
        brightnessDebounce.removeAll()
        for (_, item) in contrastDebounce { item.cancel() }
        contrastDebounce.removeAll()
        for (_, item) in ambientLearnDebounce { item.cancel() }
        ambientLearnDebounce.removeAll()
        dimmer.clearAll()
        awake.setActive(false)
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    deinit {
        cleanup()
    }

    private func haptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
    }

    private static func detectBuiltInDisplayName() -> String {
        // 1. Try Apple Silicon IODeviceTree:/product -> product-name (e.g. "MacBook Air (M2, 2022)" -> "MacBook Air")
        let entry = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        if entry != 0 {
            defer { IOObjectRelease(entry) }
            var props: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(entry, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = props?.takeRetainedValue() as? [String: Any],
               let data = dict["product-name"] as? Data,
               let raw = String(data: data, encoding: .utf8) {
                let clean = raw.trimmingCharacters(in: .controlCharacters.union(.whitespacesAndNewlines))
                if !clean.isEmpty {
                    let short = clean.components(separatedBy: " (").first?.trimmingCharacters(in: .whitespaces) ?? clean
                    if !short.isEmpty { return short }
                }
            }
        }
        // 2. Fallback to NSScreen localizedName for built-in screen
        if let screen = NSScreen.screens.first(where: { s in
            let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            return CGDisplayIsBuiltin(id) != 0
        }) {
            return screen.localizedName
        }
        return L("display.builtin.default")
    }

    @objc private func handleScreensSleep() {
        screensAsleep = true
        cancelWakeWorkItems()
        ddcManager.invalidateCache()
    }

    @objc private func handleScreenChange() {
        guard !screensAsleep else { return }
        wakeRetryCount = 0
        cancelWakeWorkItems()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, !self.screensAsleep else { return }
            self.wakeRetryCount = 0
            self.probedDisplaySignatures.removeAll()
            self.ddcManager.invalidateCache()
            if self.ambientAutoBrightness { self.pendingAmbientApply = true }
            if self.sunsetAutoDim { self.pendingSunsetApply = true }
            if self.syncToMac { self.pendingWakeReconcile = true }
            self.refreshHardware(forceCapabilityProbe: true)
        }
    }

    @objc private func handleWake() {
        screensAsleep = false
        wakeRetryCount = 0
        cancelWakeWorkItems()
        ddcManager.invalidateCache()

        // External USB-C/DP monitors often take 3-5 seconds after display wake before their
        // DDC/CI microcontroller responds. Schedule staggered refreshes & wake reconciliation.
        for delay in [1.8, 4.5] {
            let item = DispatchWorkItem { [weak self] in
                guard let self, !self.screensAsleep else { return }
                if self.ambientAutoBrightness { self.pendingAmbientApply = true }
                if self.sunsetAutoDim { self.pendingSunsetApply = true }
                if self.syncToMac { self.pendingWakeReconcile = true }
                self.refreshHardware(forceCapabilityProbe: false)
            }
            wakeWorkItems.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    private func onlineExternalDisplayIDs() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        CGGetOnlineDisplayList(16, &ids, &count)
        return (0..<Int(count)).map { ids[$0] }.filter { CGDisplayIsBuiltin($0) == 0 }
    }

    private func screenName(for id: CGDirectDisplayID) -> String {
        if let s = NSScreen.screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id
        }) {
            return s.localizedName
        }
        return L("display.external.default")
    }

    func refreshHardware(forceCapabilityProbe: Bool = false) {
        let extIDs = onlineExternalDisplayIDs()
        let activeAllIDs = Set(extIDs + (nativeBrightness.builtInDisplayID.map { [$0] } ?? []))
        dimmer.pruneDisconnected(activeIDs: activeAllIDs)

        // 1. Update Built-in Display state
        if let bid = nativeBrightness.builtInDisplayID, let br = nativeBrightness.getBrightness(bid) {
            builtInAvailable = true
            builtInName = Self.detectBuiltInDisplayName()
            builtInBrightness = Double((br * 100.0).rounded())
            lastObservedBuiltIn = br
            if br > 0.02 {
                savedBuiltInBrightness = br
                isBuiltInBlackout = false
            } else {
                // Safety: if no external display is connected, never stay blacked out!
                if extIDs.isEmpty {
                    isBuiltInBlackout = false
                    let safe = max(0.35, savedBuiltInBrightness)
                    nativeBrightness.setBrightness(bid, value: safe)
                    builtInBrightness = Double((safe * 100.0).rounded())
                    lastObservedBuiltIn = safe
                } else {
                    isBuiltInBlackout = true
                }
            }
            let res = DynamicHiDPI.discover(for: bid, isBuiltIn: true, maxCount: 6)
            builtInResolutions = res.modes
            activeBuiltInResolutionID = res.activeID
            activeBuiltInResolutionLabel = res.activeLabel
        } else {
            builtInAvailable = false
            builtInResolutions = []
            activeBuiltInResolutionID = nil
            activeBuiltInResolutionLabel = nil
            isBuiltInBlackout = false
        }

        // 2. Build / update list of external displays preserving existing state where possible
        var existingByID: [CGDirectDisplayID: ExternalDisplayState] = [:]
        for d in externalDisplays { existingByID[d.id] = d }

        var nextExternals: [ExternalDisplayState] = []
        var ddcCandidates: [(id: CGDirectDisplayID, name: String)] = []

        for id in extIDs {
            let name = screenName(for: id)
            let discovered = DynamicHiDPI.discover(for: id, isBuiltIn: false, maxCount: 8)
            var state = existingByID[id] ?? ExternalDisplayState(id: id, name: name, backend: .softwareFallback)
            state.name = name
            state.availableResolutions = discovered.modes
            state.activeResolutionID = discovered.activeID
            state.activeResolutionLabel = discovered.activeLabel

            // Check Native DisplayServices first (Apple Studio Display, Pro Display XDR, LG UltraFine)
            if nativeBrightness.supportsNativeBrightness(id), let br = nativeBrightness.getBrightness(id) {
                knownDDCDisplayIDs.remove(id)
                state.backend = .nativeDisplayServices
                state.brightness = Double((br * 100.0).rounded())
                state.supportsContrast = false
                state.availableInputs = []
            } else {
                ddcCandidates.append((id: id, name: name))
            }
            nextExternals.append(state)
        }

        externalDisplays = nextExternals
        if selectedAdvancedDisplayID == nil || !extIDs.contains(selectedAdvancedDisplayID!) {
            selectedAdvancedDisplayID = extIDs.first
        }

        // Re-apply overlay dimmers cleanly across displays
        applyExtraDimOverlays()

        // 3. Probe DDC channels for non-native external displays
        guard !ddcCandidates.isEmpty else {
            if pendingAmbientApply && ambientAutoBrightness {
                pendingAmbientApply = false
                pendingSunsetApply = false
                pendingWakeReconcile = false
                applyAmbientBrightness(forceImmediate: true, showHUD: false)
            } else if pendingSunsetApply && sunsetAutoDim {
                pendingSunsetApply = false
                pendingWakeReconcile = false
                applySunsetBrightness(showHUD: false)
            } else if pendingWakeReconcile && syncToMac {
                pendingWakeReconcile = false
                if builtInAvailable && !isBuiltInBlackout {
                    for disp in externalDisplays where abs(disp.brightness - builtInBrightness) >= 2.0 {
                        setExternalBrightness(builtInBrightness, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
                    }
                }
            }
            return
        }

        let hasCachedTopology = ddcManager.hasCachedTopology(for: ddcCandidates)
        let hasUnprobedDisplay = ddcCandidates.contains { !probedDisplaySignatures.contains("\($0.id)-\($0.name)") }
        let missingKnownDDC = ddcCandidates.contains { knownDDCDisplayIDs.contains($0.id) && ddcManager.channel(for: $0.id) == nil }
        let needCapProbe = forceCapabilityProbe || hasUnprobedDisplay || (!hasCachedTopology && ddcCandidates.count > 1)
        let forceRediscover = forceCapabilityProbe || missingKnownDDC || !hasCachedTopology
        let brGens = brightnessWriteGen
        let ctGens = contrastWriteGen
        let inGens = inputWriteGen

        ddcManager.discoverAndMap(displays: ddcCandidates, probeCapabilities: needCapProbe, forceRediscover: forceRediscover) { [weak self] mapped in
            guard let self else { return }
            let group = DispatchGroup()
            let isWakeReconciling = self.pendingAmbientApply || self.pendingSunsetApply || self.pendingWakeReconcile
            var transientlyUnreadyDDCIDs = Set<CGDirectDisplayID>()

            for cand in ddcCandidates {
                let id = cand.id
                let sig = "\(id)-\(cand.name)"
                guard let pair = mapped[id] else {
                    if self.knownDDCDisplayIDs.contains(id) && isWakeReconciling && self.wakeRetryCount < 3 {
                        transientlyUnreadyDDCIDs.insert(id)
                    } else {
                        if needCapProbe && !self.knownDDCDisplayIDs.contains(id) {
                            self.probedDisplaySignatures.insert(sig)
                        }
                        self.updateExternal(id) { d in
                            d.backend = .softwareFallback
                            d.supportsContrast = false
                            d.availableInputs = []
                        }
                    }
                    continue
                }

                let ch = pair.channel
                let alreadyProbed = self.probedDisplaySignatures.contains(sig)
                if let caps = pair.caps {
                    self.probedDisplaySignatures.insert(sig)
                    let inputs = MonitorInputSource.buildList(from: caps.inputCodes)
                    self.updateExternal(id) { d in
                        d.supportsContrast = caps.supportsContrast
                        d.availableInputs = inputs
                    }
                } else if !alreadyProbed {
                    self.updateExternal(id) { d in
                        if d.availableInputs.isEmpty {
                            d.availableInputs = MonitorInputSource.fallbackDefaults
                        }
                        d.supportsContrast = true
                    }
                }

                // Read Brightness (0x10)
                group.enter()
                ch.readVCP(0x10) { res in
                    defer { group.leave() }
                    if let res, res.max > 0 {
                        self.knownDDCDisplayIDs.insert(id)
                        if needCapProbe {
                            self.probedDisplaySignatures.insert(sig)
                        }
                        self.updateExternal(id) { d in
                            d.backend = .ddc
                            d.brightnessMax = res.max
                            if (self.brightnessWriteGen[id] ?? 0) == (brGens[id] ?? 0) {
                                d.brightness = Self.perceptual(fromDDCRaw: res.current, maxVal: res.max)
                            }
                        }
                    } else if self.knownDDCDisplayIDs.contains(id) && isWakeReconciling && self.wakeRetryCount < 3 {
                        // Previously-known DDC monitor still booting after wake — keep DDC backend to prevent dark flash
                        transientlyUnreadyDDCIDs.insert(id)
                    } else {
                        // Monitor did not respond to DDC VCP 0x10 -> use software dimmer fallback!
                        if needCapProbe && !self.knownDDCDisplayIDs.contains(id) {
                            self.probedDisplaySignatures.insert(sig)
                        }
                        self.updateExternal(id) { d in
                            d.backend = .softwareFallback
                            d.supportsContrast = false
                            d.availableInputs = []
                        }
                    }
                }

                // Read Contrast (0x12) only when monitor supports contrast
                let shouldReadContrast = self.externalDisplays.first(where: { $0.id == id })?.supportsContrast ?? false
                if shouldReadContrast {
                    ch.readVCP(0x12) { res in
                        if let res, res.max > 0 {
                            self.updateExternal(id) { d in
                                d.contrastMax = res.max
                                d.supportsContrast = true
                                if (self.contrastWriteGen[id] ?? 0) == (ctGens[id] ?? 0) {
                                    d.contrast = (Double(res.current) / Double(res.max) * 100.0).rounded()
                                }
                            }
                        }
                    }
                }

                // Read Input Source (0x60)
                ch.readVCP(0x60) { res in
                    if let res {
                        let code = res.current & 0xFF
                        self.updateExternal(id) { d in
                            if (self.inputWriteGen[id] ?? 0) == (inGens[id] ?? 0) {
                                d.activeInput = code
                            }
                            if !d.availableInputs.contains(where: { $0.code == code }) && code != 0 {
                                if d.availableInputs.count < 4 {
                                    d.availableInputs.append(MonitorInputSource.descriptor(for: code))
                                }
                            }
                        }
                    }
                }
            }

            group.notify(queue: .main) {
                // Only retry transiently unready previously-known DDC monitors during wake (never loop on non-DDC TVs)
                if !transientlyUnreadyDDCIDs.isEmpty && isWakeReconciling && self.wakeRetryCount < 3 && !self.screensAsleep {
                    self.wakeRetryCount += 1
                    self.ddcManager.invalidateCache()
                    let retry = DispatchWorkItem { [weak self] in
                        guard let self, !self.screensAsleep else { return }
                        self.refreshHardware(forceCapabilityProbe: false)
                    }
                    self.wakeWorkItems.append(retry)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: retry)
                    return
                }

                if transientlyUnreadyDDCIDs.isEmpty {
                    self.cancelWakeWorkItems()
                }
                self.applyExtraDimOverlays()

                if self.pendingAmbientApply && self.ambientAutoBrightness {
                    self.pendingAmbientApply = false
                    self.pendingSunsetApply = false
                    self.pendingWakeReconcile = false
                    self.applyAmbientBrightness(forceImmediate: true, showHUD: false)
                } else if self.pendingSunsetApply && self.sunsetAutoDim {
                    self.pendingSunsetApply = false
                    self.pendingWakeReconcile = false
                    self.applySunsetBrightness(showHUD: false)
                } else if self.pendingWakeReconcile && self.syncToMac {
                    self.pendingWakeReconcile = false
                    if self.builtInAvailable && !self.isBuiltInBlackout {
                        for disp in self.externalDisplays where abs(disp.brightness - self.builtInBrightness) >= 2.0 {
                            self.setExternalBrightness(self.builtInBrightness, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
                        }
                    } else if self.externalDisplays.count >= 2, let first = self.externalDisplays.first {
                        for disp in self.externalDisplays.dropFirst() where abs(disp.brightness - first.brightness) >= 2.0 {
                            self.setExternalBrightness(first.brightness, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
                        }
                    }
                }
            }
        }
    }

    private func updateExternal(_ id: CGDirectDisplayID, _ mutate: (inout ExternalDisplayState) -> Void) {
        guard let idx = externalDisplays.firstIndex(where: { $0.id == id }) else { return }
        var copy = externalDisplays[idx]
        mutate(&copy)
        externalDisplays[idx] = copy
    }

    private func applyExtraDimOverlays() {
        if externalDisplays.isEmpty {
            // Unplugged MacBook mode: Night Dimmer applies cleanly to built-in display
            if let bid = nativeBrightness.builtInDisplayID {
                dimmer.setDimAmount(extraDim, for: bid, maxOpacity: 0.60)
            }
            return
        }
        // Clear dimmer on built-in when external is connected
        if let bid = nativeBrightness.builtInDisplayID {
            dimmer.setDimAmount(0, for: bid)
        }
        for disp in externalDisplays {
            switch disp.backend {
            case .softwareFallback:
                // Combine brightness slider (100% -> 0 opacity, 0% -> 0.70 opacity) + extraDim
                let softDim = (1.0 - disp.brightness / 100.0) * 0.68
                dimmer.setDimAmount(min(0.80, softDim + extraDim), for: disp.id, maxOpacity: 0.80)
            case .ddc, .nativeDisplayServices:
                dimmer.setDimAmount(extraDim, for: disp.id, maxOpacity: 0.60)
            }
        }
    }

    // MARK: - External Display Brightness / Contrast / Input
    private static let builtInCurveKey = "__builtin__"

    private func activeSharedAmbientCurveKey() -> String {
        if builtInAvailable && !isBuiltInBlackout {
            return Self.builtInCurveKey
        }
        return externalDisplays.first?.name ?? Self.builtInCurveKey
    }

    private func scheduleAmbientLearn(curveKey: String, targetBrightness: Double, immediate: Bool = false) {
        guard ambientAutoBrightness, !isApplyingAmbient, let lux = currentAmbientLux else { return }
        ambientPauseUntil = Date().addingTimeInterval(3.0)
        let mult = circadianMultiplier()
        let unscaledTarget = max(0.0, min(100.0, targetBrightness / max(0.5, mult)))

        ambientLearnDebounce[curveKey]?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.ambientLearnDebounce.removeValue(forKey: curveKey)
            guard self.ambientAutoBrightness else { return }
            if curveKey == Self.builtInCurveKey {
                self.ambientBuiltInCurve.learn(atLux: lux, targetBrightness: unscaledTarget)
            } else {
                var curve = self.ambientExternalCurves[curveKey] ?? .defaultExternal()
                curve.learn(atLux: lux, targetBrightness: unscaledTarget)
                self.ambientExternalCurves[curveKey] = curve
            }
            self.saveAmbientCurves()
        }
        if immediate {
            work.perform()
        } else {
            ambientLearnDebounce[curveKey] = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }
    }

    func setExternalBrightness(
        _ value: Double,
        for id: CGDirectDisplayID,
        showHUD: Bool = false,
        propagate: Bool = true,
        clearPreset: Bool = true,
        learnAmbientBias: Bool = true,
        deferAmbientLearn: Bool = false
    ) {
        guard let idx = externalDisplays.firstIndex(where: { $0.id == id }) else { return }
        let clamped = max(0, min(100, value.rounded()))
        brightnessWriteGen[id, default: 0] += 1
        if clearPreset { activePresetID = nil }
        if (clamped == 0 || clamped == 100) && externalDisplays[idx].brightness != clamped { haptic() }

        let backend = externalDisplays[idx].backend
        let maxVal = max(UInt16(1), externalDisplays[idx].brightnessMax)
        let name = externalDisplays[idx].name
        externalDisplays[idx].brightness = clamped

        // Learn local Gaussian adjustment (debounced or deferred until drag-end; routed through shared curve while Sync is ON)
        if ambientAutoBrightness && !isApplyingAmbient && learnAmbientBias, currentAmbientLux != nil {
            let curveKey = syncToMac ? activeSharedAmbientCurveKey() : name
            if deferAmbientLearn {
                ambientPauseUntil = Date().addingTimeInterval(3.0)
                ambientLearnDebounce[curveKey]?.cancel()
            } else {
                let learnVal = (syncToMac && curveKey == Self.builtInCurveKey) ? max(6.0, clamped) : clamped
                scheduleAmbientLearn(curveKey: curveKey, targetBrightness: learnVal, immediate: false)
            }
        }

        switch backend {
        case .nativeDisplayServices:
            nativeBrightness.setBrightness(id, value: Float(clamped / 100.0))
        case .ddc:
            brightnessDebounce[id]?.cancel()
            let rawTarget = Self.ddcRaw(fromPerceptual: clamped, maxVal: maxVal)
            let item = DispatchWorkItem { [weak self] in
                self?.ddcManager.channel(for: id)?.writeVCP(0x10, value: rawTarget)
            }
            brightnessDebounce[id] = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03, execute: item)
        case .softwareFallback:
            applyExtraDimOverlays()
        }

        // Lockstep Sync: whenever Sync is ON (including alongside Sensor), keep all displays numerically aligned
        // without overwriting stored independent per-monitor curves.
        if propagate && syncToMac {
            for other in externalDisplays where other.id != id {
                setExternalBrightness(clamped, for: other.id, showHUD: false, propagate: false, clearPreset: false, learnAmbientBias: false)
            }
            // Sync built-in display with 6% visible floor so it never accidentally blacks out
            if builtInAvailable && !isBuiltInBlackout, let bid = nativeBrightness.builtInDisplayID {
                let syncedPct = max(6.0, clamped)
                let f = Float(syncedPct / 100.0)
                builtInBrightness = syncedPct
                lastObservedBuiltIn = f
                savedBuiltInBrightness = f
                nativeBrightness.setBrightness(bid, value: f)
            }
        }

        if showHUD {
            let title = (syncToMac && totalDisplayCount >= 2) ? L("hud.sync.title") : name
            HUDWindow.shared.show(icon: "sun.max.fill", title: title, progress: clamped / 100.0, subtitle: "\(Int(clamped))%")
        }
    }

    func commitExternalAmbientLearn(_ value: Double, for id: CGDirectDisplayID) {
        guard let disp = externalDisplays.first(where: { $0.id == id }) else { return }
        let clamped = max(0, min(100, value.rounded()))
        let curveKey = syncToMac ? activeSharedAmbientCurveKey() : disp.name
        let learnVal = (syncToMac && curveKey == Self.builtInCurveKey) ? max(6.0, clamped) : clamped
        scheduleAmbientLearn(curveKey: curveKey, targetBrightness: learnVal, immediate: true)
    }

    func stepPrimaryBrightness(by delta: Double) {
        if extraDim > 0 && delta > 0 {
            setExtraDim(max(0, extraDim - 0.10))
            HUDWindow.shared.show(icon: "moon.fill", title: L("hud.dimmer.title"), progress: 1.0 - extraDim / 0.55, subtitle: L("hud.dimmer.subtitle", Int(extraDim * 100)))
            return
        }
        // If no external displays connected, gracefully control MacBook built-in brightness!
        guard let primary = externalDisplays.first else {
            if builtInAvailable {
                if builtInBrightness <= 6.0 && delta < 0 {
                    let nextDim = min(0.55, extraDim + 0.10)
                    setExtraDim(nextDim)
                    HUDWindow.shared.show(icon: "moon.fill", title: L("hud.dimmer.title"), progress: nextDim / 0.55, subtitle: L("hud.dimmer.subtitle", Int(nextDim * 100)))
                    return
                }
                let target = max(6.0, min(100.0, builtInBrightness + delta))
                setBuiltInBrightness(target, propagateToExternal: false)
                HUDWindow.shared.show(icon: "laptopcomputer", title: builtInName, progress: target / 100.0, subtitle: "\(Int(target))%")
            }
            return
        }

        if primary.brightness <= 0 && delta < 0 {
            let nextDim = min(0.55, extraDim + 0.10)
            setExtraDim(nextDim)
            HUDWindow.shared.show(icon: "moon.fill", title: L("hud.dimmer.title"), progress: nextDim / 0.55, subtitle: L("hud.dimmer.subtitle", Int(nextDim * 100)))
            return
        }

        if syncToMac {
            let target = max(0, min(100, primary.brightness + delta))
            setExternalBrightness(target, for: primary.id, showHUD: true, propagate: true)
        } else {
            for (i, disp) in externalDisplays.enumerated() {
                let next = max(0, min(100, disp.brightness + delta))
                setExternalBrightness(next, for: disp.id, showHUD: i == 0, propagate: false)
            }
        }
    }

    func setExternalContrast(_ value: Double, for id: CGDirectDisplayID, clearPreset: Bool = true) {
        guard let idx = externalDisplays.firstIndex(where: { $0.id == id }),
              externalDisplays[idx].backend == .ddc else { return }
        let clamped = max(0, min(100, value.rounded()))
        contrastWriteGen[id, default: 0] += 1
        if clearPreset { activePresetID = nil }
        let maxVal = max(UInt16(1), externalDisplays[idx].contrastMax)
        externalDisplays[idx].contrast = clamped

        contrastDebounce[id]?.cancel()
        let rawTarget = UInt16((clamped / 100.0 * Double(maxVal)).rounded())
        let item = DispatchWorkItem { [weak self] in
            self?.ddcManager.channel(for: id)?.writeVCP(0x12, value: rawTarget)
        }
        contrastDebounce[id] = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04, execute: item)
    }

    func setExtraDim(_ value: Double, clearPreset: Bool = true) {
        let clamped = max(0.0, min(0.55, value))
        if clearPreset { activePresetID = nil }
        if !isApplyingAmbient {
            extraDimOwnedBySensor = false
        }
        extraDim = clamped
        applyExtraDimOverlays()
    }

    func setInputSource(_ input: MonitorInputSource, for id: CGDirectDisplayID) {
        guard externalDisplays.contains(where: { $0.id == id && $0.backend == .ddc }) else { return }
        haptic()
        inputWriteGen[id, default: 0] += 1
        updateExternal(id) { $0.activeInput = input.code }
        ddcManager.channel(for: id)?.writeVCP(0x60, value: input.code)
        HUDWindow.shared.show(icon: input.icon, title: L("hud.input.title"), progress: nil, subtitle: input.label)
    }

    // MARK: - Built-in Display Control
    func setBuiltInBrightness(
        _ value: Double,
        propagateToExternal: Bool = true,
        learnAmbientBias: Bool = true,
        deferAmbientLearn: Bool = false
    ) {
        guard let bid = nativeBrightness.builtInDisplayID else { return }
        builtInRampTimer?.invalidate()
        isRampingBuiltIn = false
        let minFloor: Double = canBlackoutBuiltIn ? 0.0 : 5.0
        let clamped = max(minFloor, min(100, value.rounded()))
        if (clamped == 0 || clamped == 100) && builtInBrightness != clamped { haptic() }
        builtInBrightness = clamped
        let f = Float(clamped / 100.0)
        if f > 0.02 {
            savedBuiltInBrightness = f
            isBuiltInBlackout = false
            if ambientAutoBrightness && !isApplyingAmbient && learnAmbientBias, currentAmbientLux != nil {
                if deferAmbientLearn {
                    ambientPauseUntil = Date().addingTimeInterval(3.0)
                    ambientLearnDebounce[Self.builtInCurveKey]?.cancel()
                } else {
                    scheduleAmbientLearn(curveKey: Self.builtInCurveKey, targetBrightness: clamped, immediate: false)
                }
            }
        } else {
            isBuiltInBlackout = true
        }
        lastObservedBuiltIn = f
        nativeBrightness.setBrightness(bid, value: f)

        if propagateToExternal && syncToMac && f > 0.02 {
            for disp in externalDisplays {
                setExternalBrightness(clamped, for: disp.id, showHUD: false, propagate: false, learnAmbientBias: false)
            }
        }
    }

    func commitBuiltInAmbientLearn(_ value: Double) {
        let minFloor: Double = canBlackoutBuiltIn ? 0.0 : 5.0
        let clamped = max(minFloor, min(100, value.rounded()))
        guard clamped > 2.0 else { return }
        scheduleAmbientLearn(curveKey: Self.builtInCurveKey, targetBrightness: clamped, immediate: true)
    }

    private func animateBuiltIn(to target: Float) {
        guard let bid = nativeBrightness.builtInDisplayID else { return }
        builtInRampTimer?.invalidate()
        isRampingBuiltIn = true
        let start = nativeBrightness.getBrightness(bid) ?? Float(builtInBrightness / 100.0)
        let steps = 10
        var step = 0
        let t = Timer(timeInterval: 0.022, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            step += 1
            let p = Float(step) / Float(steps)
            let ease = 1.0 - pow(1.0 - p, 2)
            let val = start + (target - start) * ease
            self.lastObservedBuiltIn = val
            self.nativeBrightness.setBrightness(bid, value: val)
            self.builtInBrightness = Double((val * 100.0).rounded())
            if step >= steps {
                timer.invalidate()
                self.lastObservedBuiltIn = target
                self.nativeBrightness.setBrightness(bid, value: target)
                self.builtInBrightness = Double((target * 100.0).rounded())
                self.isRampingBuiltIn = false
            }
        }
        RunLoop.main.add(t, forMode: .common)
        builtInRampTimer = t
    }

    func toggleBuiltInBlackout(showHUD: Bool = true) {
        guard canBlackoutBuiltIn else { return }
        haptic()
        if isBuiltInBlackout {
            let target: Float
            if ambientAutoBrightness, let lux = currentAmbientLux {
                let b = max(6.0, min(100.0, (ambientBuiltInCurve.evaluate(lux: lux) * circadianMultiplier()).rounded()))
                target = Float(b / 100.0)
            } else if sunsetAutoDim {
                target = max(0.06, Float(currentSunsetTarget() / 100.0))
            } else if syncToMac, let ext = externalDisplays.first {
                target = max(0.06, Float(ext.brightness / 100.0))
            } else {
                target = max(0.25, savedBuiltInBrightness)
            }
            isBuiltInBlackout = false
            animateBuiltIn(to: target)
            if showHUD {
                HUDWindow.shared.show(icon: "laptopcomputer", title: L("hud.builtin.wake.title"), progress: Double(target), subtitle: "\(Int((target * 100).rounded()))%")
            }
        } else {
            if let bid = nativeBrightness.builtInDisplayID, let cur = nativeBrightness.getBrightness(bid), cur > 0.02 {
                savedBuiltInBrightness = cur
            }
            isBuiltInBlackout = true
            animateBuiltIn(to: 0.0)
            if showHUD {
                HUDWindow.shared.show(icon: "moon.fill", title: L("hud.builtin.off.title"), progress: 0.0, subtitle: L("hud.builtin.off.subtitle"))
            }
        }
    }

    // MARK: - Scene Presets
    func applyPreset(_ preset: ScenePreset) {
        haptic()
        if ambientAutoBrightness {
            suppressToggleHUD = true
            ambientAutoBrightness = false
            suppressToggleHUD = false
        }
        activePresetID = preset.id

        if externalDisplays.isEmpty {
            // MacBook-only mode
            if builtInAvailable {
                let target = max(6.0, preset.brightness)
                animateBuiltIn(to: Float(target / 100.0))
            }
            setExtraDim(preset.extraDim, clearPreset: false)
        } else {
            for (i, disp) in externalDisplays.enumerated() {
                setExternalBrightness(preset.brightness, for: disp.id, showHUD: false, propagate: i == 0 && syncToMac, clearPreset: false, learnAmbientBias: false)
                if disp.backend == .ddc {
                    setExternalContrast(preset.contrast, for: disp.id, clearPreset: false)
                }
            }
            setExtraDim(preset.extraDim, clearPreset: false)
        }

        let hasDDC = externalDisplays.contains { $0.backend == .ddc }
        let subtitle: String
        if preset.extraDim > 0 {
            subtitle = L("hud.preset.night.subtitle", Int(preset.extraDim * 100))
        } else if hasDDC {
            subtitle = L("hud.preset.normal.subtitle", Int(preset.brightness), Int(preset.contrast))
        } else {
            subtitle = L("hud.preset.simple.subtitle", Int(preset.brightness))
        }

        HUDWindow.shared.show(
            icon: preset.icon,
            title: L("hud.preset.title", preset.name),
            progress: preset.brightness / 100.0,
            subtitle: subtitle
        )
    }

    // MARK: - HiDPI Switching (Universal for Any Display)
    func setBuiltInHiDPIResolution(_ res: HiDPIResolution) {
        guard let bid = nativeBrightness.builtInDisplayID else { return }
        setHiDPIResolution(res, for: bid, isBuiltIn: true)
    }

    func setHiDPIResolution(_ res: HiDPIResolution, for displayID: CGDirectDisplayID, isBuiltIn: Bool) {
        haptic()
        let opts = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        guard let modes = CGDisplayCopyAllDisplayModes(displayID, opts) as? [CGDisplayMode] else { return }
        let matching = modes
            .filter { $0.width == res.width && $0.height == res.height && ($0.pixelWidth > $0.width) == res.isHiDPI }
            .sorted { $0.refreshRate > $1.refreshRate }
        guard let targetMode = matching.first else { return }

        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success, let cfg = config else { return }
        CGConfigureDisplayWithDisplayMode(cfg, displayID, targetMode, nil)
        if CGCompleteDisplayConfiguration(cfg, .permanently) == .success {
            let dimLabel = "\(res.width)×\(res.height)"
            if isBuiltIn {
                activeBuiltInResolutionID = res.id
                activeBuiltInResolutionLabel = dimLabel
                HUDWindow.shared.show(icon: "laptopcomputer", title: builtInName, progress: nil, subtitle: res.hint)
            } else {
                updateExternal(displayID) {
                    $0.activeResolutionID = res.id
                    $0.activeResolutionLabel = dimLabel
                }
                let name = externalDisplays.first(where: { $0.id == displayID })?.name ?? L("display.external.default")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.applyExtraDimOverlays()
                }
                HUDWindow.shared.show(icon: "rectangle.expand.vertical", title: name, progress: nil, subtitle: res.hint)
            }
        } else {
            CGCancelDisplayConfiguration(cfg)
        }
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        launchAtLogin = enabled
        let fm = FileManager.default
        if enabled {
            let exePath = Self.resolvedLaunchExecutablePath()
            let plist: [String: Any] = [
                "Label": Self.launchAgentLabel,
                "ProgramArguments": [exePath],
                "RunAtLoad": true
            ]
            try? fm.createDirectory(atPath: (launchAgentPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            (plist as NSDictionary).write(toFile: launchAgentPath, atomically: true)
        } else {
            try? fm.removeItem(atPath: launchAgentPath)
        }
    }

    // MARK: - Sync, Ambient Sensor & Sunset Timers
    private func startTimers() {
        let pTimer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self, !self.screensAsleep, self.builtInAvailable, !self.isRampingBuiltIn, !self.isApplyingAmbient,
                  let bid = self.nativeBrightness.builtInDisplayID,
                  let cur = self.nativeBrightness.getBrightness(bid) else { return }
            let signedDelta = cur - self.lastObservedBuiltIn
            let delta = abs(signedDelta)
            if delta > 0.008 {
                self.lastObservedBuiltIn = cur
                let pct = Double((cur * 100.0).rounded())
                self.builtInBrightness = pct
                if cur > 0.02 {
                    self.savedBuiltInBrightness = cur
                    self.isBuiltInBlackout = false
                    if self.ambientAutoBrightness {
                        // Treat distinct F1/F2 manual keypresses (>3.5%) as intentional learning & lockstep Sync
                        if delta > 0.035, self.currentAmbientLux != nil {
                            self.scheduleAmbientLearn(curveKey: Self.builtInCurveKey, targetBrightness: pct, immediate: false)
                            if self.syncToMac && !self.externalDisplays.isEmpty {
                                for (i, disp) in self.externalDisplays.enumerated() {
                                    self.setExternalBrightness(pct, for: disp.id, showHUD: i == 0, propagate: false, learnAmbientBias: false)
                                }
                            }
                        }
                    } else if self.syncToMac && !self.externalDisplays.isEmpty {
                        // Only show Sync HUD on noticeable manual brightness steps (>3.5%), staying silent on micro auto-drifts
                        for (i, disp) in self.externalDisplays.enumerated() {
                            self.setExternalBrightness(pct, for: disp.id, showHUD: i == 0 && delta > 0.035, propagate: false, learnAmbientBias: false)
                        }
                    }
                } else {
                    self.isBuiltInBlackout = true
                }
            }
        }
        pTimer.tolerance = 0.08
        RunLoop.main.add(pTimer, forMode: .common)
        pollTimer = pTimer

        let aTimer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self, !self.screensAsleep, self.ambientSensorAvailable else { return }
            self.pollAmbientLight()
        }
        aTimer.tolerance = 0.3
        RunLoop.main.add(aTimer, forMode: .common)
        ambientTimer = aTimer

        let sTimer = Timer(timeInterval: 300, repeats: true) { [weak self] _ in
            guard let self, !self.screensAsleep, self.sunsetAutoDim else { return }
            if self.ambientAutoBrightness {
                self.applyAmbientBrightness(forceImmediate: false, showHUD: false)
            } else {
                self.applySunsetBrightness(showHUD: false)
            }
        }
        sTimer.tolerance = 30.0
        RunLoop.main.add(sTimer, forMode: .common)
        sunsetTimer = sTimer
    }

    // MARK: - Hardware Ambient Light Adaptive Engine (5-Point Curves + Asymmetric Ramp + Circadian Fusion)
    private func loadAmbientCurves() {
        if let data = UserDefaults.standard.data(forKey: "ambientExternalCurvesV2"),
           let decoded = try? JSONDecoder().decode([String: AdaptiveLuxCurve].self, from: data) {
            ambientExternalCurves = decoded
        }
        if let data = UserDefaults.standard.data(forKey: "ambientBuiltInCurveV2"),
           let decoded = try? JSONDecoder().decode(AdaptiveLuxCurve.self, from: data) {
            ambientBuiltInCurve = decoded
        } else {
            ambientBuiltInCurve = .defaultBuiltIn()
        }
        syncPublishedCurves()
    }

    private func saveAmbientCurves() {
        if let data = try? JSONEncoder().encode(ambientExternalCurves) {
            UserDefaults.standard.set(data, forKey: "ambientExternalCurvesV2")
        }
        if let data = try? JSONEncoder().encode(ambientBuiltInCurve) {
            UserDefaults.standard.set(data, forKey: "ambientBuiltInCurveV2")
        }
        syncPublishedCurves()
    }

    private func syncPublishedCurves() {
        previewBuiltInCurve = ambientBuiltInCurve
        if syncToMac {
            if builtInAvailable && !isBuiltInBlackout {
                previewExternalCurve = ambientBuiltInCurve
            } else if let first = externalDisplays.first {
                previewExternalCurve = ambientExternalCurves[first.name] ?? .defaultExternal()
            } else {
                previewExternalCurve = ambientBuiltInCurve
            }
        } else {
            let primaryExtName = activeAdvancedDisplay?.name ?? externalDisplays.first?.name
            previewExternalCurve = primaryExtName.flatMap { ambientExternalCurves[$0] } ?? .defaultExternal()
        }

        let extCustom = ambientExternalCurves.values.contains { $0.isCustomized(comparedTo: .defaultExternal()) }
        let builtInCustom = ambientBuiltInCurve.isCustomized(comparedTo: .defaultBuiltIn())
        hasAmbientCurveCustomization = extCustom || builtInCustom
    }

    func resetAmbientCurves() {
        haptic()
        for (_, item) in ambientLearnDebounce { item.cancel() }
        ambientLearnDebounce.removeAll()
        ambientExternalCurves.removeAll()
        ambientBuiltInCurve = .defaultBuiltIn()
        saveAmbientCurves()
        if ambientAutoBrightness {
            applyAmbientBrightness(forceImmediate: true, showHUD: false)
        }
        HUDWindow.shared.show(
            icon: "sun.max.trianglebadge.exclamationmark",
            title: L("hud.sensor.reset.title"),
            progress: nil,
            subtitle: L("hud.sensor.reset.subtitle")
        )
    }

    /// Circadian softening multiplier applied when BOTH Sensor + Sunset are active.
    /// Full clarity by day (1.00x); softly attenuates between 19:30 -> 23:00 down to 0.80x late at night.
    var isCircadianSofteningActive: Bool {
        ambientAutoBrightness && sunsetAutoDim && circadianMultiplier() < 0.99
    }

    private func circadianMultiplier() -> Double {
        guard sunsetAutoDim else { return 1.0 }
        let cal = Calendar.current
        let now = Date()
        let h = Double(cal.component(.hour, from: now)) + Double(cal.component(.minute, from: now)) / 60.0
        if h >= 7.5 && h < 19.5 {
            return 1.0
        } else if h >= 19.5 && h < 23.0 {
            let t = (h - 19.5) / 3.5
            return 1.0 - 0.20 * t
        } else if h >= 23.0 || h < 6.0 {
            return 0.80
        } else {
            let t = (h - 6.0) / 1.5
            return 0.80 + 0.20 * t
        }
    }

    private func asymmetricRampStep(current: Double, desired: Double, minFloor: Double, forceImmediate: Bool) -> Double {
        if forceImmediate {
            return max(minFloor, min(100.0, desired))
        }
        let diff = desired - current
        // Asymmetric ramp step: brighten up to +12%/tick, dim gently at -4%/tick
        let step: Double
        if diff > 0 {
            step = min(12.0, max(2.0, (diff * 0.65).rounded()))
        } else {
            step = max(-4.0, min(-1.0, (diff * 0.35).rounded()))
        }
        let candidate = current + step
        let bounded = diff > 0 ? min(desired, candidate) : max(desired, candidate)
        return max(minFloor, min(100.0, bounded))
    }

    private func clearSensorOwnedDimmerIfNeeded() {
        if extraDimOwnedBySensor {
            extraDimOwnedBySensor = false
            extraDim = 0.0
            applyExtraDimOverlays()
        }
    }

    private func pollAmbientLight() {
        let lidClosed = ambientSensor.isClamshellClosed()
        if lidClosed != ambientLidClosed {
            ambientLidClosed = lidClosed
        }
        if lidClosed {
            clearSensorOwnedDimmerIfNeeded()
            return
        }
        guard let rawLux = ambientSensor.readLux(skipClamshellCheck: true) else { return }

        currentAmbientLux = rawLux
        let rawLog = log10(max(0.0, rawLux) + 1.0)
        if let prev = smoothedLogLux {
            // Asymmetric optical response: brighten briskly (2-3s), dim calmly (6-10s) to ignore shadows
            let alpha = rawLog > prev ? 0.45 : 0.14
            smoothedLogLux = prev * (1.0 - alpha) + rawLog * alpha
        } else {
            smoothedLogLux = rawLog
        }

        guard ambientAutoBrightness, Date() >= ambientPauseUntil else { return }
        applyAmbientBrightness(forceImmediate: false, showHUD: false, knownLidClosed: false)
    }

    private func applyAmbientBrightness(forceImmediate: Bool, showHUD: Bool, knownLidClosed: Bool? = nil) {
        let lidClosed = knownLidClosed ?? ambientSensor.isClamshellClosed()
        ambientLidClosed = lidClosed
        if lidClosed {
            clearSensorOwnedDimmerIfNeeded()
            if showHUD {
                HUDWindow.shared.show(icon: "sensor.tag.radiowaves.forward", title: L("hud.sensor.on.title"), progress: nil, subtitle: L("hud.sensor.on.lid"))
            }
            return
        }

        if forceImmediate, let fresh = ambientSensor.readLux(skipClamshellCheck: true) {
            currentAmbientLux = fresh
            smoothedLogLux = log10(max(0.0, fresh) + 1.0)
        }
        guard let logLux = smoothedLogLux else { return }
        let effectiveLux = max(0.0, pow(10.0, logLux) - 1.0)
        let mult = circadianMultiplier()
        let threshold: Double = forceImmediate ? 1.0 : 2.5

        isApplyingAmbient = true
        defer {
            isApplyingAmbient = false
            syncPublishedCurves()
        }

        var headlineTarget = (previewExternalCurve.evaluate(lux: effectiveLux) * mult).rounded()
        var lowestExternalDesired: Double = 100.0
        var desiredBuiltIn: Double = builtInBrightness

        if syncToMac {
            // Lockstep Sync mode: drive all displays with one unified perceptual target & step so numbers always match
            let sharedCurve: AdaptiveLuxCurve
            if builtInAvailable && !isBuiltInBlackout {
                sharedCurve = ambientBuiltInCurve
            } else if let first = externalDisplays.first {
                sharedCurve = ambientExternalCurves[first.name] ?? .defaultExternal()
            } else {
                sharedCurve = ambientBuiltInCurve
            }

            let minFloor: Double = (builtInAvailable && !isBuiltInBlackout) ? 6.0 : 0.0
            let desired = max(minFloor, min(100.0, (sharedCurve.evaluate(lux: effectiveLux) * mult).rounded()))
            headlineTarget = desired
            lowestExternalDesired = desired
            desiredBuiltIn = desired

            let refCurrent = (builtInAvailable && !isBuiltInBlackout)
                ? builtInBrightness
                : (externalDisplays.first?.brightness ?? desired)

            let anyOutOfSync = externalDisplays.contains { abs(desired - $0.brightness) >= threshold }
                || (builtInAvailable && !isBuiltInBlackout && abs(desired - builtInBrightness) >= threshold)

            if forceImmediate || anyOutOfSync {
                let finalVal: Double
                if forceImmediate || abs(desired - refCurrent) < threshold {
                    finalVal = max(minFloor, min(100.0, desired))
                } else {
                    finalVal = asymmetricRampStep(current: refCurrent, desired: desired, minFloor: minFloor, forceImmediate: false)
                }
                for disp in externalDisplays {
                    if abs(finalVal - disp.brightness) >= 1.0 || forceImmediate {
                        setExternalBrightness(finalVal, for: disp.id, showHUD: false, propagate: false, clearPreset: false, learnAmbientBias: false)
                    }
                }
                if builtInAvailable && !isBuiltInBlackout && (abs(finalVal - builtInBrightness) >= 1.0 || forceImmediate) {
                    animateBuiltIn(to: Float(finalVal / 100.0))
                }
            }
        } else {
            // Independent per-display curves when Sync is OFF
            for (i, disp) in externalDisplays.enumerated() {
                let curve = ambientExternalCurves[disp.name] ?? .defaultExternal()
                let desired = max(0.0, min(100.0, (curve.evaluate(lux: effectiveLux) * mult).rounded()))
                if i == 0 { headlineTarget = desired }
                lowestExternalDesired = min(lowestExternalDesired, desired)

                if abs(desired - disp.brightness) >= threshold {
                    let nextVal = asymmetricRampStep(current: disp.brightness, desired: desired, minFloor: 0.0, forceImmediate: forceImmediate)
                    setExternalBrightness(nextVal, for: disp.id, showHUD: false, propagate: false, clearPreset: false, learnAmbientBias: false)
                }
            }

            // Built-in MacBook uses its own calibrated curve + asymmetric ramp (and never wakes from Blackout!)
            if builtInAvailable && !isBuiltInBlackout {
                desiredBuiltIn = max(6.0, min(100.0, (ambientBuiltInCurve.evaluate(lux: effectiveLux) * mult).rounded()))
                if externalDisplays.isEmpty { headlineTarget = desiredBuiltIn }
                if abs(desiredBuiltIn - builtInBrightness) >= threshold {
                    let nextBuiltIn = asymmetricRampStep(current: builtInBrightness, desired: desiredBuiltIn, minFloor: 6.0, forceImmediate: forceImmediate)
                    animateBuiltIn(to: Float(nextBuiltIn / 100.0))
                }
            }
        }

        // Pitch-dark automatic Night Dimmer relay (< 5 lx): gently adds software veil below hardware floor,
        // and clears automatically once the room brightens above 8 lx OR target brightness rises above 28%.
        let effectiveDesired = externalDisplays.isEmpty ? desiredBuiltIn : lowestExternalDesired
        let canManageDimmer = extraDimOwnedBySensor || extraDim < 0.01
        if canManageDimmer {
            if effectiveLux < 5.0 && effectiveDesired <= 24.0 {
                let darkness = max(0.0, min(1.0, (5.0 - effectiveLux) / 5.0))
                let targetDim = (darkness * (sunsetAutoDim ? 0.28 : 0.20) * 100.0).rounded() / 100.0
                if abs(targetDim - extraDim) >= 0.02 {
                    extraDimOwnedBySensor = targetDim >= 0.01
                    extraDim = targetDim
                    applyExtraDimOverlays()
                }
            } else if extraDimOwnedBySensor && (effectiveLux > 8.0 || effectiveDesired > 28.0) {
                clearSensorOwnedDimmerIfNeeded()
            }
        }

        if showHUD {
            HUDWindow.shared.show(
                icon: "sun.max.fill",
                title: L("hud.sensor.on.title"),
                progress: headlineTarget / 100.0,
                subtitle: L("hud.sensor.on.subtitle", Int(effectiveLux.rounded()), Int(headlineTarget))
            )
        }
    }

    private func currentSunsetTarget() -> Double {
        let cal = Calendar.current
        let now = Date()
        let hour = cal.component(.hour, from: now)
        let minute = cal.component(.minute, from: now)
        let h = Double(hour) + Double(minute) / 60.0

        if h >= 8.0 && h < 16.5 {
            return 75
        } else if h >= 16.5 && h < 20.5 {
            return (75 - ((h - 16.5) / 4.0) * 43).rounded()
        } else if h >= 20.5 || h < 6.5 {
            return 32
        } else {
            return (32 + ((h - 6.5) / 1.5) * 43).rounded()
        }
    }

    private func applySunsetBrightness(showHUD: Bool = false) {
        let cal = Calendar.current
        let now = Date()
        let hour = cal.component(.hour, from: now)
        let minute = cal.component(.minute, from: now)
        let target = currentSunsetTarget()

        for disp in externalDisplays {
            setExternalBrightness(target, for: disp.id, showHUD: false, propagate: false)
        }
        if builtInAvailable && !isBuiltInBlackout {
            animateBuiltIn(to: Float(target / 100.0))
        }

        if showHUD {
            let timeStr = String(format: "%02d:%02d", hour, minute)
            HUDWindow.shared.show(
                icon: "sunset.fill",
                title: L("hud.sunset.on.title"),
                progress: target / 100.0,
                subtitle: L("hud.sunset.on.subtitle", timeStr, Int(target))
            )
        }
    }
}
