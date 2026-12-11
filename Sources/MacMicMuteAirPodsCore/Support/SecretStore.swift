import Foundation

/// Minimal key-value store for secrets (Discord tokens).
///
/// The shipped implementation is `FileSecretStore`, which keeps the token in a
/// `0600` file so a rebuild cannot invalidate a Keychain ACL. Tests use an
/// in-memory store.
public protocol SecretStore {
    func get(_ account: String) -> String?
    func set(_ value: String, account: String)
    func delete(_ account: String)
}
