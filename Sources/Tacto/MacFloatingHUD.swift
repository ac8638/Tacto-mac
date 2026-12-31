import AppKit
import Foundation

// MARK: - Minimalist Apple OSD-Style Translucent Floating HUD (Non-Activating · Never Steals Focus)

public final class MacFloatingHUD {
    public static let shared = MacFloatingHUD()

    private var panel: NSPanel?
    private var iconField: NSTextField?
    private var titleField: NSTextField?
    private var subtitleField: NSTextField?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    public func show(icon: String, title: String, subtitle: String = "") {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            guard AppStateStore.shared.config.effectiveShowMacHUD else { return }
            // Skip in headless self-test mode
            if CommandLine.arguments.contains("--self-test") { return }

            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanTitle.isEmpty else { return }

            self.ensurePanelCreated()
            guard let panel = self.panel else { return }

            self.iconField?.stringValue = icon.isEmpty ? "🎛️" : icon
            self.titleField?.stringValue = cleanTitle
            self.subtitleField?.stringValue = subtitle
            self.subtitleField?.isHidden = subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

            // Size dynamically to fit text comfortably
            let textLen = max(cleanTitle.count, subtitle.count)
            let width = min(460.0, max(250.0, CGFloat(textLen) * 8.6 + 96.0))
            let height: CGFloat = subtitle.isEmpty ? 54.0 : 62.0

            let mouseLoc = NSEvent.mouseLocation
            let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) })
                ?? NSScreen.main
                ?? NSScreen.screens.first

            if let scr = targetScreen {
                let vf = scr.visibleFrame
                let x = round(vf.midX - width * 0.5)
                let y = round(vf.minY + 68.0)
                panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
            }

            self.hideWorkItem?.cancel()

            if !panel.isVisible || panel.alphaValue < 0.1 {
                panel.alphaValue = 0.0
                panel.orderFrontRegardless()
            }

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                panel.animator().alphaValue = 1.0
            }

            let work = DispatchWorkItem { [weak self] in
                guard let self = self, let p = self.panel else { return }
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.26
                    p.animator().alphaValue = 0.0
                }, completionHandler: {
                    if p.alphaValue <= 0.02 {
                        p.orderOut(nil)
                    }
                })
            }
            self.hideWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.25, execute: work)
        }
    }

    private func ensurePanelCreated() {
        if panel != nil { return }

        let rect = NSRect(x: 0, y: 0, width: 300, height: 58)
        let p = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isReleasedWhenClosed = false
        p.isFloatingPanel = true
        p.becomesKeyOnlyIfNeeded = true
        p.hidesOnDeactivate = false
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]

        let fx = NSVisualEffectView(frame: rect)
        fx.autoresizingMask = [.width, .height]
        fx.material = .hudWindow
        fx.blendingMode = .behindWindow
        fx.state = .active
        fx.appearance = NSAppearance(named: .darkAqua)
        fx.wantsLayer = true
        fx.layer?.cornerRadius = 27
        fx.layer?.cornerCurve = .continuous
        fx.layer?.masksToBounds = true
        fx.layer?.borderWidth = 1.0
        fx.layer?.borderColor = NSColor(white: 1.0, alpha: 0.22).cgColor

        let ico = NSTextField(labelWithString: "🎛️")
        ico.font = NSFont.systemFont(ofSize: 22, weight: .semibold)
        ico.alignment = .center
        ico.translatesAutoresizingMaskIntoConstraints = false

        let ttl = NSTextField(labelWithString: "Tacto")
        ttl.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        ttl.textColor = NSColor(white: 0.98, alpha: 1.0)
        ttl.lineBreakMode = .byTruncatingTail
        ttl.translatesAutoresizingMaskIntoConstraints = false

        let sub = NSTextField(labelWithString: "")
        sub.font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .medium)
        sub.textColor = NSColor(white: 0.72, alpha: 1.0)
        sub.lineBreakMode = .byTruncatingTail
        sub.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [ttl, sub])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 1.5
        stack.translatesAutoresizingMaskIntoConstraints = false

        fx.addSubview(ico)
        fx.addSubview(stack)

        NSLayoutConstraint.activate([
            ico.leadingAnchor.constraint(equalTo: fx.leadingAnchor, constant: 18),
            ico.centerYAnchor.constraint(equalTo: fx.centerYAnchor),
            ico.widthAnchor.constraint(equalToConstant: 30),

            stack.leadingAnchor.constraint(equalTo: ico.trailingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: fx.trailingAnchor, constant: -18),
            stack.centerYAnchor.constraint(equalTo: fx.centerYAnchor)
        ])

        p.contentView = fx
        self.panel = p
        self.iconField = ico
        self.titleField = ttl
        self.subtitleField = sub
    }
}
