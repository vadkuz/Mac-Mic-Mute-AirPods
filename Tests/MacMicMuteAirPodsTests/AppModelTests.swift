import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

@Suite("Model and errors")
struct AppModelTests {
    private func makeModel() -> AppModel {
        let suite = "MacMicMuteAirPodsModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = AppSettings(defaults: defaults, secrets: MemorySecretStore())
        return AppModel(settings: settings)
    }

    @Test func statusTitles() {
        let model = makeModel()

        model.micState = .on
        #expect(model.statusTitle == "Microphone on")
        #expect(!model.isMuted)
        #expect(model.usageTitle == nil)

        model.usingApps = [MicUser(bundleID: "com.hnc.Discord", name: "Discord")]
        #expect(model.usageTitle == "Mic in use by: Discord")

        model.micState = .muted
        #expect(model.statusTitle == "Microphone muted")
        #expect(model.isMuted)
    }

    @Test func discordTitles() {
        let model = makeModel()

        model.discordState = .connected(user: "testuser")
        #expect(model.discordTitle == "Discord: connected as testuser")
        #expect(model.discordState.isConnected)

        model.discordState = .authorizing
        #expect(!model.discordState.isConnected)
        #expect(model.discordTitle == "Discord: waiting for authorization…")
    }

    @Test func errorDescriptions() {
        #expect(DiscordRPCError.http(status: 401, message: "").localizedDescription
            == "Discord authorization failed")
        #expect(DiscordRPCError.commandFailed(code: 4007, message: "").localizedDescription
            == "Invalid Discord client ID")
        #expect(DiscordRPCError.commandFailed(code: 4009, message: "").localizedDescription
            == "Discord authorization expired")
    }

    @Test func appInfo() {
        #expect(AppInfo.name == "Mac-Mic-Mute-AirPods")
        #expect(AppInfo.bundleID == "com.macmicmuteairpods.app")
        #expect(DiscordApp.bundleIDs.contains("com.hnc.Discord"))
        #expect(DiscordApp.bundleIDs.contains("com.hnc.Discord.ptb"))
        #expect(DiscordApp.bundleIDs.contains("com.hnc.Discord.canary"))
    }
}
