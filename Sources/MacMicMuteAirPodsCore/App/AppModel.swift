import Foundation
import Combine

public enum MicState: Equatable {
    case on
    case muted
}

public enum PermissionStatus: Equatable {
    case unknown
    case granted
    case denied
}

public enum DiscordState: Equatable {
    case disabled
    case notConfigured
    case discordNotRunning
    case discordNotInstalled
    case connecting
    case authorizing
    case connected(user: String)
    case error(String)

    public var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }
}

public final class AppModel: ObservableObject {
    @Published public var micState: MicState = .on
    @Published public var usingApps: [MicUser] = []
    @Published public var deviceName: String?
    @Published public var stemGestureActive = false
    @Published public var permission: PermissionStatus = .unknown
    @Published public var discordState: DiscordState = .disabled
    @Published public var discordMuted: Bool?
    @Published public var discordDeafened: Bool?
    @Published public var discordInVoice = false
    @Published public var lastError: String?

    public let settings: AppSettings

    public init(settings: AppSettings) {
        self.settings = settings
    }

    public var isMuted: Bool { micState == .muted }

    public var statusTitle: String {
        isMuted ? "Microphone muted" : "Microphone on"
    }

    /// Who currently captures the mic. Shown separately from the on/off state.
    public var usageTitle: String? {
        usingApps.isEmpty ? nil : "Mic in use by: " + usingApps.map(\.name).joined(separator: ", ")
    }

    public var discordTitle: String {
        switch discordState {
        case .disabled: return "Discord: disabled"
        case .notConfigured: return "Discord: setup needed"
        case .discordNotRunning: return "Discord: not running"
        case .discordNotInstalled: return "Discord: not installed"
        case .connecting: return "Discord: connecting…"
        case .authorizing: return "Discord: waiting for authorization…"
        case .connected(let user): return "Discord: connected as \(user)"
        case .error(let message): return "Discord: \(message)"
        }
    }
}
