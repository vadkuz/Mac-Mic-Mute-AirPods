import Foundation

/// Stores secrets in a 0600 file under Application Support.
///
/// The app is ad-hoc signed, so its Keychain ACL changes on every rebuild and
/// macOS asks for the login password each time. A private file avoids that
/// while keeping the token readable only by the current user.
public final class FileSecretStore: SecretStore {
    private let url: URL
    private let lock = NSLock()
    /// In-memory mirror of the file: reads happen on token checks and must
    /// not re-read (and re-parse) the file every time.
    private var cachedValues: [String: String]?

    public init(directory: URL? = nil) {
        let base = directory
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = base.appendingPathComponent("Mac-Mic-Mute-AirPods", isDirectory: true)
        url = folder.appendingPathComponent("secrets.json")
        ensureDirectory(folder)
        if directory == nil {
            migrateLegacySecrets(in: base)
        }
    }

    /// Earlier builds stored the token under the pre-rename folder. Move it over
    /// once so the Discord authorization survives the rename.
    private func migrateLegacySecrets(in base: URL) {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: url.path) else { return }
        let legacy = base
            .appendingPathComponent("Mac-Mute-AirPods", isDirectory: true)
            .appendingPathComponent("secrets.json")
        guard manager.fileExists(atPath: legacy.path),
              let data = try? Data(contentsOf: legacy)
        else { return }
        try? data.write(to: url, options: [.atomic])
        try? manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public func get(_ account: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return contents()[account]
    }

    public func set(_ value: String, account: String) {
        lock.lock()
        defer { lock.unlock() }
        var values = contents()
        values[account] = value
        write(values)
    }

    public func delete(_ account: String) {
        lock.lock()
        defer { lock.unlock() }
        var values = contents()
        guard values.removeValue(forKey: account) != nil else { return }
        write(values)
    }

    private func ensureDirectory(_ folder: URL) {
        let manager = FileManager.default
        try? manager.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
    }

    private func contents() -> [String: String] {
        if let cachedValues { return cachedValues }
        let values = readFromDisk()
        cachedValues = values
        return values
    }

    private func readFromDisk() -> [String: String] {
        guard let data = try? Data(contentsOf: url),
              let values = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return values
    }

    private func write(_ values: [String: String]) {
        cachedValues = values
        guard let data = try? JSONEncoder().encode(values) else { return }
        try? data.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
