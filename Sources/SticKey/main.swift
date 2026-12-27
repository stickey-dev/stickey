import Cocoa

enum Log {
    static func info(_ s: String) {
        print("\(ISO8601DateFormatter().string(from: Date())) \(s)")
        fflush(stdout)
    }
}

/// Menu bar icon: a keycap with a pin. Filled while the key is latched;
/// a small "!" when the keyboard permission is missing.
enum MenuBarIcon {
    /// Released: an outlined key with a small sound wave. Latched: the key filled in and sitting
    /// 1pt lower (pressed), the wave cut out of it. Missing permission: an outlined key with "!".
    static func make(latched: Bool, warning: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let y: CGFloat = latched ? 1.5 : 2.5
            let cap = NSBezierPath(roundedRect: NSRect(x: 2, y: y, width: 14, height: 13.5), xRadius: 3.6, yRadius: 3.6)
            NSColor.black.set()
            if latched { cap.fill() } else { cap.lineWidth = 1.5; cap.stroke() }

            if warning && !latched {
                let f = NSFont.systemFont(ofSize: 10, weight: .black)
                let s = NSAttributedString(string: "!", attributes: [.font: f, .foregroundColor: NSColor.black])
                s.draw(at: NSPoint(x: 9 - s.size().width / 2, y: y + 6.75 - s.size().height / 2))
                return true
            }
            // Sound wave: five bars, centred on the key
            let wave = NSBezierPath()
            let cy = y + 6.75
            for (dx, h) in [(-4.0, 1.2), (-2.0, 3.0), (0.0, 4.6), (2.0, 2.4), (4.0, 1.2)] as [(CGFloat, CGFloat)] {
                wave.move(to: NSPoint(x: 9 + dx, y: cy - h / 2))
                wave.line(to: NSPoint(x: 9 + dx, y: cy + h / 2))
            }
            wave.lineWidth = 1.3
            wave.lineCapStyle = .round
            if latched { NSGraphicsContext.current?.compositingOperation = .destinationOut }
            wave.stroke()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            return true
        }
        img.isTemplate = true
        return img
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
