import SwiftUI
import AppKit
import Carbon

// MARK: - Calm Optical Surface System (Strict 4px Grid & Nested Radii)
private struct OpticalSurface {
    let colorScheme: ColorScheme

    var cardFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.72)
    }
    var cardActiveFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.095) : Color.white.opacity(0.95)
    }
    var cardBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.075)
    }
    var recessedTrack: Color {
        colorScheme == .dark ? Color.black.opacity(0.26) : Color.black.opacity(0.06)
    }
    var segmentThumb: Color {
        colorScheme == .dark ? Color.white.opacity(0.16) : Color.white
    }
    var segmentThumbBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.06)
    }
    var subtleShadow: Color {
        colorScheme == .dark ? Color.black.opacity(0.24) : Color.black.opacity(0.08)
    }
    var statusGreen: Color {
        colorScheme == .dark ? Color(red: 0.28, green: 0.82, blue: 0.48) : Color(red: 0.16, green: 0.68, blue: 0.36)
    }
    var statusSoft: Color {
        colorScheme == .dark ? Color(red: 0.35, green: 0.74, blue: 0.86) : Color(red: 0.16, green: 0.56, blue: 0.70)
    }
}

// MARK: - Optical Control Center Capsule Slider (Dual-Layer Masked Contrast)
struct ControlCenterSlider: View {
    let icon: String
    let value: Double
    let range: ClosedRange<Double>
    let valueText: String
    var useAccentFill: Bool = false
    var disabled: Bool = false
    var onDragEnded: ((Double) -> Void)? = nil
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
                .font(.system(size: 12, weight: .medium))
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
            let trackBg = colorScheme == .dark ? Color.black.opacity(0.28) : Color.black.opacity(0.075)
            let fillColor = useAccentFill
                ? Color.accentColor
                : (colorScheme == .dark ? Color.white.opacity(0.94) : Color.white)
            let trackIconColor: Color = disabled ? .secondary : Color.primary.opacity(0.55)
            let trackTextColor: Color = disabled ? .secondary : Color.primary.opacity(0.68)
            let fillIconColor: Color = disabled ? .secondary : (useAccentFill ? .white : Color.black.opacity(0.76))
            let fillTextColor: Color = disabled ? .secondary : (useAccentFill ? .white : Color.black.opacity(0.82))

            ZStack(alignment: .leading) {
                Capsule().fill(trackBg)

                labelOverlay(iconColor: trackIconColor, textColor: trackTextColor, capWidth: h)

                if hasFill {
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(disabled ? Color.gray.opacity(0.3) : fillColor)
                            .shadow(
                                color: Color.black.opacity(colorScheme == .light ? 0.10 : 0.22),
                                radius: colorScheme == .light ? 2.0 : 1.5,
                                x: 0,
                                y: 0.5
                            )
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
                    .strokeBorder(
                        colorScheme == .dark
                            ? Color.white.opacity(isDragging ? 0.22 : 0.08)
                            : Color.black.opacity(isDragging ? 0.16 : 0.07),
                        lineWidth: 0.75
                    )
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
                    .onEnded { g in
                        guard !disabled else { return }
                        isDragging = false
                        let pct = max(0, min(1, Double(g.location.x / max(1, w))))
                        let mapped = range.lowerBound + pct * (range.upperBound - range.lowerBound)
                        onDragEnded?(mapped)
                    }
            )
        }
        .frame(height: 28)
        .opacity(disabled ? 0.45 : 1.0)
    }
}

// MARK: - Recessed Native Segmented Track (Zero Pill Soup, Elevated Neutral Thumb)
private struct SegmentedTrack<Item: Identifiable>: View {
    let items: [Item]
    let selectedID: Item.ID?
    let label: (Item) -> String
    let tooltip: (Item) -> String
    var monospaced: Bool = true
    let onSelect: (Item) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredID: Item.ID? = nil

    var body: some View {
        let surf = OpticalSurface(colorScheme: colorScheme)
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isSelected = selectedID == item.id
                let isHovered = hoveredID == item.id && !isSelected
                Button(action: { onSelect(item) }) {
                    Text(label(item))
                        .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: monospaced ? .rounded : .default))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.88)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .padding(.horizontal, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(
                                    isSelected
                                        ? surf.segmentThumb
                                        : (isHovered ? Color.primary.opacity(0.05) : Color.clear)
                                )
                                .shadow(
                                    color: isSelected ? surf.subtleShadow : Color.clear,
                                    radius: colorScheme == .light ? 2.0 : 1.0,
                                    x: 0,
                                    y: 0.5
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(isSelected ? surf.segmentThumbBorder : Color.clear, lineWidth: 0.6)
                        )
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredID = hovering ? item.id : (hoveredID == item.id ? nil : hoveredID)
                }
                .help(tooltip(item))
            }
        }
        .padding(2)
        .background(surf.recessedTrack, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(surf.cardBorder.opacity(0.75), lineWidth: 0.5)
        )
    }
}

// MARK: - Control Center Circular-Badge Mode Tile (Quiet Chrome + Restrained Accent)
private struct ControlCenterModeTile: View {
    let icon: String
    let label: String
    var badgeText: String? = nil
    var compactBadge: Bool = false
    var helpText: String? = nil
    @Binding var isOn: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        let surf = OpticalSurface(colorScheme: colorScheme)
        Button(action: {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
            isOn.toggle()
        }) {
            HStack(spacing: compactBadge ? 6 : 7) {
                ZStack {
                    Circle()
                        .fill(
                            isOn
                                ? Color.accentColor
                                : Color.primary.opacity(colorScheme == .dark ? 0.11 : 0.08)
                        )
                    Image(systemName: icon)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isOn ? Color.white : Color.secondary)
                }
                .frame(width: 22, height: 22)

                if compactBadge, let badge = badgeText, !badge.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(label)
                            .font(.system(size: 10.5, weight: isOn ? .semibold : .medium))
                            .foregroundStyle(isOn ? Color.primary : Color.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text(badge)
                            .font(.system(size: 8.5, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(isOn ? Color.accentColor : Color.secondary.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(height: 22, alignment: .leading)
                    Spacer(minLength: 0)
                } else {
                    Text(label)
                        .font(.system(size: 11, weight: isOn ? .semibold : .medium))
                        .foregroundStyle(isOn ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 2)
                    if let badge = badgeText, !badge.isEmpty {
                        Text(badge)
                            .font(.system(size: 9.5, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(isOn ? Color.accentColor : Color.secondary.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        isOn
                            ? surf.cardActiveFill
                            : (isHovered ? surf.cardActiveFill.opacity(0.8) : surf.cardFill)
                    )
                    .shadow(
                        color: colorScheme == .light ? surf.subtleShadow.opacity(isOn ? 0.9 : 0.5) : Color.clear,
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(surf.cardBorder, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(helpText ?? "")
    }
}

// MARK: - Minimalist Optical Adaptive Lux Curve Preview (Inside Advanced Drawer)
private struct AdaptiveCurveMiniGraph: View {
    let primaryCurve: AdaptiveLuxCurve
    let secondaryCurve: AdaptiveLuxCurve?
    let currentLux: Double?
    let isActive: Bool
    @Environment(\.colorScheme) private var colorScheme

    private let minLog: Double = 0.0   // 0 lx
    private let maxLog: Double = 3.25  // ~1780 lx

    private func xPos(logLux: Double, width: CGFloat) -> CGFloat {
        let norm = max(0.0, min(1.0, (logLux - minLog) / (maxLog - minLog)))
        return CGFloat(norm) * width
    }

    private func yPos(brightness: Double, height: CGFloat) -> CGFloat {
        let norm = max(0.0, min(1.0, brightness / 100.0))
        return height - CGFloat(norm) * height
    }

    var body: some View {
        let surf = OpticalSurface(colorScheme: colorScheme)
        VStack(spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    // Subtle 50% optical reference line
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h * 0.5))
                        p.addLine(to: CGPoint(x: w, y: h * 0.5))
                    }
                    .stroke(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07), style: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))

                    // Optional secondary curve (MacBook built-in logarithmic panel curve)
                    if let sec = secondaryCurve {
                        Path { p in
                            let steps = 40
                            for s in 0...steps {
                                let logL = minLog + (maxLog - minLog) * Double(s) / Double(steps)
                                let pt = CGPoint(x: xPos(logLux: logL, width: w), y: yPos(brightness: sec.evaluate(logLux: logL), height: h))
                                if s == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                            }
                        }
                        .stroke(Color.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1.0, dash: [3, 2.5]))
                    }

                    // Primary adaptive curve
                    Path { p in
                        let steps = 48
                        for s in 0...steps {
                            let logL = minLog + (maxLog - minLog) * Double(s) / Double(steps)
                            let pt = CGPoint(x: xPos(logLux: logL, width: w), y: yPos(brightness: primaryCurve.evaluate(logLux: logL), height: h))
                            if s == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                        }
                    }
                    .stroke(
                        isActive ? Color.accentColor : Color.secondary.opacity(0.7),
                        style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                    )

                    // 5 learned anchor points
                    ForEach(0..<AdaptiveLuxCurve.anchorLogLux.count, id: \.self) { i in
                        let cx = xPos(logLux: AdaptiveLuxCurve.anchorLogLux[i], width: w)
                        let cy = yPos(brightness: primaryCurve.anchors[i], height: h)
                        Circle()
                            .fill(isActive ? Color.accentColor.opacity(0.75) : Color.secondary.opacity(0.55))
                            .frame(width: 3.5, height: 3.5)
                            .position(x: cx, y: cy)
                    }

                    // Live current ambient Lux dot
                    if let lux = currentLux {
                        let logL = log10(max(0.0, lux) + 1.0)
                        let cx = xPos(logLux: logL, width: w)
                        let cy = yPos(brightness: primaryCurve.evaluate(logLux: logL), height: h)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 7, height: 7)
                            .overlay(
                                Circle()
                                    .stroke(isActive ? Color.accentColor : Color.secondary, lineWidth: 1.8)
                            )
                            .position(x: cx, y: cy)
                    }
                }
            }
            .frame(height: 40)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(surf.recessedTrack, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(surf.cardBorder.opacity(0.75), lineWidth: 0.5)
            )

            HStack {
                Text("2 lx")
                Spacer()
                Text("60 lx")
                Spacer()
                Text("1k lx")
            }
            .font(.system(size: 8.5, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Subtle Header Action Icon Button
private struct HeaderIconButton: View {
    let icon: String
    let helpText: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isHovered ? Color.primary : Color.secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isHovered ? Color.primary.opacity(0.08) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(helpText)
    }
}

// MARK: - Keyboard Keycap Badge (Used inside Advanced Drawer)
private struct KeyCap: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
            )
    }
}

// MARK: - Native NSMenu Anchor + Action Target (Pixel-Perfect Custom Label + True macOS Menu)
private final class MenuActionTarget: NSObject {
    let handler: () -> Void
    init(_ handler: @escaping () -> Void) { self.handler = handler }
    @objc func invoke() { handler() }
}

private struct MenuAnchorView: NSViewRepresentable {
    @Binding var anchorView: NSView?
    func makeNSView(context: Context) -> NSView {
        let v = NSView(frame: .zero)
        DispatchQueue.main.async { anchorView = v }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if anchorView !== nsView {
            DispatchQueue.main.async { anchorView = nsView }
        }
    }
}

// MARK: - Compact Native Resolution Dropdown Menu (Header Inline Pill)
private struct ResolutionMenuButton: View {
    let currentLabel: String
    let modes: [HiDPIResolution]
    let activeID: String?
    let onSelect: (HiDPIResolution) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false
    @State private var anchorView: NSView? = nil
    @State private var retainedTargets: [MenuActionTarget] = []

    private func showNativeMenu() {
        guard let anchor = anchorView else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        var targets: [MenuActionTarget] = []

        for res in modes {
            let target = MenuActionTarget { onSelect(res) }
            targets.append(target)
            let item = NSMenuItem(title: res.hint, action: #selector(MenuActionTarget.invoke), keyEquivalent: "")
            item.target = target
            item.state = (activeID == res.id) ? .on : .off
            menu.addItem(item)
        }
        retainedTargets = targets
        let popY: CGFloat = anchor.isFlipped ? (anchor.bounds.height + 4) : -4
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: popY), in: anchor)
    }

    var body: some View {
        Button(action: showNativeMenu) {
            HStack(spacing: 4) {
                Text(currentLabel)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 7.5, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(isHovered ? Color.primary : Color.secondary)
            .padding(.horizontal, 7.5)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        Color.primary.opacity(
                            colorScheme == .dark
                                ? (isHovered ? 0.13 : 0.08)
                                : (isHovered ? 0.10 : 0.06)
                        )
                    )
            )
            .background(MenuAnchorView(anchorView: $anchorView))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { isHovered = $0 }
        .help(L("scale.label"))
    }
}

// MARK: - Compact Universal Popover View (Calm Optical Control Center Aesthetic)
struct VesperPopoverView: View {
    @ObservedObject var controller: DisplayController
    @ObservedObject var updater: UpdateChecker
    @State private var showMore: Bool
    @State private var hoveredPresetID: String? = nil
    @State private var isDrawerHovered: Bool = false
    @State private var isUpdateBadgeHovered: Bool = false
    @State private var isCheckButtonHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    var onLayoutChange: (() -> Void)?

    init(
        controller: DisplayController,
        updater: UpdateChecker = UpdateChecker(),
        initialShowMore: Bool = false,
        onLayoutChange: (() -> Void)? = nil
    ) {
        self.controller = controller
        self.updater = updater
        self._showMore = State(initialValue: initialShowMore)
        self.onLayoutChange = onLayoutChange
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.3.1"
    }

    private var sensorBadgeText: String? {
        guard controller.ambientSensorAvailable else { return nil }
        if controller.ambientLidClosed {
            return controller.ambientAutoBrightness ? L("sensor.lid.closed") : nil
        }
        if let lux = controller.currentAmbientLux {
            return "\(Int(lux.rounded())) lx"
        }
        return nil
    }

    private var drawerCollapsedLabel: String {
        let hasDDC = controller.externalDisplays.contains { $0.backend == .ddc }
        return hasDDC ? L("more.show") : L("more.show.simple")
    }

    var body: some View {
        let surf = OpticalSurface(colorScheme: colorScheme)

        VStack(spacing: 12) {
            // 1. Quiet Header Bar
            HStack(spacing: 6) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Vesper")
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text("v\(appVersion)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
                if let update = updater.availableUpdate {
                    Button(action: { updater.openReleasePage() }) {
                        HStack(spacing: 2.5) {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(update.tag)
                                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(Color.accentColor.opacity(
                                    colorScheme == .dark
                                        ? (isUpdateBadgeHovered ? 0.30 : 0.20)
                                        : (isUpdateBadgeHovered ? 0.20 : 0.13)
                                ))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 0.6)
                        )
                        .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .onHover { isUpdateBadgeHovered = $0 }
                    .help(L("update.available.help", update.tag))
                }
                Spacer()
                HStack(spacing: 2) {
                    HeaderIconButton(icon: "arrow.clockwise", helpText: L("refresh.help")) {
                        controller.refreshHardware(forceCapabilityProbe: true)
                    }
                    HeaderIconButton(icon: "power", helpText: L("quit.help")) {
                        NSApp.terminate(nil)
                    }
                }
            }
            .padding(.horizontal, 2)

            // 2. Display Cards (External Monitors + Built-in Display)
            VStack(spacing: 8) {
                ForEach(controller.externalDisplays) { disp in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "display")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 14)
                            Text(disp.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 6)
                            if !disp.availableResolutions.isEmpty {
                                ResolutionMenuButton(
                                    currentLabel: disp.activeResolutionLabel ?? L("scale.label"),
                                    modes: disp.availableResolutions,
                                    activeID: disp.activeResolutionID
                                ) { res in
                                    controller.setHiDPIResolution(res, for: disp.id, isBuiltIn: false)
                                }
                            }
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(disp.backend.isHardware ? surf.statusGreen : surf.statusSoft)
                                    .frame(width: 5.5, height: 5.5)
                                Text(disp.backend.badgeText)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .fixedSize()
                        }

                        ControlCenterSlider(
                            icon: "sun.max.fill",
                            value: disp.brightness,
                            range: 0...100,
                            valueText: "\(Int(disp.brightness))%",
                            onDragEnded: { controller.commitExternalAmbientLearn($0, for: disp.id) }
                        ) { controller.setExternalBrightness($0, for: disp.id, deferAmbientLearn: true) }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(surf.cardFill)
                            .shadow(
                                color: colorScheme == .light ? surf.subtleShadow.opacity(0.6) : Color.clear,
                                radius: 2,
                                x: 0,
                                y: 1
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(surf.cardBorder, lineWidth: 0.75)
                    )
                }

                // Built-in Mac Display Card
                if controller.builtInAvailable {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "laptopcomputer")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 14)
                            Text(controller.builtInName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            if !controller.builtInResolutions.isEmpty {
                                ResolutionMenuButton(
                                    currentLabel: controller.activeBuiltInResolutionLabel ?? L("scale.label"),
                                    modes: controller.builtInResolutions,
                                    activeID: controller.activeBuiltInResolutionID
                                ) { res in
                                    controller.setBuiltInHiDPIResolution(res)
                                }
                            }
                            if controller.canBlackoutBuiltIn {
                                Button(action: { controller.toggleBuiltInBlackout() }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: controller.isBuiltInBlackout ? "sun.max.fill" : "moon.fill")
                                            .font(.system(size: 9.5, weight: .semibold))
                                        Text(controller.isBuiltInBlackout ? L("builtin.wake") : L("builtin.blackout"))
                                            .font(.system(size: 10, weight: .medium))
                                    }
                                    .padding(.horizontal, 7.5)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(
                                                controller.isBuiltInBlackout
                                                    ? Color.accentColor.opacity(colorScheme == .dark ? 0.24 : 0.14)
                                                    : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.06)
                                            )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(
                                                controller.isBuiltInBlackout
                                                    ? Color.accentColor.opacity(0.45)
                                                    : Color.clear,
                                                lineWidth: 0.6
                                            )
                                    )
                                    .foregroundStyle(controller.isBuiltInBlackout ? Color.accentColor : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .fixedSize()
                                .help(L("builtin.blackout.help"))
                            }
                        }

                        ControlCenterSlider(
                            icon: "laptopcomputer",
                            value: controller.builtInBrightness,
                            range: 0...100,
                            valueText: controller.isBuiltInBlackout ? L("builtin.off") : "\(Int(controller.builtInBrightness))%",
                            onDragEnded: { controller.commitBuiltInAmbientLearn($0) }
                        ) { controller.setBuiltInBrightness($0, deferAmbientLearn: true) }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(surf.cardFill)
                            .shadow(
                                color: colorScheme == .light ? surf.subtleShadow.opacity(0.6) : Color.clear,
                                radius: 2,
                                x: 0,
                                y: 1
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(surf.cardBorder, lineWidth: 0.75)
                    )
                }
            }

            // 3. Unified Scene Strip (Quiet Surface + Nested 8pt Radius + Accent Icon)
            HStack(spacing: 4) {
                ForEach(DisplayController.presets) { preset in
                    let active = controller.activePresetID == preset.id
                    let hovered = hoveredPresetID == preset.id && !active
                    Button(action: { controller.applyPreset(preset) }) {
                        VStack(spacing: 4) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 13, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? Color.accentColor : Color.secondary)
                            Text(preset.name)
                                .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                                .foregroundStyle(active ? Color.primary : Color.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    active
                                        ? surf.segmentThumb
                                        : (hovered ? Color.primary.opacity(0.05) : Color.clear)
                                )
                                .shadow(
                                    color: active ? surf.subtleShadow : Color.clear,
                                    radius: colorScheme == .light ? 2.0 : 1.0,
                                    x: 0,
                                    y: 0.5
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(active ? surf.segmentThumbBorder : Color.clear, lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                    .onHover { h in
                        hoveredPresetID = h ? preset.id : (hoveredPresetID == preset.id ? nil : hoveredPresetID)
                    }
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(surf.cardFill)
                    .shadow(
                        color: colorScheme == .light ? surf.subtleShadow.opacity(0.5) : Color.clear,
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(surf.cardBorder, lineWidth: 0.75)
            )

            // 4. Control Center Mode Tiles (2x2 Grid when Sync + Sensor both available, else single row)
            if controller.totalDisplayCount >= 2 && controller.ambientSensorAvailable {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        ControlCenterModeTile(icon: "link", label: L("toggle.sync"), isOn: $controller.syncToMac)
                        ControlCenterModeTile(
                            icon: "sun.max.fill",
                            label: L("toggle.sensor"),
                            badgeText: sensorBadgeText,
                            helpText: L("sensor.help"),
                            isOn: $controller.ambientAutoBrightness
                        )
                    }
                    HStack(spacing: 8) {
                        ControlCenterModeTile(icon: "sunset.fill", label: L("toggle.sunset"), isOn: $controller.sunsetAutoDim)
                        ControlCenterModeTile(icon: "cup.and.saucer.fill", label: L("toggle.awake"), isOn: $controller.keepAwake)
                    }
                }
            } else {
                HStack(spacing: 8) {
                    if controller.totalDisplayCount >= 2 {
                        ControlCenterModeTile(icon: "link", label: L("toggle.sync"), isOn: $controller.syncToMac)
                    } else if controller.ambientSensorAvailable {
                        ControlCenterModeTile(
                            icon: "sun.max.fill",
                            label: L("toggle.sensor"),
                            badgeText: sensorBadgeText,
                            compactBadge: true,
                            helpText: L("sensor.help"),
                            isOn: $controller.ambientAutoBrightness
                        )
                    }
                    ControlCenterModeTile(icon: "sunset.fill", label: L("toggle.sunset"), isOn: $controller.sunsetAutoDim)
                    ControlCenterModeTile(icon: "cup.and.saucer.fill", label: L("toggle.awake"), isOn: $controller.keepAwake)
                }
            }

            // 5. Quiet Disclosure Footer & Advanced Controls Drawer
            VStack(spacing: 8) {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showMore.toggle()
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        onLayoutChange?()
                    }
                }) {
                    HStack(spacing: 6) {
                        Text(showMore ? L("more.hide") : drawerCollapsedLabel)
                            .font(.system(size: 10.5, weight: .medium))
                        Spacer()
                        Image(systemName: showMore ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(isDrawerHovered ? Color.primary : Color.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isDrawerHovered ? Color.primary.opacity(0.05) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .onHover { isDrawerHovered = $0 }

                if showMore {
                    VStack(alignment: .leading, spacing: 10) {
                        let ddcDisplays = controller.externalDisplays.filter { $0.backend == .ddc }
                        if ddcDisplays.count >= 2 {
                            SegmentedTrack(
                                items: ddcDisplays,
                                selectedID: controller.activeAdvancedDisplay?.id,
                                label: { $0.name },
                                tooltip: { $0.name },
                                monospaced: false
                            ) { d in
                                controller.selectedAdvancedDisplayID = d.id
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
                            HStack(spacing: 10) {
                                Text(L("input.label"))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                                SegmentedTrack(
                                    items: adv.availableInputs,
                                    selectedID: adv.activeInput,
                                    label: { $0.label },
                                    tooltip: { $0.label },
                                    monospaced: false
                                ) { src in
                                    controller.setInputSource(src, for: adv.id)
                                }
                            }
                        }

                        Divider().opacity(0.45)

                        if controller.ambientSensorAvailable {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Text(L("sensor.drawer.label"))
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.primary.opacity(0.9))
                                    if controller.ambientLidClosed {
                                        Text(L("sensor.lid.closed"))
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    } else if let lux = controller.currentAmbientLux {
                                        Text("\(Int(lux.rounded())) lx")
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(.secondary)
                                    }
                                    if controller.isCircadianSofteningActive {
                                        Text(L("sensor.circadian.tag"))
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundStyle(Color.accentColor)
                                    }
                                    Spacer()
                                    if controller.hasAmbientCurveCustomization {
                                        Button(action: { controller.resetAmbientCurves() }) {
                                            Text(L("sensor.reset.bias"))
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundStyle(Color.accentColor)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2.5)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                        .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.18 : 0.10))
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }

                                AdaptiveCurveMiniGraph(
                                    primaryCurve: controller.externalDisplays.isEmpty
                                        ? controller.previewBuiltInCurve
                                        : controller.previewExternalCurve,
                                    secondaryCurve: (!controller.externalDisplays.isEmpty && controller.builtInAvailable)
                                        ? controller.previewBuiltInCurve
                                        : nil,
                                    currentLux: controller.ambientLidClosed ? nil : controller.currentAmbientLux,
                                    isActive: controller.ambientAutoBrightness
                                )
                            }
                        }

                        HStack {
                            Text(L("launch.at.login"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary.opacity(0.9))
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { controller.launchAtLogin },
                                set: { controller.toggleLaunchAtLogin($0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                        }

                        // Quiet GitHub Releases Update Row
                        HStack(spacing: 6) {
                            Text(L("update.label"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary.opacity(0.9))
                            if case .checking = updater.status {
                                Text(L("update.checking"))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                            } else if case .upToDate = updater.status {
                                Text(L("update.uptodate"))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(surf.statusGreen)
                            } else if case .failed = updater.status {
                                Text(L("update.failed"))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let update = updater.availableUpdate {
                                Button(action: { updater.openReleasePage() }) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 8.5, weight: .bold))
                                        Text(L("update.download", update.tag))
                                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.accentColor.opacity(colorScheme == .dark ? 0.24 : 0.14))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 0.6)
                                    )
                                    .foregroundStyle(Color.accentColor)
                                }
                                .buttonStyle(.plain)
                                .fixedSize()
                                .help(L("update.available.help", update.tag))
                            } else {
                                Button(action: { updater.checkForUpdates(manual: true) }) {
                                    Text(L("update.check"))
                                        .font(.system(size: 10, weight: .medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .fill(
                                                    Color.primary.opacity(
                                                        colorScheme == .dark
                                                            ? (isCheckButtonHovered ? 0.13 : 0.08)
                                                            : (isCheckButtonHovered ? 0.10 : 0.06)
                                                    )
                                                )
                                        )
                                        .foregroundStyle(isCheckButtonHovered ? Color.primary : Color.secondary)
                                }
                                .buttonStyle(.plain)
                                .fixedSize()
                                .disabled(updater.status == .checking)
                                .opacity(updater.status == .checking ? 0.55 : 1.0)
                                .onHover { isCheckButtonHovered = $0 }
                            }
                        }

                        // Clean Keyboard Keycaps Legend tucked neatly inside drawer
                        HStack(spacing: 6) {
                            KeyCap(text: "⌃⌥↑↓")
                            if controller.canBlackoutBuiltIn {
                                KeyCap(text: "⌃⌥B")
                            }
                            Spacer()
                            Text(controller.canBlackoutBuiltIn ? L("hint.gestures") : L("hint.gestures.single"))
                                .font(.system(size: 9.5))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(surf.cardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(surf.cardBorder, lineWidth: 0.75)
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .padding(16)
        .frame(width: 344)
        .fixedSize(horizontal: false, vertical: true)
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
    private let updater = UpdateChecker()
    private let hotKeys = HotKeyManager()
    private var popoverLastClosedAt: Date = .distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller = DisplayController()
        controller.onStatusIconNeedUpdate = { [weak self] in
            self?.updateStatusIcon()
        }
        updater.scheduleAutoCheck()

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
            rootView: VesperPopoverView(controller: controller, updater: updater) { [weak self] in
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
        DisplayController.migrateLegacyBundleIfNeeded()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
