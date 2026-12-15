import AppKit
import Carbon.HIToolbox

/// Global hotkey (⌥⌘M) backed by Carbon, so it needs no Accessibility grant.
public final class HotKey {
    public var onPress: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var registered = false

    public var isRegistered: Bool { registered }

    private let signature: OSType = 0x4D43504C // 'MCPL'
    private let identifier: UInt32
    private let keyCode: UInt32
    private let modifiers: UInt32
    private let displayName: String

    public init(
        keyCode: UInt32 = UInt32(kVK_ANSI_M),
        modifiers: UInt32 = UInt32(cmdKey | optionKey),
        identifier: UInt32 = 1,
        displayName: String = "⌥⌘M"
    ) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.identifier = identifier
        self.displayName = displayName
    }

    @discardableResult
    public func register() -> Bool {
        guard !registered else { return true }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed))

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let userData, let event else { return noErr }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            // Several HotKey instances share one event target; only the
            // instance whose ID matches handles the event, others pass it
            // down the chain so the right handler eventually fires.
            var id = EventHotKeyID()
            let err = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), OSType(0x686B6964) /* 'hkid' */,
                nil, Int(MemoryLayout<EventHotKeyID>.size), nil, &id)
            guard err == noErr, id.signature == hotKey.signature, id.id == hotKey.identifier else {
                return OSStatus(eventNotHandledErr)
            }
            hotKey.onPress?()
            return noErr
        }

        guard InstallEventHandler(
            GetApplicationEventTarget(), callback, 1, &eventType, userData, &handlerRef) == noErr
        else {
            Log.app.error("Hotkey: InstallEventHandler failed")
            return false
        }

        let hotKeyID = EventHotKeyID(signature: signature, id: identifier)
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef)

        guard status == noErr, hotKeyRef != nil else {
            Log.app.error("Hotkey: RegisterEventHotKey failed (\(status))")
            if let handlerRef {
                RemoveEventHandler(handlerRef)
                self.handlerRef = nil
            }
            return false
        }

        registered = true
        Log.app.info("Registered global hotkey \(self.displayName)")
        return true
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        registered = false
    }

    deinit {
        unregister()
    }
}

public struct HotkeyCaptureError: Error {
    public let message: String
    public init(message: String) { self.message = message }
}

/// A user-assignable global hotkey: one main key plus Carbon modifiers
/// (cmd/option/control/shift). Stored in UserDefaults as two integers.
public struct HotkeyCombination: Equatable {
    public let keyCode: UInt32
    public let carbonModifiers: UInt32

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    public static let defaultMute = HotkeyCombination(
        keyCode: UInt32(kVK_ANSI_M),
        carbonModifiers: UInt32(cmdKey | optionKey))
    public static let defaultSettings = HotkeyCombination(
        keyCode: UInt32(kVK_ANSI_S),
        carbonModifiers: UInt32(cmdKey | optionKey))

    /// Pre-1.1.1 default for Settings (⌥⌘,). The comma reads as an empty
    /// combination, so installs still on the old default are migrated to
    /// ⌥⌘S on launch; anyone who recorded their own keeps it.
    public static let legacyDefaultSettings = HotkeyCombination(
        keyCode: UInt32(kVK_ANSI_Comma),
        carbonModifiers: UInt32(cmdKey | optionKey))

    private var hasCommand: Bool { carbonModifiers & UInt32(cmdKey) != 0 }
    private var hasOption: Bool { carbonModifiers & UInt32(optionKey) != 0 }
    private var hasControl: Bool { carbonModifiers & UInt32(controlKey) != 0 }
    private var hasShift: Bool { carbonModifiers & UInt32(shiftKey) != 0 }

    /// e.g. "⌥⌘M"
    public var displayString: String {
        var prefix = ""
        if hasControl { prefix += "⌃" }
        if hasOption { prefix += "⌥" }
        if hasShift { prefix += "⇧" }
        if hasCommand { prefix += "⌘" }
        return prefix + Self.keyNames[keyCode, default: "Key \(keyCode)"]
    }

    /// e.g. "Option-Command-M" (VoiceOver-friendly)
    public var spokenDescription: String {
        var parts: [String] = []
        if hasControl { parts.append("Control") }
        if hasOption { parts.append("Option") }
        if hasShift { parts.append("Shift") }
        if hasCommand { parts.append("Command") }
        parts.append(Self.spokenKeyNames[keyCode] ?? Self.keyNames[keyCode] ?? "Key \(keyCode)")
        return parts.joined(separator: "-")
    }

    /// Validates a freshly pressed combination and converts it to Carbon
    /// modifiers. A combination needs ⌘, ⌥ or ⌃: a bare key (or ⇧ alone)
    /// would swallow normal typing system-wide.
    public static func capture(
        keyCode: UInt16,
        modifierFlags: NSEvent.ModifierFlags
    ) -> Result<HotkeyCombination, HotkeyCaptureError> {
        // Modifier keys themselves (⌘⇧⌥⌃⌅fn) cannot be the main key.
        let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        guard !modifierKeyCodes.contains(keyCode) else {
            return .failure(HotkeyCaptureError(message: "That is a modifier key itself — press a regular key with it."))
        }

        let hasCommand = modifierFlags.contains(.command)
        let hasOption = modifierFlags.contains(.option)
        let hasControl = modifierFlags.contains(.control)
        guard hasCommand || hasOption || hasControl else {
            return .failure(HotkeyCaptureError(message: "Hold ⌘, ⌥ or ⌃ with the key — otherwise it would block typing everywhere."))
        }

        // Plain ⌘Q/H/W and app-switcher/Spotlight combos belong to macOS.
        let reservedWithCommandOnly: Set<UInt16> = [
            UInt16(kVK_ANSI_Q), UInt16(kVK_ANSI_H), UInt16(kVK_ANSI_W),
            UInt16(kVK_Tab), UInt16(kVK_Space),
        ]
        if hasCommand, !hasOption, !hasControl, reservedWithCommandOnly.contains(keyCode) {
            return .failure(HotkeyCaptureError(message: "macOS reserves that combination — pick another one."))
        }

        return .success(HotkeyCombination(
            keyCode: UInt32(keyCode),
            carbonModifiers: carbonModifiers(from: modifierFlags)))
    }

    public static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        return modifiers
    }

    /// ANSI-position key names, so an unassigned combination always displays
    /// something stable regardless of the active keyboard layout.
    static let keyNames: [UInt32: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H",
        34: "I", 38: "J", 40: "K", 37: "L", 46: "M", 45: "N", 31: "O",
        35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V",
        13: "W", 7: "X", 16: "Y", 6: "Z",
        29: "0", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6",
        26: "7", 28: "8", 25: "9",
        43: ",", 41: ";", 47: ".", 44: "/", 33: "[", 30: "]", 39: "'",
        42: "\\", 24: "=", 27: "-", 50: "`",
        49: "Space", 48: "⇥", 36: "↩", 76: "⌤", 53: "⎋", 51: "⌫",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "Home", 119: "End", 116: "PgUp", 121: "PgDn",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
        65: ".", 67: "*", 69: "+", 71: "Clear", 75: "/", 78: "-", 81: "=",
        82: "0", 83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6",
        89: "7", 91: "8", 92: "9",
    ]

    static let spokenKeyNames: [UInt32: String] = [
        43: "Comma", 41: "Semicolon", 47: "Period", 44: "Slash",
        33: "Left Bracket", 30: "Right Bracket", 39: "Quote",
        42: "Backslash", 24: "Equals", 27: "Minus", 50: "Backtick",
        49: "Space", 48: "Tab", 36: "Return", 76: "Keypad Enter",
        53: "Escape", 51: "Delete",
        123: "Left Arrow", 124: "Right Arrow", 125: "Down Arrow", 126: "Up Arrow",
        116: "Page Up", 121: "Page Down",
    ]
}
