import Foundation
import Combine
import ServiceManagement

/// User-facing preferences. Stored in UserDefaults except secrets, which go to
/// a private 0600 file (see FileSecretStore).
public final class AppSettings: ObservableObject {
    public static let shared = AppSettings()

    private enum Keys {
        static let ignored = "ignoredBundleIDs"
        static let sound = "soundFeedback"
        static let hotkey = "hotkeyEnabled"
        static let muteHotkeyKeyCode = "muteHotkeyKeyCode"
        static let muteHotkeyModifiers = "muteHotkeyModifiers"
        static let settingsHotkeyKeyCode = "settingsHotkeyKeyCode"
        static let settingsHotkeyModifiers = "settingsHotkeyModifiers"
        static let muteMouseButton = "muteMouseButton"
        static let mirror = "mirrorDiscordMute"
        static let undeafen = "undeafenOnUnmute"
        static let discordEnabled = "discordEnabled"
        static let discordClientID = "discordClientID"
        static let discordToken = "discordAccessToken"
        static let discordRefreshToken = "discordRefreshToken"
        static let discordTokenExpiry = "discordTokenExpiry"
        static let onboardingCompleted = "onboardingCompleted"
    }

    private let defaults: UserDefaults
    private let secrets: SecretStore

    @Published public var ignoredBundleIDs: Set<String> {
        didSet { defaults.set(Array(ignoredBundleIDs).sorted(), forKey: Keys.ignored) }
    }

    @Published public var soundFeedback: Bool {
        didSet { defaults.set(soundFeedback, forKey: Keys.sound) }
    }

    @Published public var hotkeyEnabled: Bool {
        didSet { defaults.set(hotkeyEnabled, forKey: Keys.hotkey) }
    }

    /// Global mute-toggle combination (⌥⌘M unless the user recorded another).
    @Published public var muteHotkey: HotkeyCombination {
        didSet {
            defaults.set(Int(muteHotkey.keyCode), forKey: Keys.muteHotkeyKeyCode)
            defaults.set(Int(muteHotkey.carbonModifiers), forKey: Keys.muteHotkeyModifiers)
        }
    }

    /// Global open-Settings combination (⌥⌘S unless recorded otherwise).
    @Published public var settingsHotkey: HotkeyCombination {
        didSet {
            defaults.set(Int(settingsHotkey.keyCode), forKey: Keys.settingsHotkeyKeyCode)
            defaults.set(Int(settingsHotkey.carbonModifiers), forKey: Keys.settingsHotkeyModifiers)
        }
    }

    /// Mirror Discord's own mute state to the hardware mic, and vice versa.
    @Published public var mirrorDiscordMute: Bool {
        didSet { defaults.set(mirrorDiscordMute, forKey: Keys.mirror) }
    }

    /// When unmuting from the stem while Discord is deafened, also undeafen.
    @Published public var undeafenOnUnmute: Bool {
        didSet { defaults.set(undeafenOnUnmute, forKey: Keys.undeafen) }
    }

    @Published public var discordEnabled: Bool {
        didSet { defaults.set(discordEnabled, forKey: Keys.discordEnabled) }
    }

    @Published public var discordClientID: String {
        didSet { defaults.set(discordClientID, forKey: Keys.discordClientID) }
    }

    /// Set once the first-run guide has been completed or dismissed.
    @Published public var onboardingCompleted: Bool {
        didSet { defaults.set(onboardingCompleted, forKey: Keys.onboardingCompleted) }
    }

    /// Extra mute trigger: a mouse button number (1 = right, 2 = middle,
    /// 3+ = side buttons), or -1 when unset. Works in other apps only with
    /// Accessibility permission (global event monitors).
    @Published public var muteMouseButton: Int {
        didSet { defaults.set(muteMouseButton, forKey: Keys.muteMouseButton) }
    }

    /// Reflects SMAppService; the setter is applied by the UI through LoginItem.
    @Published public var launchAtLogin: Bool

    public init(defaults: UserDefaults = .standard, secrets: SecretStore = FileSecretStore()) {
        self.defaults = defaults
        self.secrets = secrets
        if Bundle.main.bundleIdentifier == AppInfo.bundleID {
            Self.migrateLegacyDefaults(
                into: defaults, from: Self.legacyBundleID)
        }
        defaults.register(defaults: [
            Keys.sound: true,
            Keys.hotkey: true,
            Keys.mirror: true,
            Keys.undeafen: true,
            Keys.discordEnabled: true,
            Keys.muteHotkeyKeyCode: Int(HotkeyCombination.defaultMute.keyCode),
            Keys.muteHotkeyModifiers: Int(HotkeyCombination.defaultMute.carbonModifiers),
            Keys.settingsHotkeyKeyCode: Int(HotkeyCombination.defaultSettings.keyCode),
            Keys.settingsHotkeyModifiers: Int(HotkeyCombination.defaultSettings.carbonModifiers),
            Keys.muteMouseButton: -1
        ])
        ignoredBundleIDs = Set(defaults.stringArray(forKey: Keys.ignored) ?? [])
        soundFeedback = defaults.bool(forKey: Keys.sound)
        hotkeyEnabled = defaults.bool(forKey: Keys.hotkey)
        muteHotkey = Self.loadCombination(
            keyCode: defaults.integer(forKey: Keys.muteHotkeyKeyCode),
            modifiers: defaults.integer(forKey: Keys.muteHotkeyModifiers),
            fallback: .defaultMute)
        let loadedSettingsHotkey = Self.loadCombination(
            keyCode: defaults.integer(forKey: Keys.settingsHotkeyKeyCode),
            modifiers: defaults.integer(forKey: Keys.settingsHotkeyModifiers),
            fallback: .defaultSettings)
        settingsHotkey = loadedSettingsHotkey == .legacyDefaultSettings
            ? .defaultSettings
            : loadedSettingsHotkey
        mirrorDiscordMute = defaults.bool(forKey: Keys.mirror)
        undeafenOnUnmute = defaults.bool(forKey: Keys.undeafen)
        discordEnabled = defaults.bool(forKey: Keys.discordEnabled)
        let savedClientID = defaults.string(forKey: Keys.discordClientID) ?? ""
        discordClientID = savedClientID.isEmpty ? Self.builtInDiscordClientID : savedClientID
        muteMouseButton = defaults.integer(forKey: Keys.muteMouseButton)
        onboardingCompleted = defaults.bool(forKey: Keys.onboardingCompleted)
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private static func loadCombination(keyCode: Int, modifiers: Int, fallback: HotkeyCombination) -> HotkeyCombination {
        guard keyCode > 0, modifiers != 0 else { return fallback }
        return HotkeyCombination(keyCode: UInt32(keyCode), carbonModifiers: UInt32(modifiers))
    }

    /// Bundle identifier used before the app was renamed. Existing installs keep
    /// their preferences after the rename.
    static let legacyBundleID = "com.macmuteairpods.app"

    /// Copies preferences from the old bundle identifier. The first-run guide is
    /// intentionally left unset so the new identity explains the one-time
    /// microphone prompt it needs after the rename.
    static func migrateLegacyDefaults(into defaults: UserDefaults, from domain: String) {
        let marker = "migratedFromMacMuteAirPods"
        guard !defaults.bool(forKey: marker) else { return }
        defer { defaults.set(true, forKey: marker) }
        guard let legacy = UserDefaults(suiteName: domain),
              let values = legacy.persistentDomain(forName: domain)
        else { return }
        for (key, value) in values where key != Keys.onboardingCompleted {
            defaults.set(value, forKey: key)
        }
    }

    /// A Client ID is all that is needed: public clients use PKCE, so there is
    /// no client secret to collect or store.
    public var discordConfigured: Bool {
        !discordClientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Optional shared application ID injected at build time via Info.plist.
    /// When present, users only have to click Connect and authorize.
    public static var builtInDiscordClientID: String {
        (Bundle.main.object(forInfoDictionaryKey: "DiscordDefaultClientID") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    public var discordUsesBuiltInClientID: Bool {
        let builtIn = Self.builtInDiscordClientID
        return !builtIn.isEmpty &&
        discordClientID.trimmingCharacters(in: .whitespacesAndNewlines) == builtIn
    }

    public var storedDiscordToken: String? {
        get { secrets.get(Keys.discordToken) }
        set {
            if let newValue { secrets.set(newValue, account: Keys.discordToken) }
            else { secrets.delete(Keys.discordToken) }
        }
    }

    public var storedDiscordRefreshToken: String? {
        get { secrets.get(Keys.discordRefreshToken) }
        set {
            if let newValue { secrets.set(newValue, account: Keys.discordRefreshToken) }
            else { secrets.delete(Keys.discordRefreshToken) }
        }
    }

    public var discordTokenExpiry: Date? {
        get { defaults.object(forKey: Keys.discordTokenExpiry) as? Date }
        set { defaults.set(newValue, forKey: Keys.discordTokenExpiry) }
    }

    public func resetDiscordAuthorization() {
        secrets.delete(Keys.discordToken)
        secrets.delete(Keys.discordRefreshToken)
        defaults.removeObject(forKey: Keys.discordTokenExpiry)
    }
}
