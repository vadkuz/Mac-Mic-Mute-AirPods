import Foundation
import Testing
@testable import MacMicMuteAirPodsCore

@Suite("Discord PKCE")
struct DiscordPKCETests {
    // RFC 7636 Appendix B test vector.
    @Test func challengeMatchesRFCVector() {
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let challenge = DiscordPKCE.challenge(for: verifier)

        #expect(challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test func generatedPairIsValid() {
        let pair = DiscordPKCE.generate()

        // 32 random bytes encode to 43 base64url characters.
        #expect(pair.verifier.count == 43)
        #expect(!pair.verifier.contains("+"))
        #expect(!pair.verifier.contains("/"))
        #expect(!pair.verifier.contains("="))
        #expect(pair.challenge == DiscordPKCE.challenge(for: pair.verifier))
        #expect(pair.challenge.count == 43)
    }

    @Test func pairsAreUnique() {
        #expect(DiscordPKCE.generate().verifier != DiscordPKCE.generate().verifier)
    }
}
