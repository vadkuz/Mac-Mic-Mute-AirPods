import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

@Suite("File secret store")
struct FileSecretStoreTests {
    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("MacMicMuteAirPodsSecrets.\(UUID().uuidString)")
    }

    @Test func roundTripsAcrossInstances() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = FileSecretStore(directory: directory)
        #expect(store.get("missing") == nil)

        store.set("token", account: "discordAccessToken")
        store.set("refresh", account: "discordRefreshToken")

        #expect(store.get("discordAccessToken") == "token")
        #expect(store.get("discordRefreshToken") == "refresh")

        let reloaded = FileSecretStore(directory: directory)
        #expect(reloaded.get("discordAccessToken") == "token")
    }

    @Test func deleteRemovesOnlyOneAccount() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = FileSecretStore(directory: directory)
        store.set("a", account: "one")
        store.set("b", account: "two")

        store.delete("one")

        #expect(store.get("one") == nil)
        #expect(store.get("two") == "b")
    }

    @Test func fileAndFolderArePrivate() throws {
        let directory = makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = FileSecretStore(directory: directory)
        store.set("token", account: "discordAccessToken")

        let folder = directory.appendingPathComponent("Mac-Mic-Mute-AirPods", isDirectory: true)
        let file = folder.appendingPathComponent("secrets.json")

        let fileMode = try FileManager.default
            .attributesOfItem(atPath: file.path)[.posixPermissions] as? NSNumber
        let folderMode = try FileManager.default
            .attributesOfItem(atPath: folder.path)[.posixPermissions] as? NSNumber

        #expect(fileMode?.intValue == 0o600)
        #expect(folderMode?.intValue == 0o700)
    }
}
