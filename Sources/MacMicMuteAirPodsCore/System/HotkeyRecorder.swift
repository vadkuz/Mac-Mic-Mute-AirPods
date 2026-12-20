import AppKit
import Foundation

/// Captures the next key combination while the user records a hotkey in
/// Settings. A local event monitor is enough: recording only happens while
/// the Settings window is frontmost, and the captured keystroke is consumed
/// so it does not also trigger the app's own shortcuts.
public final class HotkeyRecorder {
    public enum Outcome {
        case captured(HotkeyCombination)
        case invalid(String)
        case cancelled
    }

    private var monitor: Any?
    private var onOutcome: ((Outcome) -> Void)?

    public var isRecording: Bool { monitor != nil }

    public init() {}

    public func start(onOutcome: @escaping (Outcome) -> Void) {
        stop()
        self.onOutcome = onOutcome
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Escape cancels recording
                finish(.cancelled)
                return nil
            }
            // VoiceOver commands are Ctrl+Option+key: never capture or
            // consume them, or VoiceOver users cannot navigate out of
            // recording mode.
            let flags = event.modifierFlags
            if flags.contains(.control), flags.contains(.option), !flags.contains(.command) {
                return event
            }
            switch HotkeyCombination.capture(keyCode: event.keyCode, modifierFlags: event.modifierFlags) {
            case .success(let combination):
                finish(.captured(combination))
            case .failure(let error):
                finish(.invalid(error.message))
            }
            return nil
        }
    }

    /// Ends recording and reports `.cancelled` to the caller, if any.
    public func cancel() {
        let outcome = onOutcome
        stop()
        outcome?(.cancelled)
    }

    /// Ends recording silently (window closed, new recording started).
    public func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        onOutcome = nil
    }

    private func finish(_ outcome: Outcome) {
        let callback = onOutcome
        stop()
        callback?(outcome)
    }
}

