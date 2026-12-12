import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Everything needed to talk to one Litmus server. Stored in the Keychain as JSON.
struct Credentials: Codable, Sendable, Equatable {
    var serverURL: URL
    var clientID: String
    var clientSecret: String
    var tokenEndpoint: URL
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date

    var mcpEndpoint: URL { OAuthClient.mcpEndpoint(for: serverURL) }

    mutating func apply(_ response: TokenResponse, now: Date = Date()) {
        accessToken = response.accessToken
        if let refresh = response.refreshToken, !refresh.isEmpty {
            refreshToken = refresh
        }
        expiresAt = now.addingTimeInterval(TimeInterval(response.expiresIn ?? 3600))
    }
}

/// Persists credentials (Keychain on device, in-memory in tests).
protocol CredentialStore: Sendable {
    func load() throws -> Credentials?
    func save(_ credentials: Credentials) throws
    func clear() throws
}

/// Refreshes the token endpoint. Abstracted for tests.
protocol TokenRefresher: Sendable {
    func refresh(_ credentials: Credentials) async throws -> TokenResponse
}

struct HTTPTokenRefresher: TokenRefresher {
    var session: URLSession = .shared

    func refresh(_ credentials: Credentials) async throws -> TokenResponse {
        guard let refreshToken = credentials.refreshToken else {
            throw OAuthTokenError(status: 400, code: "invalid_grant", detail: "no refresh token")
        }
        return try await OAuthClient.refresh(
            refreshToken, tokenEndpoint: credentials.tokenEndpoint,
            clientID: credentials.clientID, clientSecret: credentials.clientSecret, session: session
        )
    }
}

/// Owns the current credentials: hands out access tokens, refreshes them (one refresh
/// in flight at a time, proactively 60 s before expiry) and signs out when the server
/// rejects the refresh token or the client.
actor TokenManager: AccessTokenProvider {
    private var credentials: Credentials?
    private let store: any CredentialStore
    private let refresher: any TokenRefresher
    private let now: @Sendable () -> Date
    private var refreshTask: Task<Credentials, any Error>?
    private let onSignOut: @Sendable () async -> Void

    init(
        credentials: Credentials,
        store: any CredentialStore,
        refresher: any TokenRefresher = HTTPTokenRefresher(),
        now: @escaping @Sendable () -> Date = { Date() },
        onSignOut: @escaping @Sendable () async -> Void = {}
    ) {
        self.credentials = credentials
        self.store = store
        self.refresher = refresher
        self.now = now
        self.onSignOut = onSignOut
    }

    var current: Credentials? { credentials }

    func accessToken() async throws -> String {
        guard let credentials else { throw LitmusError.signedOut }
        if credentials.expiresAt.timeIntervalSince(now()) > 60 {
            return credentials.accessToken
        }
        if credentials.refreshToken == nil, credentials.expiresAt > now() {
            return credentials.accessToken
        }
        return try await refreshed().accessToken
    }

    func refreshAfterUnauthorized(rejected: String) async throws -> String {
        guard let credentials else { throw LitmusError.signedOut }
        if credentials.accessToken != rejected {
            // Someone else already refreshed.
            return credentials.accessToken
        }
        return try await refreshed().accessToken
    }

    /// Forgets the session locally (logout).
    func signOut() {
        refreshTask?.cancel()
        refreshTask = nil
        credentials = nil
        try? store.clear()
    }

    private func refreshed() async throws -> Credentials {
        if let refreshTask {
            return try await refreshTask.value
        }
        guard let start = credentials else { throw LitmusError.signedOut }
        let refresher = self.refresher
        let task = Task<Credentials, any Error> {
            let response = try await refresher.refresh(start)
            var next = start
            next.apply(response, now: Date())
            return next
        }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            var next = try await task.value
            next.expiresAt = now().addingTimeInterval(next.expiresAt.timeIntervalSince(Date()))
            credentials = next
            do {
                try store.save(next)
            } catch {
                // The new tokens still work for this run; the next launch will need to log in.
            }
            return next
        } catch let error as OAuthTokenError where error.endsSession {
            await endSession()
            throw LitmusError.signedOut
        } catch is CancellationError {
            throw LitmusError.signedOut
        }
    }

    private func endSession() async {
        credentials = nil
        try? store.clear()
        await onSignOut()
    }
}
