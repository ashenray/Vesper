import SwiftUI
import AppKit
import Carbon

// MARK: - Native System Accent & Control Center Theme
private enum VesperTheme {
    static let accent = Color.accentColor
    static let sliderFill = Color.white
    static let cardFill = Color(nsColor: .controlBackgroundColor).opacity(0.45)
    static let cardBorder = Color(nsColor: .separatorColor).opacity(0.45)
}

// MARK: - Apple Control Center Pill Slider (Dual-Layer Masked Contrast)
struct ControlCenterSlider: View {
    let icon: String
    let value: Double
    let range: ClosedRange<Double>
    let valueText: String
    var useAccentFill: Bool = false
    var disabled: Bool = false
    let onChange: (Double) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isDragging = false

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return max(0, min(1, (value - range.lowerBound) / span))
    }

    @ViewBuilder
    private func labelOverlay(iconColor: Color, textColor: Color, capWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: capWidth, height: capWidth)
            Spacer(minLength: 4)
            Text(valueText)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(textColor)
                .padding(.trailing, 10)
        }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let hasFill = fraction > 0.005
            let fillW = hasFill ? max(h, w * CGFloat(fraction)) : 0
            let trackBg = colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
            let fillColor = useAccentFill
                ? Color.accentColor
                : (colorScheme == .dark ? Color.white.opacity(0.92) : Color.white)
            let trackIconColor: Color = disabled ? .secondary : Color.primary.opacity(0.65)
            let trackTextColor: Color = disabled ? .secondary : Color.primary.opacity(0.78)
            let fillIconColor: Color = disabled ? .secondary : (useAccentFill ? .white : Color.black.opacity(0.78))
            let fillTextColor: Color = disabled ? .secondary : (useAccentFill ? .white : Color.black.opacity(0.82))

            ZStack(alignment: .leading) {
                Capsule().fill(trackBg)

                // Base labels visible over the unfilled track
                labelOverlay(iconColor: trackIconColor, textColor: trackTextColor, capWidth: h)

                // Filled capsule + fill-contrast labels clipped cleanly to the exact fill shape
                if hasFill {
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(disabled ? Color.gray.opacity(0.3) : fillColor)
                            .shadow(color: Color.black.opacity(colorScheme == .light ? 0.10 : 0.18), radius: 1.5, x: 0, y: 0.5)
                            .frame(width: fillW)

                        labelOverlay(iconColor: fillIconColor, textColor: fillTextColor, capWidth: h)
                            .frame(width: w, height: h, alignment: .leading)
                            .mask(
                                HStack(spacing: 0) {
                                    Capsule().frame(width: fillW, height: h)
                                    Spacer(minLength: 0)
                                }
                            )
                    }
                }
            }
            .overlay(
                Capsule()
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(isDragging ? 0.65 : 0.35), lineWidth: 0.75)
            )
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        guard !disabled else { return }
                        isDragging = true
                        let pct = max(0, min(1, Double(g.location.x / max(1, w))))
                        let mapped = range.lowerBound + pct * (range.upperBound - range.lowerBound)
                        onChange(mapped)
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
        }
        .frame(height: 26)
        .opacity(disabled ? 0.5 : 1.0)
    }
}

// MARK: - Compact Universal Popover View (Control Center Aesthetic)
struct VesperPopoverView: View {
    @ObservedObject var controller: DisplayController
    @State private var showMore: Bool = false
    var onLayoutChange: (() -> Void)?

    private var drawerCollapsedLabel: String {
        let hasDDC = controller.externalDisplays.contains { $0.backend == .ddc }
        return hasDDC ? L("more.show") : L("more.show.simple")
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        VStack(spacing: 10) {
            // Top Bar
            HStack(spacing: 6) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("Vesper")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Text("v\(appVersion)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: { controller.refreshHardware(forceCapabilityProbe: true) }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 22, height: 22)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(L("refresh.help"))

                Button(action: { NSApp.terminate(nil) }) {
                    Image(systemName: "power")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 22, height: 22)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(L("quit.help"))
            }

            // Dynamic External Monitor Cards (supports 0, 1, or N displays of any brand/aspect ratio!)
            ForEach(controller.externalDisplays) { disp in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(disp.name)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        HStack(spacing: 4) {
                            Circle()
                                .fill(disp.backend.isHardware ? Color.green : Color.teal)
                                .frame(width: 6, height: 6)
                            Text(disp.backend.badgeText)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    ControlCenterSlider(
                        icon: "sun.max.fill",
                        value: disp.brightness,
                        range: 0...100,
                        valueText: "\(Int(disp.brightness))%"
                    ) { controller.setExternalBrightness($0, for: disp.id) }

                    if !disp.availableResolutions.isEmpty {
                        HStack(spacing: 5) {
                            Text(L("scale.label"))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(disp.availableResolutions) { res in
                                let selected = disp.activeResolutionID == res.id
                                Button(action: { controller.setHiDPIResolution(res, for: disp.id, isBuiltIn: false) }) {
                                    Text(res.shortLabel)
                                        .font(.system(size: 10.5, weight: selected ? .semibold : .medium, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            Capsule().fill(selected ? Color.accentColor : Color.primary.opacity(0.07))
                                        )
                                        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.88))
                                }
                                .buttonStyle(.plain)
                                .help(res.hint)
                            }
                        }
                    }
                }
                .padding(11)
                .background(VesperTheme.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(VesperTheme.cardBorder, lineWidth: 0.6))
            }

            // Built-in Mac Display Card (MacBook Air / MacBook Pro / iMac; auto-hidden on Mac mini / Studio / Clamshell)
            if controller.builtInAvailable {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(controller.builtInName)
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1)
                        Spacer()
                        if controller.canBlackoutBuiltIn {
                            Button(action: { controller.toggleBuiltInBlackout() }) {
                                HStack(spacing: 4) {
                                    Image(systemName: controller.isBuiltInBlackout ? "sun.max.fill" : "moon.fill")
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text(controller.isBuiltInBlackout ? L("builtin.wake") : L("builtin.blackout"))
                                        .font(.system(size: 10.5, weight: .semibold))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(
                                    Capsule().fill(controller.isBuiltInBlackout ? Color.accentColor : Color.primary.opacity(0.09))
                                )
                                .foregroundStyle(controller.isBuiltInBlackout ? Color.white : Color.primary)
                            }
                            .buttonStyle(.plain)
                            .help(L("builtin.blackout.help"))
                        }
                    }

                    ControlCenterSlider(
                        icon: "laptopcomputer",
                        value: controller.builtInBrightness,
                        range: 0...100,
                        valueText: controller.isBuiltInBlackout ? L("builtin.off") : "\(Int(controller.builtInBrightness))%"
                    ) { controller.setBuiltInBrightness($0) }

                    if !controller.builtInResolutions.isEmpty {
                        HStack(spacing: 5) {
                            Text(L("scale.label"))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(controller.builtInResolutions) { res in
                                let selected = controller.activeBuiltInResolutionID == res.id
                                Button(action: { controller.setBuiltInHiDPIResolution(res) }) {
                                    Text(res.shortLabel)
                                        .font(.system(size: 10.5, weight: selected ? .semibold : .medium, design: .rounded))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            Capsule().fill(selected ? Color.accentColor : Color.primary.opacity(0.07))
                                        )
                                        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.88))
                                }
                                .buttonStyle(.plain)
                                .help(res.hint)
                            }
                        }
                    }
                }
                .padding(11)
                .background(VesperTheme.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(VesperTheme.cardBorder, lineWidth: 0.6))
            }

            // 4 Scene Chips (Horizontal Row)
            HStack(spacing: 6) {
                ForEach(DisplayController.presets) { preset in
                    let active = controller.activePresetID == preset.id
                    Button(action: { controller.applyPreset(preset) }) {
                        VStack(spacing: 4) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 13, weight: .semibold))
                            Text(preset.name)
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(active ? Color.accentColor : VesperTheme.cardFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(active ? Color.clear : VesperTheme.cardBorder, lineWidth: 0.6)
                        )
                        .foregroundStyle(active ? Color.white : Color.primary.opacity(0.88))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Compact Quick Toggle Pills (Sync auto-hides when only 1 display is active)
            HStack(spacing: 6) {
                if controller.totalDisplayCount >= 2 {
                    QuickPillToggle(icon: "link", label: L("toggle.sync"), isOn: $controller.syncToMac)
                }
                QuickPillToggle(icon: "sunset.fill", label: L("toggle.sunset"), isOn: $controller.sunsetAutoDim)
                QuickPillToggle(icon: "cup.and.saucer.fill", label: L("toggle.awake"), isOn: $controller.keepAwake)
            }

            // Collapsible Drawer Toggle
            Button(action: {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showMore.toggle()
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    onLayoutChange?()
                }
            }) {
                HStack(spacing: 4) {
                    Text(showMore ? L("more.hide") : drawerCollapsedLabel)
                        .font(.system(size: 10.5, weight: .medium))
                    Spacer()
                    Image(systemName: showMore ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
            .buttonStyle(.plain)

            // Collapsible Advanced Controls
            if showMore {
                VStack(alignment: .leading, spacing: 9) {
                    // Display selector when 2+ DDC external displays are connected
                    let ddcDisplays = controller.externalDisplays.filter { $0.backend == .ddc }
                    if ddcDisplays.count >= 2 {
                        HStack(spacing: 5) {
                            ForEach(ddcDisplays) { d in
                                let selected = controller.activeAdvancedDisplay?.id == d.id
                                Button(action: { controller.selectedAdvancedDisplayID = d.id }) {
                                    Text(d.name)
                                        .font(.system(size: 10, weight: selected ? .semibold : .medium))
                                        .lineLimit(1)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule().fill(selected ? Color.accentColor : Color.primary.opacity(0.07))
                                        )
                                        .foregroundStyle(selected ? Color.white : Color.primary)
                                }
                                .buttonStyle(.plain)
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    if let adv = controller.activeAdvancedDisplay, adv.backend == .ddc, adv.supportsContrast {
                        ControlCenterSlider(
                            icon: "circle.lefthalf.filled",
                            value: adv.contrast,
                            range: 0...100,
                            valueText: L("contrast.value", Int(adv.contrast))
                        ) { controller.setExternalContrast($0, for: adv.id) }
                    }

                    ControlCenterSlider(
                        icon: "moon.fill",
                        value: controller.extraDim,
                        range: 0...0.55,
                        valueText: controller.extraDim > 0.01 ? L("dimmer.on", Int(controller.extraDim * 100)) : L("dimmer.off"),
                        useAccentFill: true
                    ) { controller.setExtraDim($0) }

                    if let adv = controller.activeAdvancedDisplay, adv.backend == .ddc, !adv.availableInputs.isEmpty {
                        HStack(spacing: 5) {
                            Text(L("input.label"))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(adv.availableInputs) { src in
                                let selected = adv.activeInput == src.code
                                Button(action: { controller.setInputSource(src, for: adv.id) }) {
                                    Text(src.label)
                                        .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            Capsule().fill(selected ? Color.accentColor : Color.primary.opacity(0.08))
                                        )
                                        .foregroundStyle(selected ? Color.white : Color.primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Toggle(isOn: Binding(
                        get: { controller.launchAtLogin },
                        set: { controller.toggleLaunchAtLogin($0) }
                    )) {
                        Label(L("launch.at.login"), systemImage: "arrow.up.forward.app")
                            .font(.system(size: 11))
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .padding(.top, 2)
                }
                .padding(11)
                .background(VesperTheme.cardFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(VesperTheme.cardBorder, lineWidth: 0.6))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Subtle Gesture Hint
            HStack {
                Text(controller.canBlackoutBuiltIn ? L("hint.gestures") : L("hint.gestures.single"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary.opacity(0.75))
                Spacer()
            }
            .padding(.horizontal, 2)
        }
        .padding(13)
        .frame(width: 312)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct QuickPillToggle: View {
    let icon: String
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        Button(action: {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
            isOn.toggle()
        }) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(isOn ? Color.accentColor : VesperTheme.cardFill)
            )
            .overlay(
                Capsule().strokeBorder(isOn ? Color.clear : VesperTheme.cardBorder, lineWidth: 0.6)
            )
            .foregroundStyle(isOn ? Color.white : Color.primary.opacity(0.85))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Interactive Status Bar Overlay (Left Click = Popover, Right Click = Blackout, Scroll = Brightness)
final class VesperStatusOverlayView: NSView {
    var onLeftClick: (() -> Void)?
    var onRightClick: (() -> Void)?
    var onScrollStep: ((Double) -> Void)?

    private var scrollAccumulator: CGFloat = 0

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            onRightClick?()
        } else {
            onLeftClick?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onRightClick?()
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = event.scrollingDeltaY
        guard abs(delta) > 0.1 else { return }
        scrollAccumulator += delta
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 14.0 : 1.0
        if abs(scrollAccumulator) >= threshold {
            let direction: Double = scrollAccumulator > 0 ? 1.0 : -1.0
            scrollAccumulator = 0
            onScrollStep?(direction * 5.0)
        }
    }
}

// MARK: - AppDelegate
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hostingController: NSHostingController<VesperPopoverView>!
    private var controller: DisplayController!
    private let hotKeys = HotKeyManager()
    private var popoverLastClosedAt: Date = .distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller = DisplayController()
        controller.onStatusIconNeedUpdate = { [weak self] in
            self?.updateStatusIcon()
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        updateStatusIcon()

        if let button = statusItem.button {
            let overlay = VesperStatusOverlayView(frame: button.bounds)
            overlay.autoresizingMask = [.width, .height]
            overlay.onLeftClick = { [weak self] in self?.togglePopover() }
            overlay.onRightClick = { [weak self] in self?.controller.toggleBuiltInBlackout(showHUD: true) }
            overlay.onScrollStep = { [weak self] step in self?.controller.stepPrimaryBrightness(by: step) }
            button.addSubview(overlay)
        }

        hostingController = NSHostingController(
            rootView: VesperPopoverView(controller: controller) { [weak self] in
                self?.resizePopover()
            }
        )
        if #available(macOS 13.0, *) {
            hostingController.sizingOptions = [.preferredContentSize]
        }

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = hostingController

        // Register global hotkeys (⌃⌥↑, ⌃⌥↓, ⌃⌥B)
        let mods = UInt32(controlKey | optionKey)
        hotKeys.register(id: 1, keyCode: UInt32(kVK_UpArrow), modifiers: mods) { [weak self] in
            self?.controller.stepPrimaryBrightness(by: 10)
        }
        hotKeys.register(id: 2, keyCode: UInt32(kVK_DownArrow), modifiers: mods) { [weak self] in
            self?.controller.stepPrimaryBrightness(by: -10)
        }
        hotKeys.register(id: 3, keyCode: UInt32(kVK_ANSI_B), modifiers: mods) { [weak self] in
            self?.controller.toggleBuiltInBlackout(showHUD: true)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeys.unregisterAll()
        controller?.cleanup()
    }

    func popoverDidClose(_ notification: Notification) {
        popoverLastClosedAt = Date()
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let symbolName: String
        if controller.isBuiltInBlackout || controller.extraDim > 0.01 {
            symbolName = "moon.fill"
        } else if controller.keepAwake {
            symbolName = "sparkle"
        } else {
            symbolName = "moon.stars.fill"
        }
        let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Vesper")
        img?.isTemplate = true
        button.image = img
    }

    private func resizePopover() {
        hostingController.view.layoutSubtreeIfNeeded()
        popover.contentSize = hostingController.view.fittingSize
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else if Date().timeIntervalSince(popoverLastClosedAt) < 0.25 {
            return
        } else {
            controller.refreshHardware(forceCapabilityProbe: false)
            resizePopover()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}

@main
struct VesperMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
