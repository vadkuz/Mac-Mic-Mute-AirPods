import CryptoKit
import Foundation

/// PKCE (RFC 7636) helpers for Discord's authorization-code flow. Public
/// clients exchange the code with a verifier instead of a client secret.
enum DiscordPKCE {
    struct Pair {
        let verifier: String
        let challenge: String
    }

    static func generate() -> Pair {
        var bytes = [UInt8](repeating: 0, count: 32)
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: .min ... .max)
        }
        let verifier = base64URL(Data(bytes))
        return Pair(verifier: verifier, challenge: challenge(for: verifier))
    }

    static func challenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URL(Data(digest))
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
