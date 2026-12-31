import Foundation
import IOKit
import CoreGraphics
#if arch(x86_64)
import IOKit.i2c
import IOKit.graphics
#endif

// MARK: - Universal VESA MCCS Input Source
struct MonitorInputSource: Identifiable, Equatable, Hashable {
    let code: UInt16
    let label: String
    let icon: String
    var id: UInt16 { code }

    static let fallbackDefaults: [MonitorInputSource] = [
        MonitorInputSource(code: 0x1B, label: "USB-C", icon: "cable.connector"),
        MonitorInputSource(code: 0x0F, label: "DP", icon: "display"),
        MonitorInputSource(code: 0x11, label: "HDMI", icon: "tv"),
    ]

    static func buildList(from codes: [UInt16]) -> [MonitorInputSource] {
        var unique: [UInt16] = []
        for c in codes where !unique.contains(c) {
            unique.append(c)
        }
        guard !unique.isEmpty else { return fallbackDefaults }

        let dpCount = unique.filter { $0 == 0x0F || $0 == 0x10 }.count
        let hdmiCount = unique.filter { $0 == 0x11 || $0 == 0x12 || $0 == 0x13 }.count
        let dviCount = unique.filter { $0 == 0x03 || $0 == 0x04 }.count
        let usbcCount = unique.filter { $0 == 0x19 || $0 == 0x1A || $0 == 0x1B }.count

        let mapped = unique.compactMap { code -> MonitorInputSource? in
            switch code {
            case 0x1B:
                return MonitorInputSource(code: code, label: usbcCount > 1 ? "USB-C 1" : "USB-C", icon: "cable.connector")
            case 0x19, 0x1A:
                return MonitorInputSource(code: code, label: usbcCount > 1 ? "USB-C 2" : "USB-C", icon: "cable.connector")
            case 0x0F:
                return MonitorInputSource(code: code, label: dpCount > 1 ? "DP 1" : "DP", icon: "display")
            case 0x10:
                return MonitorInputSource(code: code, label: dpCount > 1 ? "DP 2" : "DP", icon: "display")
            case 0x11:
                return MonitorInputSource(code: code, label: hdmiCount > 1 ? "HDMI 1" : "HDMI", icon: "tv")
            case 0x12:
                return MonitorInputSource(code: code, label: hdmiCount > 1 ? "HDMI 2" : "HDMI", icon: "tv")
            case 0x13:
                return MonitorInputSource(code: code, label: "HDMI 3", icon: "tv")
            case 0x03:
                return MonitorInputSource(code: code, label: dviCount > 1 ? "DVI 1" : "DVI", icon: "display")
            case 0x04:
                return MonitorInputSource(code: code, label: "DVI 2", icon: "display")
            case 0x01:
                return MonitorInputSource(code: code, label: "VGA", icon: "display")
            default:
                return nil
            }
        }
        return mapped.isEmpty ? fallbackDefaults : Array(mapped.prefix(4))
    }

    static func descriptor(for code: UInt16) -> MonitorInputSource {
        switch code {
        case 0x1B, 0x19, 0x1A: return MonitorInputSource(code: code, label: "USB-C", icon: "cable.connector")
        case 0x0F: return MonitorInputSource(code: code, label: "DP", icon: "display")
        case 0x10: return MonitorInputSource(code: code, label: "DP 2", icon: "display")
        case 0x11: return MonitorInputSource(code: code, label: "HDMI", icon: "tv")
        case 0x12: return MonitorInputSource(code: code, label: "HDMI 2", icon: "tv")
        case 0x13: return MonitorInputSource(code: code, label: "HDMI 3", icon: "tv")
        case 0x03, 0x04: return MonitorInputSource(code: code, label: "DVI", icon: "display")
        case 0x01: return MonitorInputSource(code: code, label: "VGA", icon: "display")
        default: return MonitorInputSource(code: code, label: String(format: "0x%02X", code), icon: "display")
        }
    }
}

// MARK: - Parsed MCCS Capabilities
struct MCCSCapabilities {
    let modelName: String?
    let inputCodes: [UInt16]
    let supportsContrast: Bool

    static func parse(_ raw: String) -> MCCSCapabilities {
        var model: String? = nil
        if let mRange = raw.range(of: #"model\(([^)]+)\)"#, options: .regularExpression) {
            let match = String(raw[mRange])
            model = match
                .replacingOccurrences(of: "model(", with: "")
                .replacingOccurrences(of: ")", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var inputs: [UInt16] = []
        if let iRange = raw.range(of: #"(?<![0-9A-Fa-f])60\(([^)]+)\)"#, options: .regularExpression) {
            let inside = String(raw[iRange])
                .replacingOccurrences(of: "60(", with: "")
                .replacingOccurrences(of: ")", with: "")
            for tok in inside.split(whereSeparator: { $0.isWhitespace }) {
                if let val = UInt16(tok, radix: 16) {
                    inputs.append(val)
                }
            }
        }

        let hasContrast = raw.range(of: #"(?<![0-9A-Fa-f])12(?![0-9A-Fa-f])"#, options: .regularExpression) != nil
        return MCCSCapabilities(modelName: model, inputCodes: inputs, supportsContrast: hasContrast || raw.isEmpty)
    }
}

// MARK: - Shared DDC Channel Protocol (Apple Silicon + Intel Mac)
protocol DDCChannelProtocol: AnyObject {
    var capabilities: MCCSCapabilities? { get }
    func readVCP(_ vcp: UInt8, completion: @escaping ((current: UInt16, max: UInt16)?) -> Void)
    func writeVCP(_ vcp: UInt8, value: UInt16, completion: ((Bool) -> Void)?)
    func probeCapabilitiesSync() -> MCCSCapabilities?
}

extension DDCChannelProtocol {
    func writeVCP(_ vcp: UInt8, value: UInt16) {
        writeVCP(vcp, value: value, completion: nil)
    }
}

// MARK: - Apple Silicon DDC Channel (IOAVService / DCPAVServiceProxy)
#if arch(arm64)
final class AppleSiliconDDCChannel: DDCChannelProtocol {
    typealias AVReadI2CFn = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn
    typealias AVWriteI2CFn = @convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn

    let unit: Int
    private let avService: CFTypeRef
    private let avRead: AVReadI2CFn
    private let avWrite: AVWriteI2CFn
    private let queue: DispatchQueue

    private(set) var capabilities: MCCSCapabilities?

    init(unit: Int, avService: CFTypeRef, avRead: AVReadI2CFn, avWrite: AVWriteI2CFn, queue: DispatchQueue) {
        self.unit = unit
        self.avService = avService
        self.avRead = avRead
        self.avWrite = avWrite
        self.queue = queue
    }

    func readVCP(_ vcp: UInt8, completion: @escaping ((current: UInt16, max: UInt16)?) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            let res = self.readVCPSync(vcp)
            DispatchQueue.main.async { completion(res) }
        }
    }

    func writeVCP(_ vcp: UInt8, value: UInt16, completion: ((Bool) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            let ok = self.writeVCPSync(vcp, value: value)
            if let completion {
                DispatchQueue.main.async { completion(ok) }
            }
        }
    }

    private func readVCPSync(_ vcp: UInt8) -> (current: UInt16, max: UInt16)? {
        var send: [UInt8] = [0x82, 0x01, vcp, 0x00]
        send[3] = 0x6E ^ 0x51 ^ send[0] ^ send[1] ^ send[2]

        for _ in 0..<3 {
            _ = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
            usleep(12_000)
            _ = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
            usleep(45_000)
            var reply = [UInt8](repeating: 0, count: 12)
            let rc = avRead(avService, 0x37, 0x00, &reply, UInt32(reply.count))
            if rc == KERN_SUCCESS && reply[2] == 0x02 && reply[3] == 0x00 && reply[4] == vcp {
                let maxVal = (UInt16(reply[6]) << 8) | UInt16(reply[7])
                let curVal = (UInt16(reply[8]) << 8) | UInt16(reply[9])
                return (curVal, maxVal)
            }
            usleep(35_000)
        }
        return nil
    }

    @discardableResult
    private func writeVCPSync(_ vcp: UInt8, value: UInt16) -> Bool {
        let hi = UInt8((value >> 8) & 0xFF)
        let lo = UInt8(value & 0xFF)
        var send: [UInt8] = [0x84, 0x03, vcp, hi, lo, 0x00]
        send[5] = 0x6E ^ 0x51 ^ send[0] ^ send[1] ^ send[2] ^ send[3] ^ send[4]

        for _ in 0..<2 {
            let r1 = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
            usleep(14_000)
            let r2 = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
            usleep(25_000)
            if r1 == KERN_SUCCESS && r2 == KERN_SUCCESS { return true }
        }
        return false
    }

    func probeCapabilitiesSync() -> MCCSCapabilities? {
        if let existing = capabilities { return existing }
        var fullData = Data()
        var offset: UInt16 = 0
        for _ in 0..<24 {
            let hi = UInt8((offset >> 8) & 0xFF)
            let lo = UInt8(offset & 0xFF)
            var send: [UInt8] = [0x83, 0xF3, hi, lo, 0x00]
            send[4] = 0x6E ^ 0x51 ^ send[0] ^ send[1] ^ send[2] ^ send[3]
            var gotChunk = false
            for _ in 0..<2 {
                _ = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
                usleep(12_000)
                _ = avWrite(avService, 0x37, 0x51, &send, UInt32(send.count))
                usleep(48_000)
                var reply = [UInt8](repeating: 0, count: 40)
                let rc = avRead(avService, 0x37, 0x00, &reply, UInt32(reply.count))
                if rc == KERN_SUCCESS && reply[2] == 0xE3 {
                    let lenByte = Int(reply[1] & 0x7F)
                    let payloadLen = max(0, lenByte - 3)
                    if payloadLen == 0 {
                        gotChunk = true
                        offset = 0xFFFF
                        break
                    }
                    let start = 5
                    let end = min(reply.count, start + payloadLen)
                    fullData.append(contentsOf: reply[start..<end])
                    offset += UInt16(end - start)
                    gotChunk = true
                    break
                }
                usleep(25_000)
            }
            if !gotChunk || offset == 0xFFFF { break }
        }
        guard !fullData.isEmpty, let str = String(data: fullData, encoding: .isoLatin1) else { return nil }
        let parsed = MCCSCapabilities.parse(str)
        capabilities = parsed
        return parsed
    }
}
#endif

// MARK: - Intel Mac DDC Channel (IOFramebuffer + IOI2CInterface)
#if arch(x86_64)
final class IntelDDCChannel: DDCChannelProtocol {
    private let framebuffer: io_service_t
    private let queue: DispatchQueue
    private(set) var capabilities: MCCSCapabilities?

    init(framebuffer: io_service_t, queue: DispatchQueue) {
        IOObjectRetain(framebuffer)
        self.framebuffer = framebuffer
        self.queue = queue
    }

    deinit {
        IOObjectRelease(framebuffer)
    }

    func readVCP(_ vcp: UInt8, completion: @escaping ((current: UInt16, max: UInt16)?) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            let res = self.readVCPSync(vcp)
            DispatchQueue.main.async { completion(res) }
        }
    }

    func writeVCP(_ vcp: UInt8, value: UInt16, completion: ((Bool) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            let ok = self.writeVCPSync(vcp, value: value)
            if let completion {
                DispatchQueue.main.async { completion(ok) }
            }
        }
    }

    private func sendI2C(sendBuf: [UInt8], replyLen: Int) -> [UInt8]? {
        var busCount: IOItemCount = 0
        guard IOFBGetI2CInterfaceCount(framebuffer, &busCount) == KERN_SUCCESS, busCount > 0 else { return nil }

        for bus in 0..<busCount {
            var iface: io_service_t = 0
            guard IOFBCopyI2CInterfaceForBus(framebuffer, IOOptionBits(bus), &iface) == KERN_SUCCESS, iface != 0 else { continue }
            defer { IOObjectRelease(iface) }

            var connect: IOI2CConnectRef?
            guard IOI2CInterfaceOpen(iface, IOOptionBits(0), &connect) == KERN_SUCCESS, let conn = connect else { continue }
            defer { IOI2CInterfaceClose(conn, IOOptionBits(0)) }

            let replyModes: [Int] = replyLen > 0
                ? [kIOI2CDDCciReplyTransactionType, kIOI2CSimpleTransactionType]
                : [kIOI2CNoTransactionType]

            for replyMode in replyModes {
                var tx = sendBuf
                var rx = [UInt8](repeating: 0, count: max(1, replyLen))
                var req = IOI2CRequest()
                req.commFlags = 0
                req.sendAddress = 0x6E
                req.sendTransactionType = IOOptionBits(kIOI2CSimpleTransactionType)
                req.sendBytes = UInt32(tx.count)
                req.minReplyDelay = 40_000_000 // 40ms in ns
                req.replyAddress = 0x6F
                req.replySubAddress = 0x51
                req.replyTransactionType = IOOptionBits(replyMode)
                req.replyBytes = UInt32(replyLen)

                let ok: Bool = tx.withUnsafeMutableBytes { txPtr in
                    rx.withUnsafeMutableBytes { rxPtr in
                        req.sendBuffer = vm_address_t(bitPattern: txPtr.baseAddress)
                        req.replyBuffer = replyLen > 0 ? vm_address_t(bitPattern: rxPtr.baseAddress) : 0
                        let kr = IOI2CSendRequest(conn, IOOptionBits(0), &req)
                        return kr == KERN_SUCCESS && req.result == KERN_SUCCESS
                    }
                }
                if ok {
                    return replyLen > 0 ? rx : []
                }
            }
        }
        return nil
    }

    private func readVCPSync(_ vcp: UInt8) -> (current: UInt16, max: UInt16)? {
        var packet: [UInt8] = [0x51, 0x82, 0x01, vcp, 0x00]
        packet[4] = 0x6E ^ packet[0] ^ packet[1] ^ packet[2] ^ packet[3]
        for _ in 0..<3 {
            if let reply = sendI2C(sendBuf: packet, replyLen: 12),
               reply.count >= 10, reply[2] == 0x02, reply[3] == 0x00, reply[4] == vcp {
                let maxVal = (UInt16(reply[6]) << 8) | UInt16(reply[7])
                let curVal = (UInt16(reply[8]) << 8) | UInt16(reply[9])
                return (curVal, maxVal)
            }
            usleep(40_000)
        }
        return nil
    }

    @discardableResult
    private func writeVCPSync(_ vcp: UInt8, value: UInt16) -> Bool {
        let hi = UInt8((value >> 8) & 0xFF)
        let lo = UInt8(value & 0xFF)
        var packet: [UInt8] = [0x51, 0x84, 0x03, vcp, hi, lo, 0x00]
        packet[6] = 0x6E ^ packet[0] ^ packet[1] ^ packet[2] ^ packet[3] ^ packet[4] ^ packet[5]
        for _ in 0..<2 {
            if sendI2C(sendBuf: packet, replyLen: 0) != nil {
                usleep(40_000)
                return true
            }
            usleep(30_000)
        }
        return false
    }

    func probeCapabilitiesSync() -> MCCSCapabilities? {
        if let existing = capabilities { return existing }
        var fullData = Data()
        var offset: UInt16 = 0
        for _ in 0..<24 {
            let hi = UInt8((offset >> 8) & 0xFF)
            let lo = UInt8(offset & 0xFF)
            var packet: [UInt8] = [0x51, 0x83, 0xF3, hi, lo, 0x00]
            packet[5] = 0x6E ^ packet[0] ^ packet[1] ^ packet[2] ^ packet[3] ^ packet[4]
            var gotChunk = false
            for _ in 0..<2 {
                if let reply = sendI2C(sendBuf: packet, replyLen: 40), reply.count >= 5, reply[2] == 0xE3 {
                    let lenByte = Int(reply[1] & 0x7F)
                    let payloadLen = max(0, lenByte - 3)
                    if payloadLen == 0 {
                        gotChunk = true
                        offset = 0xFFFF
                        break
                    }
                    let start = 5
                    let end = min(reply.count, start + payloadLen)
                    fullData.append(contentsOf: reply[start..<end])
                    offset += UInt16(end - start)
                    gotChunk = true
                    break
                }
                usleep(30_000)
            }
            if !gotChunk || offset == 0xFFFF { break }
        }
        guard !fullData.isEmpty, let str = String(data: fullData, encoding: .isoLatin1) else { return nil }
        let parsed = MCCSCapabilities.parse(str)
        capabilities = parsed
        return parsed
    }

    static func framebufferForDisplay(_ displayID: CGDirectDisplayID) -> io_service_t? {
        let targetVendor = CGDisplayVendorNumber(displayID)
        let targetModel = CGDisplayModelNumber(displayID)
        let targetSerial = CGDisplaySerialNumber(displayID)

        var iter: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iter) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iter) }

        var fallbackMatch: io_service_t?
        while true {
            let serv = IOIteratorNext(iter)
            if serv == 0 { break }
            defer { IOObjectRelease(serv) }

            let info = IODisplayCreateInfoDictionary(serv, IOOptionBits(kIODisplayOnlyPreferredName)).takeRetainedValue() as NSDictionary
            let vendor = (info[kDisplayVendorID] as? NSNumber)?.uint32Value ?? 0
            let product = (info[kDisplayProductID] as? NSNumber)?.uint32Value ?? 0
            let serial = (info[kDisplaySerialNumber] as? NSNumber)?.uint32Value ?? 0

            guard vendor == targetVendor && product == targetModel else { continue }

            var fb: io_registry_entry_t = 0
            if IORegistryEntryGetParentEntry(serv, kIOServicePlane, &fb) == KERN_SUCCESS, fb != 0 {
                if serial == targetSerial || targetSerial == 0 {
                    if let old = fallbackMatch { IOObjectRelease(old) }
                    return fb
                } else if fallbackMatch == nil {
                    fallbackMatch = fb
                } else {
                    IOObjectRelease(fb)
                }
            }
        }
        return fallbackMatch
    }
}
#endif

// MARK: - Universal Multi-Monitor DDC Manager (Apple Silicon + Intel Mac)
final class UniversalDDCManager {
    private let queue = DispatchQueue(label: "com.ashenray.vesper.ddc", qos: .userInitiated)
    private var cachedChannels: [CGDirectDisplayID: DDCChannelProtocol] = [:]
    private var cachedTopology: [String] = []
    private var cacheGeneration: Int = 0

    #if arch(arm64)
    private typealias AVCreateWithServiceFn = @convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?
    private let avCreate: AVCreateWithServiceFn?
    private let avRead: AppleSiliconDDCChannel.AVReadI2CFn?
    private let avWrite: AppleSiliconDDCChannel.AVWriteI2CFn?
    #endif

    init() {
        #if arch(arm64)
        let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY)
        if let c = dlsym(handle, "IOAVServiceCreateWithService"),
           let r = dlsym(handle, "IOAVServiceReadI2C"),
           let w = dlsym(handle, "IOAVServiceWriteI2C") {
            avCreate = unsafeBitCast(c, to: AVCreateWithServiceFn.self)
            avRead = unsafeBitCast(r, to: AppleSiliconDDCChannel.AVReadI2CFn.self)
            avWrite = unsafeBitCast(w, to: AppleSiliconDDCChannel.AVWriteI2CFn.self)
        } else {
            avCreate = nil; avRead = nil; avWrite = nil
        }
        #endif
    }

    func channel(for displayID: CGDirectDisplayID) -> DDCChannelProtocol? {
        cachedChannels[displayID]
    }

    func hasCachedTopology(for displays: [(id: CGDirectDisplayID, name: String)]) -> Bool {
        let topology = displays.map { "\($0.id)-\($0.name)" }
        return !cachedTopology.isEmpty && cachedTopology == topology
    }

    func invalidateCache() {
        if Thread.isMainThread {
            cacheGeneration &+= 1
            cachedChannels.removeAll()
            cachedTopology.removeAll()
        } else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.cacheGeneration &+= 1
                self.cachedChannels.removeAll()
                self.cachedTopology.removeAll()
            }
        }
    }

    func discoverAndMap(
        displays: [(id: CGDirectDisplayID, name: String)],
        probeCapabilities: Bool,
        forceRediscover: Bool = false,
        completion: @escaping ([CGDirectDisplayID: (channel: DDCChannelProtocol, caps: MCCSCapabilities?)]) -> Void
    ) {
        let requestedTopology = displays.map { "\($0.id)-\($0.name)" }
        if Thread.isMainThread,
           !probeCapabilities,
           !forceRediscover,
           !cachedTopology.isEmpty,
           requestedTopology == cachedTopology {
            var reused: [CGDirectDisplayID: (channel: DDCChannelProtocol, caps: MCCSCapabilities?)] = [:]
            for disp in displays {
                if let ch = cachedChannels[disp.id] {
                    reused[disp.id] = (ch, ch.capabilities)
                }
            }
            completion(reused)
            return
        }

        let startGen = Thread.isMainThread ? cacheGeneration : -1

        queue.async { [weak self] in
            guard let self else {
                DispatchQueue.main.async { completion([:]) }
                return
            }

            var mapped: [CGDirectDisplayID: (channel: DDCChannelProtocol, caps: MCCSCapabilities?)] = [:]

            #if arch(arm64)
            if let avCreate = self.avCreate, let avRead = self.avRead, let avWrite = self.avWrite {
                var rawChannels: [AppleSiliconDDCChannel] = []
                var iter: io_iterator_t = 0
                if IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iter) == KERN_SUCCESS {
                    defer { IOObjectRelease(iter) }
                    var fallbackUnit = 0
                    while true {
                        let svc = IOIteratorNext(iter)
                        if svc == 0 { break }
                        defer { IOObjectRelease(svc) }
                        var props: Unmanaged<CFMutableDictionary>?
                        IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0)
                        let dict = (props?.takeRetainedValue() as? [String: Any]) ?? [:]
                        guard (dict["Location"] as? String) == "External" else { continue }
                        let unit = (dict["Unit"] as? Int) ?? fallbackUnit
                        fallbackUnit += 1
                        if let av = avCreate(kCFAllocatorDefault, svc)?.takeRetainedValue() {
                            rawChannels.append(AppleSiliconDDCChannel(unit: unit, avService: av, avRead: avRead, avWrite: avWrite, queue: self.queue))
                        }
                    }
                }
                rawChannels.sort { $0.unit < $1.unit }

                var channelCaps: [(AppleSiliconDDCChannel, MCCSCapabilities?)] = []
                for ch in rawChannels {
                    let caps = probeCapabilities ? ch.probeCapabilitiesSync() : nil
                    channelCaps.append((ch, caps))
                }

                var usedIndices = Set<Int>()
                for disp in displays {
                    let normName = disp.name.lowercased()
                    for (idx, pair) in channelCaps.enumerated() where !usedIndices.contains(idx) {
                        if let model = pair.1?.modelName?.lowercased(), !model.isEmpty,
                           (normName.contains(model) || model.contains(normName)) {
                            mapped[disp.id] = (pair.0, pair.1)
                            usedIndices.insert(idx)
                            break
                        }
                    }
                }
                for disp in displays where mapped[disp.id] == nil {
                    for (idx, pair) in channelCaps.enumerated() where !usedIndices.contains(idx) {
                        mapped[disp.id] = (pair.0, pair.1)
                        usedIndices.insert(idx)
                        break
                    }
                }
            }
            #elseif arch(x86_64)
            for disp in displays {
                if let fb = IntelDDCChannel.framebufferForDisplay(disp.id) {
                    let ch = IntelDDCChannel(framebuffer: fb, queue: self.queue)
                    IOObjectRelease(fb)
                    let caps = probeCapabilities ? ch.probeCapabilitiesSync() : nil
                    mapped[disp.id] = (ch, caps)
                }
            }
            #endif

            var newCache: [CGDirectDisplayID: DDCChannelProtocol] = [:]
            for (id, pair) in mapped { newCache[id] = pair.channel }

            DispatchQueue.main.async {
                if startGen < 0 || self.cacheGeneration == startGen {
                    self.cachedChannels = newCache
                    self.cachedTopology = requestedTopology
                }
                completion(mapped)
            }
        }
    }
}
