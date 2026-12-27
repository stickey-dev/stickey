import Cocoa

/// A small animated picture of System Settings that plays the setup clicks in a loop: open the page,
/// add SticKey with +, choose Override System Protections, allow the warning, done. Drawn, not a
/// screenshot, so it stays sharp and matches light and dark mode.
final class SetupDemoView: NSView {
    /// Which of the welcome window's steps the current scene shows (1-based), for highlighting.
    var onScene: ((Int) -> Void)?

    private var scene = 0
    private var t: CGFloat = 0          // 0…1 progress within the scene
    private var timer: Timer?
    private let sceneSeconds: CGFloat = 2.4
    private let captions = [
        "Opens System & App Protection Override",
        "Click SticKey, or + to add it",
        "Choose Override System Protections",
        "Click each OK, then Allow",
        "Done: SticKey can hold your key",
    ]
    /// Welcome-window step each scene belongs to.
    private let stepForScene = [2, 3, 4, 5, 6]

    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 516, height: 232) }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        guard window != nil else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { t = 0.9; needsDisplay = true }
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.tick() }
        onScene?(stepForScene[scene])
    }

    private func tick() {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        t += reduce ? 1 / (sceneSeconds * 30) * 0.5 : 1 / (sceneSeconds * 30)
        if t >= 1 {
            t = reduce ? 0.9 : 0
            scene = (scene + 1) % captions.count
            onScene?(stepForScene[scene])
        }
        needsDisplay = true
    }

    // MARK: Drawing

    private var dark: Bool { effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua }
    private func c(_ light: UInt32, _ darkHex: UInt32, _ a: CGFloat = 1) -> NSColor {
        let h = dark ? darkHex : light
        return NSColor(srgbRed: CGFloat((h >> 16) & 0xff) / 255, green: CGFloat((h >> 8) & 0xff) / 255,
                       blue: CGFloat(h & 0xff) / 255, alpha: a)
    }
    private var accent: NSColor { NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue }
    private func ease(_ x: CGFloat) -> CGFloat { let v = max(0, min(1, x)); return v * v * (3 - 2 * v) }
    private func text(_ s: String, _ p: NSPoint, size: CGFloat = 11, weight: NSFont.Weight = .regular,
                      color: NSColor? = nil) {
        (s as NSString).draw(at: p, withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                     .foregroundColor: color ?? c(0x1d1d1f, 0xf2f2f2)])
    }
    private func box(_ r: NSRect, _ radius: CGFloat, fill: NSColor, stroke: NSColor? = nil) {
        let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
        fill.setFill(); p.fill()
        if let s = stroke { s.setStroke(); p.lineWidth = 1; p.stroke() }
    }

    override func draw(_ dirty: NSRect) {
        let W = bounds.width
        // Window frame
        let win = NSRect(x: 0.5, y: 0.5, width: W - 1, height: 196)
        box(win, 10, fill: c(0xf5f5f7, 0x232325), stroke: c(0xd2d2d7, 0x3a3a3c))
        for (i, col) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
            col.withAlphaComponent(0.85).setFill()
            NSBezierPath(ovalIn: NSRect(x: 12 + CGFloat(i) * 16, y: 11, width: 10, height: 10)).fill()
        }
        // Sidebar
        box(NSRect(x: 8, y: 30, width: 132, height: 158), 6, fill: c(0xe8e8ed, 0x2c2c2e))
        let side = ["Wi-Fi", "Bluetooth", "General", "Privacy & Security", "Desktop & Dock"]
        for (i, s) in side.enumerated() {
            let y = 38 + CGFloat(i) * 24
            let sel = i == 3
            if sel { box(NSRect(x: 12, y: y - 2, width: 124, height: 20), 5, fill: accent) }
            text(s, NSPoint(x: 20, y: y), color: sel ? .white : nil)
        }
        // Main pane
        let mx: CGFloat = 152
        text("System & App Protection Override", NSPoint(x: mx, y: 32), size: 13, weight: .semibold)
        let listR = NSRect(x: mx, y: 56, width: W - mx - 12, height: 110)
        box(listR, 8, fill: c(0xffffff, 0x1c1c1e), stroke: c(0xe0e0e5, 0x3a3a3c))
        // Rows: an existing app, and SticKey once added
        func row(_ i: Int, _ name: String, _ icon: NSImage?, _ detail: String, highlight: Bool = false, alpha: CGFloat = 1) {
            let y = listR.minY + 8 + CGFloat(i) * 30
            if highlight { box(NSRect(x: listR.minX + 6, y: y - 3, width: listR.width - 12, height: 26), 6, fill: accent.withAlphaComponent(0.18)) }
            if let icon = icon {
                icon.draw(in: NSRect(x: listR.minX + 12, y: y, width: 20, height: 20), from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
            } else {
                box(NSRect(x: listR.minX + 12, y: y, width: 20, height: 20), 5, fill: NSColor.systemBlue.withAlphaComponent(0.7 * alpha))
            }
            text(name, NSPoint(x: listR.minX + 40, y: y + 3), size: 12, color: c(0x1d1d1f, 0xf2f2f2).withAlphaComponent(alpha))
            let dw = (detail as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 11)]).width
            text(detail, NSPoint(x: listR.maxX - 12 - dw, y: y + 4), color: (detail.hasPrefix("✓") ? c(0x28a745, 0x32d74b) : c(0x6e6e73, 0x98989d)).withAlphaComponent(alpha))
        }
        row(0, "Other App", nil, "Off")
        let added = scene >= 1 && !(scene == 1 && t < 0.45)
        if added {
            let a = scene == 1 ? ease((t - 0.45) / 0.2) : 1
            let detail = scene >= 4 ? "✓ Override" : (scene >= 2 ? "Choosing…" : "Off")
            row(1, "SticKey", NSApp.applicationIconImage, detail, highlight: scene >= 1 && scene <= 3, alpha: a)
        }
        // + / − buttons under the list
        let plusR = NSRect(x: mx, y: listR.maxY + 6, width: 22, height: 20)
        box(plusR, 4, fill: c(0xffffff, 0x2c2c2e), stroke: c(0xd2d2d7, 0x48484a))
        text("+", NSPoint(x: plusR.minX + 6.5, y: plusR.minY + 1.5), size: 13, weight: .medium)
        box(NSRect(x: mx + 24, y: listR.maxY + 6, width: 22, height: 20), 4, fill: c(0xffffff, 0x2c2c2e), stroke: c(0xd2d2d7, 0x48484a))
        text("−", NSPoint(x: mx + 30.5, y: listR.maxY + 7.5), size: 13, weight: .medium)

        // Scene overlays
        var cursorFrom = NSPoint(x: 70, y: 90), cursorTo = NSPoint(x: 70, y: 90), clickAt: CGFloat = 0.55
        switch scene {
        case 0:
            cursorFrom = NSPoint(x: 300, y: 150); cursorTo = NSPoint(x: 80, y: 112)
        case 1:
            cursorFrom = NSPoint(x: 80, y: 112); cursorTo = NSPoint(x: plusR.midX, y: plusR.midY); clickAt = 0.4
        case 2:
            drawChoice(progress: t)
            cursorFrom = NSPoint(x: plusR.midX, y: plusR.midY); cursorTo = NSPoint(x: bounds.width - 150, y: 146)
        case 3:
            drawWarning(progress: t)
            cursorFrom = NSPoint(x: bounds.width - 150, y: 146); cursorTo = NSPoint(x: W / 2 + 70, y: 160); clickAt = 0.75
        default:
            cursorFrom = NSPoint(x: W / 2 + 70, y: 160); cursorTo = NSPoint(x: W - 80, y: 100); clickAt = 2
        }
        let k = ease(t / clickAt)
        let p = NSPoint(x: cursorFrom.x + (cursorTo.x - cursorFrom.x) * k, y: cursorFrom.y + (cursorTo.y - cursorFrom.y) * k)
        if t > clickAt && t < clickAt + 0.18 {   // click ripple
            let r = 6 + (t - clickAt) * 80
            accent.withAlphaComponent(0.5 * (1 - (t - clickAt) / 0.18)).setStroke()
            let ring = NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)); ring.lineWidth = 2; ring.stroke()
        }
        drawCursor(at: p)

        // Caption with step number
        let step = stepForScene[scene]
        box(NSRect(x: 0, y: 206, width: 22, height: 22), 6, fill: NSColor(srgbRed: 1, green: 0.82, blue: 0.25, alpha: 1))
        let ns = "\(step)" as NSString
        let nw = ns.size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .bold)]).width
        text("\(step)", NSPoint(x: 11 - nw / 2, y: 209), size: 12, weight: .bold, color: .black)
        text(captions[scene], NSPoint(x: 30, y: 208), size: 13, weight: .medium)
        // progress dots
        for i in 0..<captions.count {
            (i == scene ? accent : c(0xc7c7cc, 0x48484a)).setFill()
            NSBezierPath(ovalIn: NSRect(x: W - 12 - CGFloat(captions.count - 1 - i) * 12, y: 214, width: 6, height: 6)).fill()
        }
    }

    private func drawChoice(progress: CGFloat) {
        let a = ease(progress / 0.2)
        let r = NSRect(x: bounds.width - 230, y: 104, width: 210, height: 66)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow(); sh.shadowBlurRadius = 10; sh.shadowColor = NSColor.black.withAlphaComponent(0.25 * a); sh.set()
        box(r, 8, fill: c(0xffffff, 0x2c2c2e).withAlphaComponent(a))
        NSGraphicsContext.restoreGraphicsState()
        let picked = progress > 0.6
        for (i, s) in ["Choose Apps", "Override System Protections"].enumerated() {
            let y = r.minY + 12 + CGFloat(i) * 26
            let on = (i == 1 && picked) || (i == 0 && !picked)
            let dot = NSRect(x: r.minX + 12, y: y + 1, width: 13, height: 13)
            c(0x8e8e93, 0x98989d, a).setStroke()
            let o = NSBezierPath(ovalIn: dot); o.lineWidth = 1; o.stroke()
            if on { accent.withAlphaComponent(a).setFill(); NSBezierPath(ovalIn: dot.insetBy(dx: 3, dy: 3)).fill() }
            text(s, NSPoint(x: r.minX + 32, y: y), size: 12, weight: i == 1 ? .semibold : .regular,
                 color: c(0x1d1d1f, 0xf2f2f2).withAlphaComponent(a))
        }
    }

    private func drawWarning(progress: CGFloat) {
        let a = ease(progress / 0.15)
        let W = bounds.width
        let r = NSRect(x: W / 2 - 150, y: 40, width: 300, height: 140)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow(); sh.shadowBlurRadius = 14; sh.shadowColor = NSColor.black.withAlphaComponent(0.3 * a); sh.set()
        box(r, 10, fill: c(0xffffff, 0x2c2c2e).withAlphaComponent(a))
        NSGraphicsContext.restoreGraphicsState()
        text("Allow System & App Protection Override?", NSPoint(x: r.minX + 14, y: r.minY + 12), size: 12, weight: .semibold,
             color: c(0x1d1d1f, 0xf2f2f2).withAlphaComponent(a))
        for i in 0..<3 {
            let y = r.minY + 36 + CGFloat(i) * 24
            box(NSRect(x: r.minX + 14, y: y + 4, width: 170, height: 7), 3.5, fill: c(0xdcdce1, 0x48484a, a))
            let done = progress > 0.2 + CGFloat(i) * 0.15
            let ok = NSRect(x: r.maxX - 54, y: y, width: 40, height: 18)
            box(ok, 5, fill: (done ? NSColor.systemGreen : NSColor.systemRed).withAlphaComponent(0.9 * a))
            text(done ? "✓" : "OK", NSPoint(x: ok.minX + (done ? 15 : 11), y: ok.minY + 2), size: 11, weight: .bold, color: .white)
        }
        let allowOn = progress > 0.65
        let allow = NSRect(x: r.midX - 10, y: r.maxY - 28, width: 150, height: 20)
        box(allow, 6, fill: (allowOn ? accent : c(0xb8b8be, 0x5a5a5e)).withAlphaComponent(a))
        text("Allow…", NSPoint(x: allow.minX + 52, y: allow.minY + 3), size: 11, weight: .semibold, color: NSColor.white.withAlphaComponent(a))
    }

    private func drawCursor(at p: NSPoint) {
        let path = NSBezierPath()
        path.move(to: p)
        path.line(to: NSPoint(x: p.x, y: p.y + 16))
        path.line(to: NSPoint(x: p.x + 4.2, y: p.y + 12.2))
        path.line(to: NSPoint(x: p.x + 7.2, y: p.y + 18.4))
        path.line(to: NSPoint(x: p.x + 9.6, y: p.y + 17.3))
        path.line(to: NSPoint(x: p.x + 6.7, y: p.y + 11.3))
        path.line(to: NSPoint(x: p.x + 12, y: p.y + 11.3))
        path.close()
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow(); sh.shadowBlurRadius = 2; sh.shadowOffset = NSSize(width: 0, height: -1); sh.shadowColor = NSColor.black.withAlphaComponent(0.4); sh.set()
        NSColor.black.setFill(); path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.setStroke(); path.lineWidth = 1.2; path.stroke()
    }
}
