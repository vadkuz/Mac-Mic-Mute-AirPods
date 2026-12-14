import Foundation
import OSLog

public enum Diagnostics {
    public static func report(model: AppModel, settings: AppSettings) -> String {
        let permission: String
        switch model.permission {
        case .granted: permission = "granted"
        case .denied: permission = "denied"
        case .unknown: permission = "unknown"
        }

        let apps = model.usingApps.isEmpty
            ? "none"
            : model.usingApps.map { "\($0.name) [\($0.bundleID)]" }.joined(separator: ", ")

        let ignored = settings.ignoredBundleIDs.sorted().joined(separator: ", ")

        return """
        \(AppInfo.name) \(AppInfo.version)
        macOS \(ProcessInfo.processInfo.operatingSystemVersionString)
        Mic state: \(model.statusTitle)
        Device: \(model.deviceName ?? "unknown")
        Mic users: \(apps)
        Ignored: \(ignored.isEmpty ? "none" : ignored)
        Stem gesture SPI: \(model.stemGestureActive ? "active" : "unavailable")
        Microphone permission: \(permission)
        Hotkey: \(settings.hotkeyEnabled ? "\(settings.muteHotkey.displayString) enabled" : "disabled")
        Settings hotkey: \(settings.settingsHotkey.displayString)
        Mute microphone (mouse): \(settings.muteMouseButton >= 1 ? MouseButtonName.name(for: settings.muteMouseButton) : "none")
        Sound feedback: \(settings.soundFeedback ? "on" : "off")
        Mirror Discord mute: \(settings.mirrorDiscordMute ? "on" : "off")
        Discord: \(model.discordTitle)
        Discord mute: \(model.discordMuted.map(String.init) ?? "unknown")
        Discord deaf: \(model.discordDeafened.map(String.init) ?? "unknown")
        Discord in voice: \(model.discordInVoice ? "yes" : "no")
        Last error: \(model.lastError ?? "none")
        """
    }

    /// Export this process's unified-log entries from the last hour.
    public static func exportLog(since seconds: TimeInterval = 3600) throws -> String {
        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let position = store.position(date: Date().addingTimeInterval(-seconds))
        let entries = try store.getEntries(at: position)

        var lines: [String] = []
        let formatter = ISO8601DateFormatter()
        for case let entry as OSLogEntryLog in entries {
            lines.append("\(formatter.string(from: entry.date)) [\(entry.category)] \(entry.composedMessage)")
        }
        return lines.joined(separator: "\n")
    }
}
