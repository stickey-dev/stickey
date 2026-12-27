import CoreGraphics

/// A modifier key (or key combination) SticKey can hold down for you.
enum LatchKey: String, CaseIterable {
    case rightCommand, rightOption, rightControl, rightShift, fn
    /// Holds right ⌘ and right ⌥ together; tapping right ⌘ latches it.
    case commandOption

    /// The keys SticKey holds, pressed in this order and released in reverse.
    var parts: [LatchKey] {
        self == .commandOption ? [.rightCommand, .rightOption] : [self]
    }

    /// The key you tap to latch and release.
    var trigger: LatchKey { self == .commandOption ? .rightCommand : self }

    /// Name of the key you tap, for "tap … to latch".
    var tapTitle: String { trigger.shortTitle }

    var title: String {
        switch self {
        case .rightCommand: return "Right ⌘ Command"
        case .rightOption: return "Right ⌥ Option"
        case .rightControl: return "Right ⌃ Control"
        case .rightShift: return "Right ⇧ Shift"
        case .fn: return "fn / 🌐 Globe"
        case .commandOption: return "Right ⌘ + ⌥ together (tap Right ⌘)"
        }
    }

    var shortTitle: String {
        switch self {
        case .rightCommand: return "Right ⌘"
        case .rightOption: return "Right ⌥"
        case .rightControl: return "Right ⌃"
        case .rightShift: return "Right ⇧"
        case .fn: return "fn"
        case .commandOption: return "Right ⌘ + ⌥"
        }
    }

    var keyCode: CGKeyCode {
        switch self {
        case .commandOption: return trigger.keyCode
        case .rightCommand: return 54
        case .rightOption: return 61
        case .rightControl: return 62
        case .rightShift: return 60
        case .fn: return 63
        }
    }

    /// Device-independent modifier flag (kCGEventFlagMask…).
    var flagMask: UInt64 {
        switch self {
        case .commandOption: return trigger.flagMask
        case .rightCommand: return 0x100000
        case .rightOption: return 0x80000
        case .rightControl: return 0x40000
        case .rightShift: return 0x20000
        case .fn: return 0x800000
        }
    }

    /// Device-dependent bit that says *which* side was pressed (NX_DEVICER…KEYMASK).
    var deviceMask: UInt64 {
        switch self {
        case .commandOption: return trigger.deviceMask
        case .rightCommand: return 0x10
        case .rightOption: return 0x40
        case .rightControl: return 0x2000
        case .rightShift: return 0x04
        case .fn: return 0
        }
    }

    /// Whether this key is down according to an event's flags.
    func isDown(in flags: UInt64) -> Bool {
        deviceMask != 0 ? flags & deviceMask != 0 : flags & flagMask != 0
    }
}
