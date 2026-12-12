import Foundation
import Testing
@testable import Litmus

/// Refresher stub: counts calls, optionally waits, then returns or throws.
private actor StubRefresher: TokenRefresher {
    var calls = 0
    let outcome: Result<TokenResponse, OAuthTokenError>
    let delay: Duration

    init(_ outcome: Result<TokenResponse, OAuthTokenError>, delay: Duration = .zero) {
        self.outcome = outcome
        self.delay = delay
    }

    func refresh(_ credentials: Credentials) async throws -> TokenResponse {
        calls += 1
        if delay > .zero { try await Task.sleep(for: delay) }
        return try outcome.get()
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

struct TokenManagerTests {
    private func credentials(expiresIn: TimeInterval) -> Credentials {
        Credentials(
            serverURL: URL(string: "https://mcp.icmp.day/status")!,
            clientID: "litmus-ios", clientSecret: "s",
            tokenEndpoint: URL(string: "https://mcp.icmp.day/status/token")!,
            accessToken: "old", refreshToken: "r1",
            expiresAt: Date().addingTimeInterval(expiresIn)
        )
    }

    private let fresh = TokenResponse(accessToken: "new", tokenType: "Bearer", expiresIn: 3600, refreshToken: "r2")

    @Test func validToken_isReturnedWithoutRefresh() async throws {
        let refresher = StubRefresher(.success(fresh))
        let manager = TokenManager(credentials: credentials(expiresIn: 600), store: MemoryCredentialStore(), refresher: refresher)
        #expect(try await manager.accessToken() == "old")
        #expect(await refresher.calls == 0)
    }

    @Test func nearExpiry_refreshesAndPersists() async throws {
        let store = MemoryCredentialStore()
        let refresher = StubRefresher(.success(fresh))
        let manager = TokenManager(credentials: credentials(expiresIn: 30), store: store, refresher: refresher)
        #expect(try await manager.accessToken() == "new")
        let saved = try #require(try store.load())
        #expect(saved.accessToken == "new")
        #expect(saved.refreshToken == "r2")
        #expect(saved.expiresAt.timeIntervalSinceNow > 3000)
    }

    @Test func concurrentCallers_shareOneRefresh() async throws {
        let refresher = StubRefresher(.success(fresh), delay: .milliseconds(100))
        let manager = TokenManager(credentials: credentials(expiresIn: -10), store: MemoryCredentialStore(), refresher: refresher)
        async let a = manager.accessToken()
        async let b = manager.accessToken()
        async let c = manager.refreshAfterUnauthorized(rejected: "old")
        let tokens = try await [a, b, c]
        #expect(tokens == ["new", "new", "new"])
        #expect(await refresher.calls == 1)
    }

    @Test func unauthorizedWithStaleToken_returnsCurrentToken() async throws {
        let refresher = StubRefresher(.success(fresh))
        let manager = TokenManager(credentials: credentials(expiresIn: 600), store: MemoryCredentialStore(), refresher: refresher)
        #expect(try await manager.refreshAfterUnauthorized(rejected: "something-older") == "old")
        #expect(await refresher.calls == 0)
    }

    @Test(arguments: ["invalid_grant", "invalid_client"])
    func rejectedRefresh_signsOutAndClearsStore(_ code: String) async throws {
        let store = MemoryCredentialStore(credentials(expiresIn: -10))
        let signedOut = Flag()
        let manager = TokenManager(
            credentials: credentials(expiresIn: -10), store: store,
            refresher: StubRefresher(.failure(OAuthTokenError(status: 400, code: code))),
            onSignOut: { signedOut.set() }
        )
        await #expect(throws: LitmusError.signedOut) { _ = try await manager.accessToken() }
        #expect(try store.load() == nil)
        #expect(signedOut.isSet)
        #expect(await manager.current == nil)
    }

    @Test func transientRefreshFailure_keepsSession() async throws {
        let store = MemoryCredentialStore(credentials(expiresIn: -10))
        let manager = TokenManager(
            credentials: credentials(expiresIn: -10), store: store,
            refresher: StubRefresher(.failure(OAuthTokenError(status: 503, code: "http_503")))
        )
        await #expect(throws: OAuthTokenError.self) { _ = try await manager.accessToken() }
        #expect(try store.load() != nil)
        #expect(await manager.current != nil)
    }

    @Test func signOut_clearsEverything() async throws {
        let store = MemoryCredentialStore(credentials(expiresIn: 600))
        let manager = TokenManager(credentials: credentials(expiresIn: 600), store: store)
        await manager.signOut()
        #expect(try store.load() == nil)
        await #expect(throws: LitmusError.signedOut) { _ = try await manager.accessToken() }
    }
}
