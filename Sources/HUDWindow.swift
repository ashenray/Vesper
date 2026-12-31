import AppKit
import SwiftUI

final class HUDWindow {
    static let shared = HUDWindow()

    private var window: NSWindow?
    private var hideWorkItem: DispatchWorkItem?
    private var showGeneration: Int = 0

    func show(icon: String, title: String, progress: Double?, subtitle: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.showGeneration &+= 1
            let gen = self.showGeneration

            let view = VesperHUDView(icon: icon, title: title, progress: progress, subtitle: subtitle)
            let hosting = NSHostingView(rootView: view)
            let size = CGSize(width: 268, height: progress != nil ? 76 : 58)

            let targetScreen = NSScreen.screens.first(where: { s in
                let id = (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
                return CGDisplayIsBuiltin(id) == 0
            }) ?? NSScreen.main

            let screenFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let origin = CGPoint(
                x: screenFrame.midX - size.width / 2,
                y: screenFrame.minY + 86
            )

            if self.window == nil {
                let w = NSWindow(
                    contentRect: NSRect(origin: origin, size: size),
                    styleMask: [.borderless],
                    backing: .buffered,
                    defer: false
                )
                w.isOpaque = false
                w.backgroundColor = .clear
                w.hasShadow = true
                w.ignoresMouseEvents = true
                w.level = .floating
                w.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
                self.window = w
            }

            self.hideWorkItem?.cancel()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.0
                self.window?.animator().alphaValue = 1.0
            }
            self.window?.setFrame(NSRect(origin: origin, size: size), display: true)
            self.window?.contentView = hosting
            self.window?.alphaValue = 1.0
            self.window?.orderFrontRegardless()

            let item = DispatchWorkItem { [weak self] in
                guard let self, self.showGeneration == gen else { return }
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.28
                    self.window?.animator().alphaValue = 0.0
                } completionHandler: {
                    DispatchQueue.main.async {
                        guard self.showGeneration == gen else { return }
                        self.window?.orderOut(nil)
                    }
                }
            }
            self.hideWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.15, execute: item)
        }
    }
}

private struct VesperHUDView: View {
    let icon: String
    let title: String
    let progress: Double?
    let subtitle: String

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            if let progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.14))
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: max(5, geo.size.width * CGFloat(max(0, min(1, progress)))))
                    }
                }
                .frame(height: 5)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.45), lineWidth: 0.8)
        )
    }
}
