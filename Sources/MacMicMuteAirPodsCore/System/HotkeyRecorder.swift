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

/// Human-readable names for mouse buttons (1 = right, 2 = middle,
/// 3+ = side buttons, matching NSEvent.buttonNumber).
public enum MouseButtonName {
    public static func name(for button: Int) -> String {
        switch button {
        case 1: return "Right button"
        case 2: return "Middle button"
        case let n where n >= 3: return "Button \(n + 1)"
        default: return "None"
        }
    }
}

/// Captures the next non-left mouse button press while the user records a
/// mouse-button trigger in Settings. Combines a global monitor (clicks over
/// other apps) with a local one (clicks over our own Settings window, which
/// also works before Accessibility is granted). A left click or Esc cancels.
public final class MouseButtonRecorder {
    public enum Outcome {
        case captured(Int)
        case cancelled
    }

    private var monitors: [Any] = []
    private var onOutcome: ((Outcome) -> Void)?

    public var isRecording: Bool { !monitors.isEmpty }

    public init() {}

    public func start(onOutcome: @escaping (Outcome) -> Void) {
        stop()
        self.onOutcome = onOutcome
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.handle(event)
        }) {
            monitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown], handler: { [weak self] event in
            self?.handle(event)
            return nil
        }) {
            monitors.append(monitor)
        }
    }

    public func cancel() {
        let outcome = onOutcome
        stop()
        outcome?(.cancelled)
    }

    public func stop() {
        for monitor in monitors {
            NSEvent.removeMonitor(monitor)
        }
        monitors.removeAll()
        onOutcome = nil
    }

    private func handle(_ event: NSEvent) {
        if event.type == .keyDown {
            if event.keyCode == 53 { // Escape
                finish(.cancelled)
            }
            return
        }
        let button = event.type == .rightMouseDown ? 1 : Int(event.buttonNumber)
        finish(button == 0 ? .cancelled : .captured(button))
    }

    private func finish(_ outcome: Outcome) {
        let callback = onOutcome
        stop()
        callback?(outcome)
    }
}
