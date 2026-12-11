import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

final class MemorySecretStore: SecretStore {
    private var values: [String: String] = [:]

    func get(_ account: String) -> String? { values[account] }
    func set(_ value: String, account: String) { values[account] = value }
    func delete(_ account: String) { values.removeValue(forKey: account) }
}

@Suite("Settings persistence")
final class AppSettingsTests {
    private let suiteName: String
    private let defaults: UserDefaults
    private let secrets = MemorySecretStore()

    init() {
        suiteName = "MacMicMuteAirPodsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    deinit {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func makeSettings() -> AppSettings {
        AppSettings(defaults: defaults, secrets: secrets)
    }

    @Test func shippedDefaults() {
        let settings = makeSettings()

        #expect(settings.soundFeedback)
        #expect(settings.hotkeyEnabled)
        #expect(settings.mirrorDiscordMute)
        #expect(settings.undeafenOnUnmute)
        #expect(settings.discordEnabled)
        #expect(!settings.discordConfigured)
        #expect(settings.ignoredBundleIDs.isEmpty)
    }

    @Test func ignoredBundleIDsPersist() {
        let settings = makeSettings()
        settings.ignoredBundleIDs = ["com.example.recorder", "com.example.other"]

        let reloaded = makeSettings()
        #expect(reloaded.ignoredBundleIDs == ["com.example.recorder", "com.example.other"])
    }

    @Test func togglesPersist() {
        let settings = makeSettings()
        settings.soundFeedback = false
        settings.hotkeyEnabled = false
        settings.mirrorDiscordMute = false

        let reloaded = makeSettings()
        #expect(!reloaded.soundFeedback)
        #expect(!reloaded.hotkeyEnabled)
        #expect(!reloaded.mirrorDiscordMute)
    }

    @Test func clientIDIsTheOnlyRequirement() {
        let settings = makeSettings()
        #expect(!settings.discordConfigured)

        settings.discordClientID = " 12345 "

        #expect(settings.discordConfigured)
        #expect(makeSettings().discordClientID == " 12345 ")
    }

    @Test func tokensGoToSecretStore() {
        let settings = makeSettings()
        settings.storedDiscordToken = "token"
        settings.storedDiscordRefreshToken = "refresh"

        #expect(secrets.get("discordAccessToken") == "token")
        #expect(secrets.get("discordRefreshToken") == "refresh")

        let reloaded = makeSettings()
        #expect(reloaded.storedDiscordToken == "token")
        #expect(reloaded.storedDiscordRefreshToken == "refresh")
    }

    @Test func onboardingFlagStartsUnsetAndPersists() {
        let settings = makeSettings()
        #expect(!settings.onboardingCompleted)

        settings.onboardingCompleted = true

        #expect(makeSettings().onboardingCompleted)
    }

    @Test func preferencesMigrateFromThePreRenameBundleIDOnce() {
        let legacyName = "MacMicMuteAirPodsTests.legacy.\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: legacyName)!
        legacy.set(false, forKey: "soundFeedback")
        legacy.set(false, forKey: "hotkeyEnabled")
        legacy.set(["com.example.recorder"], forKey: "ignoredBundleIDs")
        legacy.set(true, forKey: "onboardingCompleted")

        AppSettings.migrateLegacyDefaults(into: defaults, from: legacyName)

        var settings = makeSettings()
        #expect(!settings.soundFeedback)
        #expect(!settings.hotkeyEnabled)
        #expect(settings.ignoredBundleIDs == ["com.example.recorder"])
        // The guide is shown once more, because the new identity needs the
        // microphone permission again.
        #expect(!settings.onboardingCompleted)

        // A later change is not overwritten by a second migration pass.
        settings.soundFeedback = true
        AppSettings.migrateLegacyDefaults(into: defaults, from: legacyName)
        #expect(makeSettings().soundFeedback)

        legacy.removePersistentDomain(forName: legacyName)
    }

    @Test func resetAuthorizationClearsOnlyTokens() {
        let settings = makeSettings()
        settings.discordClientID = "12345"
        settings.storedDiscordToken = "token"
        settings.storedDiscordRefreshToken = "refresh"
        settings.discordTokenExpiry = Date()

        settings.resetDiscordAuthorization()

        #expect(settings.storedDiscordToken == nil)
        #expect(settings.storedDiscordRefreshToken == nil)
        #expect(settings.discordTokenExpiry == nil)
        #expect(settings.discordClientID == "12345")
    }
}
