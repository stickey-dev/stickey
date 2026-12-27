import Foundation
import Security

/// User preferences, stored in UserDefaults.
final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    private init() {
        d.register(defaults: [
            "latchKey": LatchKey.rightCommand.rawValue,
            "tapToLatch": true,
            "tapMaxMs": 300,
            "autoReleaseSeconds": 120,
            "remoteEnabled": false,
            "remotePort": 8765,
            "releaseOnInput": true,
            "showBadge": true,
            "silenceSeconds": 0,
            "sendDelayMs": 1000,
        ])
        if token.isEmpty { token = Settings.newToken() }
    }

    var latchKey: LatchKey {
        get { LatchKey(rawValue: d.string(forKey: "latchKey") ?? "") ?? .rightCommand }
        set { d.set(newValue.rawValue, forKey: "latchKey") }
    }
    /// A quick tap of the key latches it; the next tap releases.
    /// The welcome window was seen and closed at least once.
    var welcomed: Bool {
        get { d.bool(forKey: "welcomed") }
        set { d.set(newValue, forKey: "welcomed") }
    }

    var tapToLatch: Bool {
        get { d.bool(forKey: "tapToLatch") }
        set { d.set(newValue, forKey: "tapToLatch") }
    }
    /// Presses shorter than this count as a tap.
    var tapMaxSeconds: Double { Double(d.integer(forKey: "tapMaxMs")) / 1000 }
    /// Release a latched key automatically after this long (0 = never).
    var autoReleaseSeconds: Int {
        get { d.integer(forKey: "autoReleaseSeconds") }
        set { d.set(newValue, forKey: "autoReleaseSeconds") }
    }
    /// While latched, typing or clicking releases the key first, then goes through
    /// (so Enter sends your message, and a click lands as a normal click).
    var releaseOnInput: Bool {
        get { d.bool(forKey: "releaseOnInput") }
        set { d.set(newValue, forKey: "releaseOnInput") }
    }
    /// Release after this many seconds of silence while latched (0 = off). Needs the microphone.
    var silenceSeconds: Int {
        get { d.integer(forKey: "silenceSeconds") }
        set { d.set(newValue, forKey: "silenceSeconds") }
    }
    /// After Enter releases the key, wait this long before pressing Return,
    /// so the voice app has time to put the words in.
    var sendDelay: TimeInterval { Double(d.integer(forKey: "sendDelayMs")) / 1000 }
    var sendDelayMs: Int {
        get { d.integer(forKey: "sendDelayMs") }
        set { d.set(newValue, forKey: "sendDelayMs") }
    }
    /// A small "listening" badge on screen while latched.
    var showBadge: Bool {
        get { d.bool(forKey: "showBadge") }
        set { d.set(newValue, forKey: "showBadge") }
    }
    /// HTTP remote control for buttons, Home Assistant, Stream Deck…
    var remoteEnabled: Bool {
        get { d.bool(forKey: "remoteEnabled") }
        set { d.set(newValue, forKey: "remoteEnabled") }
    }
    var remotePort: UInt16 {
        get { UInt16(clamping: d.integer(forKey: "remotePort")) }
        set { d.set(Int(newValue), forKey: "remotePort") }
    }
    /// Shared secret every remote request must send as `X-Token`.
    var token: String {
        get { d.string(forKey: "token") ?? "" }
        set { d.set(newValue, forKey: "token") }
    }

    static func newToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
