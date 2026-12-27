import ApplicationServices
import Cocoa

/// First-launch window: what SticKey does, why macOS asks for a big permission, and the exact clicks to
/// grant it. Shown on first launch and whenever the permission is missing; turns green on its own once
/// the permission is granted.
final class WelcomeWindow: NSObject, NSWindowDelegate {
    static let shared = WelcomeWindow()
    let sourceURL = URL(string: "https://github.com/stickey-dev/stickey/tree/main/Sources/SticKey")!
    /// Called once when the permission becomes available.
    var onGranted: (() -> Void)?

    private var window: NSWindow?
    private var timer: Timer?
    private let dot = NSView()
    private let status = NSTextField(labelWithString: "")
    private let primary = NSButton(title: "Open System Settings", target: nil, action: nil)
    private var wasTrusted = false

    func show() {
        if window == nil { build() }
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate(); timer = nil
        Settings.shared.welcomed = true
    }

    // MARK: Layout

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 620),
                         styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.delegate = self
        window = w

        // Left column: what SticKey is and what it does with the permission
        let L: CGFloat = 360
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.widthAnchor.constraint(equalToConstant: 64).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 64).isActive = true
        let title = label("Welcome to SticKey", size: 24, weight: .bold, width: L - 80)
        let tagline = label("Tap a key instead of holding it.", size: 14, color: .secondaryLabelColor, width: L - 80)
        let head = NSStackView(views: [icon, stack([title, tagline], spacing: 2)])
        head.alignment = .centerY; head.spacing = 14

        let intro = label("Voice tools like Claude listen while you hold a key. SticKey holds it for you: tap "
                          + "\(Settings.shared.latchKey.tapTitle) once to start talking, and tap it again to stop.",
                          size: 14, width: L)
        let why = section("Why macOS asks for a big permission",
            "To hold a key in every app, SticKey needs macOS's keyboard permission. macOS shows the same strong "
            + "warning for every app that asks, because it can't know what an app will do with it. "
            + "Here is exactly what SticKey does:", width: L)
        let does = stack([
            tick("Watches for a quick tap of the one key you chose.", width: L),
            tick("Presses and releases that key for you. Nothing else.", width: L),
            tick("Never reads, saves or sends what you type.", width: L),
            tick("No internet connection, unless you turn on remote buttons.", width: L),
            tick("Open source: every line is public on GitHub.", width: L),
        ], spacing: 6)
        let filler = NSView()
        filler.setContentHuggingPriority(.init(1), for: .vertical)
        let left = stack([head, intro, why, does, filler], spacing: 16)
        left.setCustomSpacing(22, after: head)
        left.setCustomSpacing(10, after: why)

        // Right column: the animated walkthrough and the exact steps, kept in sync
        let R: CGFloat = 516
        let how = section("How to turn it on", "", width: R)
        let demo = SetupDemoView()
        demo.widthAnchor.constraint(equalToConstant: R).isActive = true
        demo.heightAnchor.constraint(equalToConstant: 232).isActive = true
        let texts = [
            "Click Open System Settings below, or this link. If macOS asks, click Open System Settings there too.",
            "It opens Privacy & Security → System & App Protection Override. On older macOS it's called "
                + "Accessibility: there, just switch SticKey on.",
            "Find SticKey in the list and click it (or its ⓘ button). If it isn't there, click + at the bottom "
                + "and choose SticKey from Applications.",
            "Choose Override System Protections, not Choose Apps. The per-app option can't hold a key for every app.",
            "macOS shows a long warning. Click OK in each section, then Allow, and confirm with your "
                + "password or Touch ID.",
            "Come back here. This window turns green by itself.",
        ]
        var rows = texts.enumerated().map { step($0.offset + 1, $0.element, width: R) }
        let link = NSButton(title: "", target: self, action: #selector(primaryClicked))
        link.isBordered = false
        link.attributedTitle = NSAttributedString(string: "Open System & App Protection Override ↗", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue])
        let linkRow = NSStackView(views: [link]); linkRow.edgeInsets = NSEdgeInsets(top: 0, left: 30, bottom: 2, right: 0)
        rows.insert(linkRow, at: 1)
        let steps = stack(rows, spacing: 7)
        demo.onScene = { [weak self] n in self?.highlight(step: n) }
        let right = stack([how, demo, steps], spacing: 12)

        let columns = NSStackView(views: [left, right])
        columns.alignment = .top; columns.spacing = 40

        dot.wantsLayer = true
        dot.layer?.cornerRadius = 6
        dot.widthAnchor.constraint(equalToConstant: 12).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 12).isActive = true
        status.font = .systemFont(ofSize: 13, weight: .semibold)
        status.lineBreakMode = .byTruncatingTail
        let statusRow = NSStackView(views: [dot, status]); statusRow.spacing = 8

        let code = NSButton(title: "Read the Code", target: self, action: #selector(openCode))
        code.bezelStyle = .rounded
        primary.target = self; primary.action = #selector(primaryClicked)
        primary.bezelStyle = .rounded; primary.keyEquivalent = "\r"
        let spacer = NSView()
        let buttons = NSStackView(views: [statusRow, spacer, code, primary])
        buttons.spacing = 10
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)

        let content = stack([columns, buttons], spacing: 24)
        content.edgeInsets = NSEdgeInsets(top: 40, left: 32, bottom: 24, right: 32)
        content.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView()
        root.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            content.topAnchor.constraint(equalTo: root.topAnchor),
            content.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: columns.widthAnchor),
        ])
        w.contentView = root
    }

    private var stepLabels: [NSTextField] = []
    private func highlight(step n: Int) {
        for (i, l) in stepLabels.enumerated() {
            let on = i + 1 == n
            l.font = .systemFont(ofSize: 13, weight: on ? .semibold : .regular)
            l.textColor = on ? .labelColor : .secondaryLabelColor
        }
    }

    private func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted {
            dot.layer?.backgroundColor = NSColor.systemGreen.cgColor
            status.stringValue = "All set. Try it: tap \(Settings.shared.latchKey.tapTitle)."
            status.textColor = .systemGreen
            primary.title = "Done"
            if !wasTrusted { onGranted?() }
        } else {
            dot.layer?.backgroundColor = NSColor.systemOrange.cgColor
            status.stringValue = "Waiting for permission…"
            status.textColor = .secondaryLabelColor
            primary.title = "Open System Settings"
        }
        wasTrusted = trusted
    }

    @objc private func primaryClicked() {
        if AXIsProcessTrusted() { window?.close(); return }
        // Asking with the prompt adds SticKey to the settings list, so people don't need the + button.
        // They have read the explanation by now, so the system dialog is no surprise.
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func openCode() { NSWorkspace.shared.open(sourceURL) }

    // MARK: Pieces

    private func label(_ s: String, size: CGFloat, weight: NSFont.Weight = .regular,
                       color: NSColor = .labelColor, width: CGFloat = 516) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: s)
        l.font = .systemFont(ofSize: size, weight: weight)
        l.textColor = color
        l.preferredMaxLayoutWidth = width
        l.widthAnchor.constraint(lessThanOrEqualToConstant: width).isActive = true
        return l
    }

    private func stack(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let s = NSStackView(views: views)
        s.orientation = .vertical; s.alignment = .leading; s.spacing = spacing
        return s
    }

    private func section(_ title: String, _ body: String, width: CGFloat) -> NSView {
        let t = label(title, size: 15, weight: .semibold, width: width)
        return body.isEmpty ? t : stack([t, label(body, size: 13, color: .secondaryLabelColor, width: width)], spacing: 4)
    }

    private func tick(_ s: String, width: CGFloat) -> NSView {
        let mark = label("✓", size: 13, weight: .bold, color: .systemGreen)
        let text = label(s, size: 13, width: width - 22)
        let row = NSStackView(views: [mark, text]); row.alignment = .firstBaseline; row.spacing = 8
        return row
    }

    private func step(_ n: Int, _ s: String, width: CGFloat) -> NSView {
        let num = label("\(n)", size: 12, weight: .bold, color: .black)
        num.alignment = .center
        num.wantsLayer = true
        num.drawsBackground = true
        num.backgroundColor = NSColor(srgbRed: 1, green: 0.82, blue: 0.25, alpha: 1)
        num.layer?.cornerRadius = 5
        num.layer?.masksToBounds = true
        num.widthAnchor.constraint(equalToConstant: 20).isActive = true
        let text = label(s, size: 13, color: .secondaryLabelColor, width: width - 30)
        stepLabels.append(text)
        let row = NSStackView(views: [num, text]); row.alignment = .firstBaseline; row.spacing = 10
        return row
    }
}
