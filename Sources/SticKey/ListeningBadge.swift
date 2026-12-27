import Cocoa

/// A small pill near the top of the screen while the key is latched, so you can
/// always see that SticKey is holding it, whichever app is in front.
final class ListeningBadge {
    static let shared = ListeningBadge()

    private var panel: NSPanel?
    private let label = NSTextField(labelWithString: "")
    private let dot = NSView()
    private var pulse: Timer?

    func update(held: Bool) {
        guard held, Settings.shared.showBadge else { hide(); return }
        show()
    }

    private func show() {
        let key = Settings.shared.latchKey
        let hint = Settings.shared.releaseOnInput ? "Enter sends · tap \(key.tapTitle) to stop"
                                                  : "Tap \(key.tapTitle) to stop"
        label.stringValue = "Holding \(key.shortTitle)   \(hint)"
        let p = panel ?? makePanel()
        panel = p
        label.sizeToFit()
        let w = label.frame.width + 50, h: CGFloat = 32
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        p.setFrame(NSRect(x: vf.midX - w / 2, y: vf.maxY - h - 10, width: w, height: h), display: true)
        label.frame.origin = NSPoint(x: 34, y: (h - label.frame.height) / 2)
        p.orderFrontRegardless()
        startPulse()
    }

    private func hide() {
        pulse?.invalidate()
        pulse = nil
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let bg = NSView()
        bg.wantsLayer = true
        bg.layer?.backgroundColor = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.09, alpha: 0.94).cgColor
        bg.layer?.cornerRadius = 16
        bg.autoresizingMask = [.width, .height]
        p.contentView = bg

        dot.wantsLayer = true
        dot.layer?.backgroundColor = NSColor(srgbRed: 1, green: 0.82, blue: 0.25, alpha: 1).cgColor
        dot.layer?.cornerRadius = 5
        dot.frame = NSRect(x: 16, y: 11, width: 10, height: 10)
        bg.addSubview(dot)

        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = NSColor(srgbRed: 1, green: 0.95, blue: 0.78, alpha: 1)
        bg.addSubview(label)
        return p
    }

    private func startPulse() {
        guard pulse == nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        var on = true
        pulse = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            on.toggle()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.5
                self?.dot.animator().alphaValue = on ? 1 : 0.35
            }
        }
    }
}
