import Carbon
import CoreGraphics
import Foundation

/// Holds and releases the chosen key system-wide, and turns a quick tap of the
/// physical key into "hold until the next tap".
///
/// Everything here runs on the main thread.
final class KeyLatch {
    static let shared = KeyLatch()

    /// Marks events SticKey posts itself, so the keyboard tap ignores them.
    static let marker: Int64 = 0x5354_4B59  // "STKY"

    private(set) var held = false
    private var heldKey: LatchKey?
    private var releaseWork: DispatchWorkItem?
    private let source = CGEventSource(stateID: .hidSystemState)

    /// Called after every latch / release.
    var onChange: (() -> Void)?

    // MARK: Posting the key

    /// Presses (or releases) every key of `key`, one flagsChanged event each,
    /// with the flags building up (or down) like real fingers would.
    private func post(_ key: LatchKey, down: Bool) {
        let parts = key.parts
        var flags: UInt64 = down ? 0 : parts.reduce(0) { $0 | $1.flagMask | $1.deviceMask }
        for p in (down ? parts : parts.reversed()) {
            if down { flags |= p.flagMask | p.deviceMask } else { flags &= ~(p.flagMask | p.deviceMask) }
            postOne(p, flags: flags, down: down)
        }
    }

    private func postOne(_ key: LatchKey, flags: UInt64, down: Bool) {
        guard let e = CGEvent(keyboardEventSource: source, virtualKey: key.keyCode, keyDown: down) else { return }
        e.type = .flagsChanged
        let nonCoalesced: UInt64 = 0x100  // present on real hardware events
        e.flags = CGEventFlags(rawValue: flags | nonCoalesced)
        e.setIntegerValueField(.keyboardEventKeyboardType, value: Int64(LMGetKbdType()))
        e.setIntegerValueField(.eventSourceUserData, value: KeyLatch.marker)
        // System-wide, so apps that listen globally (e.g. Claude's voice mode) see it.
        e.post(tap: .cghidEventTap)
    }

    // MARK: Latch state

    @discardableResult
    func latch(reason: String) -> String {
        if held { return "already latched" }
        let key = Settings.shared.latchKey
        post(key, down: true)
        held = true
        heldKey = key
        startGuardTap()
        SilenceWatcher.shared.onSilence = { [weak self] in self?.release(reason: "silence") }
        SilenceWatcher.shared.start(after: Settings.shared.silenceSeconds)
        let secs = Settings.shared.autoReleaseSeconds
        if secs > 0 {
            let w = DispatchWorkItem { [weak self] in self?.release(reason: "auto-release after \(secs)s") }
            releaseWork = w
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(secs), execute: w)
        }
        Log.info("latched \(key.shortTitle) (\(reason))")
        onChange?()
        return "latched"
    }

    @discardableResult
    func release(reason: String) -> String {
        releaseWork?.cancel()
        releaseWork = nil
        // Always send key-up: harmless if not held, and it unsticks any drift.
        post(heldKey ?? Settings.shared.latchKey, down: false)
        let was = held
        held = false
        heldKey = nil
        DispatchQueue.main.async { self.stopGuardTap() }
        SilenceWatcher.shared.stop()
        if was { Log.info("released (\(reason))") }
        onChange?()
        return was ? "released" : "released (was not latched)"
    }

    @discardableResult
    func toggle(reason: String) -> String {
        held ? release(reason: reason) : latch(reason: reason)
    }

    // MARK: While latched: typing or clicking releases first

    private var guardTap: CFMachPort?
    private var guardSource: CFRunLoopSource?
    private var pendingSend = false

    /// An active tap on key presses and clicks that exists only while the key is latched,
    /// so normal typing never passes through SticKey.
    private func startGuardTap() {
        guard Settings.shared.releaseOnInput, guardTap == nil else { return }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.rightMouseDown.rawValue) | (1 << CGEventType.otherMouseDown.rawValue)
        guard let t = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: CGEventMask(mask), callback: guardCallback,
                                        userInfo: nil) else { Log.info("guard tap failed"); return }
        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        guardTap = t
        guardSource = src
        Log.info("guard tap on")
    }

    private func stopGuardTap() {
        guard !held, !pendingSend, let t = guardTap else { return }
        CGEvent.tapEnable(tap: t, enable: false)
        if let src = guardSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes) }
        CFMachPortInvalidate(t)
        guardTap = nil
        guardSource = nil
    }

    fileprivate func reenableGuard() { if let t = guardTap { CGEvent.tapEnable(tap: t, enable: true) } }

    /// A key or click arrived while latched: release, then send it on without the held keys.
    /// Returns false to swallow the original.
    fileprivate func handleWhileLatched(type: CGEventType, event: CGEvent) -> Bool {
        let isReturn = type == .keyDown && [36, 76].contains(event.getIntegerValueField(.keyboardEventKeycode))
        // While an Enter is waiting to be sent, swallow extra Enters (a held key repeats),
        // so nothing goes out before the dictated text has landed.
        if !held { return !(isReturn && pendingSend) }
        let key = heldKey ?? Settings.shared.latchKey
        if isReturn {
            pendingSend = true
            release(reason: "Enter pressed")
            let code = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
            DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.sendDelay) { [weak self] in
                guard let self = self else { return }
                // Fresh events (not a copy of the old one), so apps see a normal, current Return.
                for down in [true, false] {
                    guard let e = CGEvent(keyboardEventSource: self.source, virtualKey: code, keyDown: down) else { continue }
                    e.flags = CGEventFlags(rawValue: 0x100)
                    e.setIntegerValueField(.keyboardEventKeyboardType, value: Int64(LMGetKbdType()))
                    e.setIntegerValueField(.eventSourceUserData, value: KeyLatch.marker)
                    e.post(tap: .cghidEventTap)
                }
                Log.info("sent Enter")
                self.pendingSend = false
                self.stopGuardTap()
            }
            return false
        }
        release(reason: type == .keyDown ? "typing" : "click")
        guard let copy = event.copy() else { return true }
        let heldBits = key.parts.reduce(UInt64(0)) { $0 | $1.flagMask | $1.deviceMask }
        copy.flags = CGEventFlags(rawValue: event.flags.rawValue & ~heldBits)
        copy.setIntegerValueField(.eventSourceUserData, value: KeyLatch.marker)
        copy.post(tap: .cghidEventTap)
        return false
    }

    // MARK: Keyboard: tap to latch, tap again to release

    private var flagsTap: CFMachPort?
    private var keysTap: CFMachPort?
    fileprivate var realDownAt: Date?
    fileprivate var otherKeyDuringPress = false

    var keyboardTapRunning: Bool { flagsTap != nil }

    /// Needs the Accessibility / input-control permission; returns false without it.
    @discardableResult
    func startKeyboardTap() -> Bool {
        if flagsTap != nil { return true }
        // Modifier changes go through an *active* tap (so real taps can be
        // swallowed while latched). Ordinary keystrokes are only *observed*,
        // so typing never waits on SticKey.
        guard let f = makeTap(1 << CGEventType.flagsChanged.rawValue, .defaultTap),
              let k = makeTap(1 << CGEventType.keyDown.rawValue, .listenOnly) else {
            return false
        }
        flagsTap = f
        keysTap = k
        Log.info("keyboard tap on")
        return true
    }

    private func makeTap(_ mask: Int, _ options: CGEventTapOptions) -> CFMachPort? {
        guard let t = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
                                        options: options, eventsOfInterest: CGEventMask(mask),
                                        callback: keyboardCallback, userInfo: nil) else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0), .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return t
    }

    fileprivate func reenableTaps() {
        if let t = flagsTap { CGEvent.tapEnable(tap: t, enable: true) }
        if let t = keysTap { CGEvent.tapEnable(tap: t, enable: true) }
    }

    /// Returns false to swallow the event.
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .keyDown {
            if realDownAt != nil { otherKeyDuringPress = true }
            return true
        }
        guard type == .flagsChanged else { return true }
        let key = (held ? (heldKey ?? Settings.shared.latchKey) : Settings.shared.latchKey).trigger
        guard event.getIntegerValueField(.keyboardEventKeycode) == Int64(key.keyCode) else {
            // Another modifier changed during the press: not a clean tap.
            if realDownAt != nil { otherKeyDuringPress = true }
            return true
        }
        guard Settings.shared.tapToLatch || held else { return true }

        let down = key.isDown(in: event.flags.rawValue)
        if down {
            realDownAt = Date()
            otherKeyDuringPress = false
            // While latched, swallow the real key so it can't disturb the held state.
            return !held
        }
        let wasTap = realDownAt.map { Date().timeIntervalSince($0) < Settings.shared.tapMaxSeconds } ?? false
        let clean = wasTap && !otherKeyDuringPress
        realDownAt = nil
        if held {
            if clean { DispatchQueue.main.async { self.release(reason: "keyboard tap") } }
            return false
        }
        if clean && Settings.shared.tapToLatch {
            // Let the real key-up land first, then hold the key for the user.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.latch(reason: "keyboard tap") }
        }
        return true
    }
}

private let keyboardCallback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        KeyLatch.shared.reenableTaps()
        return Unmanaged.passUnretained(event)
    }
    if event.getIntegerValueField(.eventSourceUserData) == KeyLatch.marker {
        return Unmanaged.passUnretained(event)  // our own synthetic events
    }
    return KeyLatch.shared.handle(type: type, event: event) ? Unmanaged.passUnretained(event) : nil
}

private let guardCallback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        KeyLatch.shared.reenableGuard()
        return Unmanaged.passUnretained(event)
    }
    if event.getIntegerValueField(.eventSourceUserData) == KeyLatch.marker {
        return Unmanaged.passUnretained(event)
    }
    return KeyLatch.shared.handleWhileLatched(type: type, event: event) ? Unmanaged.passUnretained(event) : nil
}
