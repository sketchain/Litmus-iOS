import CryptoKit
import Foundation
import Security

/// PKCE (RFC 7636) verifier/challenge pair, S256 only.
struct PKCE: Sendable {
    let verifier: String
    let challenge: String

    init() {
        self.init(verifier: Self.randomURLSafe(bytes: 32))
    }

    init(verifier: String) {
        self.verifier = verifier
        self.challenge = Self.challenge(for: verifier)
    }

    static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    /// Random base64url string from `bytes` bytes of SecRandom output.
    static func randomURLSafe(bytes: Int) -> String {
        var buffer = [UInt8](repeating: 0, count: bytes)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes, &buffer)
        if status != errSecSuccess {
            // SecRandomCopyBytes does not fail in practice; fall back to the system RNG.
            var rng = SystemRandomNumberGenerator()
            buffer = (0 ..< bytes).map { _ in UInt8.random(in: .min ... .max, using: &rng) }
        }
        return base64URL(Data(buffer))
    }

    static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
