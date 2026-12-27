import ApplicationServices
import Cocoa
import ServiceManagement

let websiteURL = URL(string: "https://stickey.dev")!
let buttonsGuideURL = URL(string: "https://stickey.dev/buttons")!

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var permissionTimer: Timer?
    private let latch = KeyLatch.shared
    private let settings = Settings.shared

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        latch.onChange = { [weak self] in
            self?.updateIcon()
            ListeningBadge.shared.update(held: KeyLatch.shared.held)
        }
        updateIcon()

        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))

        if settings.remoteEnabled { RemoteServer.shared.start() }
        startKeyboardTapWhenPermitted()
    }

    func applicationWillTerminate(_ note: Notification) {
        if latch.held { latch.release(reason: "quit") }
    }

    /// Start the keyboard tap now if permitted; otherwise explain the permission in the welcome window
    /// (never the bare system prompt first) and keep checking until it's granted.
    private func startKeyboardTapWhenPermitted() {
        let welcome = WelcomeWindow.shared
        welcome.onGranted = { [weak self] in
            if self?.latch.keyboardTapRunning == false { _ = self?.latch.startKeyboardTap() }
            self?.updateIcon()
        }
        if AXIsProcessTrusted(), latch.startKeyboardTap() {
            if !settings.welcomed { welcome.show() }
            return
        }
        welcome.show()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            if AXIsProcessTrusted(), self?.latch.startKeyboardTap() == true {
                t.invalidate()
                self?.updateIcon()
            }
        }
    }

    // MARK: URL scheme  stickey://toggle | latch | release

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: s) else { return }
        switch (url.host ?? url.path).lowercased() {
        case "toggle": latch.toggle(reason: "url")
        case "latch", "down": latch.latch(reason: "url")
        case "release", "up": latch.release(reason: "url")
        default: break
        }
    }

    // MARK: Menu bar icon

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        button.image = MenuBarIcon.make(latched: latch.held, warning: !latch.keyboardTapRunning)
        button.toolTip = latch.held
            ? "SticKey: \(settings.latchKey.shortTitle) latched"
            : "SticKey: tap \(settings.latchKey.tapTitle) to latch"
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let key = settings.latchKey

        menu.addItem(disabled(latch.held ? "● \(key.shortTitle) is latched" : "\(key.shortTitle) is not latched"))
        menu.addItem(item(latch.held ? "Release" : "Latch Now", #selector(toggleLatch), key: "l"))
        menu.addItem(.separator())

        menu.addItem(item("Tap \(key.tapTitle) to Latch", #selector(toggleTapToLatch), on: settings.tapToLatch))

        let keyMenu = NSMenu()
        for k in LatchKey.allCases {
            let i = item(k.title, #selector(chooseKey(_:)), on: k == key)
            i.representedObject = k.rawValue
            keyMenu.addItem(i)
        }
        menu.addItem(submenu("Key", keyMenu))

        let autoMenu = NSMenu()
        for (title, secs) in [("30 seconds", 30), ("1 minute", 60), ("2 minutes", 120), ("5 minutes", 300), ("10 minutes", 600), ("Never", 0)] {
            let i = item(title, #selector(chooseAutoRelease(_:)), on: settings.autoReleaseSeconds == secs)
            i.tag = secs
            autoMenu.addItem(i)
        }
        menu.addItem(submenu("Auto-Release After", autoMenu))

        let silenceMenu = NSMenu()
        for (title, secs) in [("Off", 0), ("2 seconds", 2), ("3 seconds", 3), ("5 seconds", 5), ("10 seconds", 10)] {
            let i = item(title, #selector(chooseSilence(_:)), on: settings.silenceSeconds == secs)
            i.tag = secs
            silenceMenu.addItem(i)
        }
        if settings.silenceSeconds > 0 && SilenceWatcher.permission != .authorized {
            silenceMenu.addItem(.separator())
            silenceMenu.addItem(item("⚠︎ Allow Microphone…", #selector(openMicSettings)))
        }
        silenceMenu.addItem(.separator())
        silenceMenu.addItem(disabled("Watches only the sound level. Nothing is recorded."))
        menu.addItem(submenu("Release After Silence", silenceMenu))
        menu.addItem(item("Typing or Clicking Releases (Enter Sends)", #selector(toggleReleaseOnInput),
                          on: settings.releaseOnInput))
        let sendMenu = NSMenu()
        for (title, ms) in [("0.5 seconds", 500), ("1 second", 1000), ("1.5 seconds", 1500), ("2 seconds", 2000), ("3 seconds", 3000)] {
            let i = item(title, #selector(chooseSendDelay(_:)), on: settings.sendDelayMs == ms)
            i.tag = ms
            sendMenu.addItem(i)
        }
        sendMenu.addItem(.separator())
        sendMenu.addItem(disabled("If Enter sends before your words appear, pick longer."))
        let sendItem = submenu("Enter Sends After", sendMenu)
        sendItem.isHidden = !settings.releaseOnInput
        menu.addItem(sendItem)
        menu.addItem(item("Show Listening Badge", #selector(toggleBadge), on: settings.showBadge))
        menu.addItem(.separator())

        let remote = NSMenu()
        remote.addItem(item("Enable Remote Control", #selector(toggleRemote), on: settings.remoteEnabled))
        if settings.remoteEnabled {
            if let err = RemoteServer.shared.lastError {
                remote.addItem(disabled("⚠︎ \(err)"))
            } else {
                remote.addItem(disabled("Listening on \(RemoteServer.localIPAddress() ?? "this Mac"):\(settings.remotePort)"))
            }
        }
        remote.addItem(.separator())
        remote.addItem(item("Copy curl Command", #selector(copyCurl)))
        remote.addItem(item("Copy Home Assistant Config", #selector(copyHomeAssistant)))
        remote.addItem(item("Copy Token", #selector(copyToken)))
        remote.addItem(item("Reset Token…", #selector(resetToken)))
        remote.addItem(.separator())
        remote.addItem(item("Button Setup Guide…", #selector(openButtonsGuide)))
        menu.addItem(submenu("Remote Buttons", remote))
        menu.addItem(.separator())

        if latch.keyboardTapRunning {
            menu.addItem(disabled("✓ Keyboard permission granted"))
        } else {
            menu.addItem(item("⚠︎ Grant Keyboard Permission…", #selector(openPermissions)))
        }
        menu.addItem(item("Launch at Login", #selector(toggleLoginItem), on: SMAppService.mainApp.status == .enabled))
        menu.addItem(.separator())
        menu.addItem(item("Welcome & Setup…", #selector(openWelcome)))
        menu.addItem(item("About SticKey", #selector(openWebsite)))
        menu.addItem(item("Quit SticKey", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "", on: Bool? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        if let on = on { i.state = on ? .on : .off }
        return i
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.isEnabled = false
        return i
    }

    private func submenu(_ title: String, _ sub: NSMenu) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        i.submenu = sub
        return i
    }

    // MARK: Actions

    @objc private func toggleLatch() { latch.toggle(reason: "menu") }

    @objc private func toggleTapToLatch() { settings.tapToLatch.toggle() }

    @objc private func toggleReleaseOnInput() { settings.releaseOnInput.toggle() }

    @objc private func chooseSendDelay(_ sender: NSMenuItem) { settings.sendDelayMs = sender.tag }

    @objc private func toggleBadge() {
        settings.showBadge.toggle()
        ListeningBadge.shared.update(held: latch.held)
    }

    @objc private func chooseKey(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let k = LatchKey(rawValue: raw) else { return }
        if latch.held { latch.release(reason: "key changed") }
        settings.latchKey = k
        updateIcon()
    }

    @objc private func chooseAutoRelease(_ sender: NSMenuItem) { settings.autoReleaseSeconds = sender.tag }

    @objc private func chooseSilence(_ sender: NSMenuItem) {
        settings.silenceSeconds = sender.tag
        guard sender.tag > 0 else { return }
        switch SilenceWatcher.permission {
        case .notDetermined: SilenceWatcher.requestPermission { _ in }
        case .denied, .restricted: openMicSettings()
        default: break
        }
    }

    @objc private func openMicSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
    }

    @objc private func toggleRemote() {
        settings.remoteEnabled.toggle()
        settings.remoteEnabled ? RemoteServer.shared.start() : RemoteServer.shared.stop()
    }

    private var remoteURL: String {
        "http://\(RemoteServer.localIPAddress() ?? "YOUR-MAC-IP"):\(settings.remotePort)"
    }

    @objc private func copyCurl() {
        copy("curl -X POST -H 'X-Token: \(settings.token)' \(remoteURL)/toggle")
    }

    @objc private func copyHomeAssistant() {
        copy("""
        # configuration.yaml — then call  rest_command.stickey_toggle  from an automation
        rest_command:
          stickey_toggle:
            url: "\(remoteURL)/toggle"
            method: post
            headers:
              X-Token: "\(settings.token)"
            timeout: 3
        """)
    }

    @objc private func copyToken() { copy(settings.token) }

    @objc private func resetToken() {
        let a = NSAlert()
        a.messageText = "Reset the remote token?"
        a.informativeText = "Buttons and automations using the current token will stop working until you update them."
        a.addButton(withTitle: "Reset")
        a.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { settings.token = Settings.newToken() }
    }

    private func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    @objc private func openPermissions() { WelcomeWindow.shared.show() }
    @objc private func openWelcome() { WelcomeWindow.shared.show() }

    @objc private func toggleLoginItem() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            Log.info("launch at login: \(error)")
        }
    }

    @objc private func openButtonsGuide() { NSWorkspace.shared.open(buttonsGuideURL) }
    @objc private func openWebsite() { NSWorkspace.shared.open(websiteURL) }
    @objc private func quit() { NSApp.terminate(nil) }
}
