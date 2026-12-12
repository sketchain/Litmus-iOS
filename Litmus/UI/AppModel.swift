import AuthenticationServices
import Foundation
import Observation

/// A signed-in session: one server, one token manager.
struct Session: Sendable {
    let id = UUID()
    let serverURL: URL
    let clientID: String
    let tokens: TokenManager
    let api: LitmusAPI
}

/// App-wide state: launching → signed out ↔ signed in.
@Observable
@MainActor
final class AppModel {
    enum Phase {
        case launching
        case signedOut
        case signedIn(Session)
    }

    private(set) var phase: Phase = .launching
    /// Shown on the login page after the session ended on its own.
    var notice: String?

    private let store: any CredentialStore
    private let defaults: UserDefaults

    init(store: any CredentialStore = KeychainStore(), defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
    }

    // Prefill for the login form (not secret).
    var lastServer: String {
        get { defaults.string(forKey: "lastServer") ?? "" }
        set { defaults.set(newValue, forKey: "lastServer") }
    }

    var lastClientID: String {
        get { defaults.string(forKey: "lastClientID") ?? "litmus-ios" }
        set { defaults.set(newValue, forKey: "lastClientID") }
    }

    var session: Session? {
        if case .signedIn(let s) = phase { return s }
        return nil
    }

    func start() async {
        guard case .launching = phase else { return }
        do {
            if let credentials = try store.load() {
                phase = .signedIn(makeSession(credentials))
                return
            }
        } catch {
            notice = error.localizedDescription
        }
        phase = .signedOut
    }

    /// Full login: discovery → browser (PKCE) → token exchange → Keychain.
    /// `authenticate` opens the authorize URL and returns the callback URL.
    func signIn(
        server: String, clientID rawClientID: String, clientSecret rawSecret: String,
        authenticate: (URL) async throws -> URL
    ) async throws {
        let base = try OAuthClient.normalizeServerURL(server)
        let clientID = try Formatting.requireText(rawClientID, field: "Client ID ")
        let clientSecret = try Formatting.requireText(rawSecret, field: "Client Secret ")
        let resource = OAuthClient.mcpEndpoint(for: base)

        let metadata = try await OAuthClient.discover(base: base)
        let pkce = PKCE()
        let state = PKCE.randomURLSafe(bytes: 16)
        guard let url = OAuthClient.authorizeURL(metadata: metadata, clientID: clientID, challenge: pkce.challenge, state: state, resource: resource) else {
            throw LitmusError.oauth("授权地址无效")
        }
        let callback = try await authenticate(url)
        let code = try OAuthClient.code(fromCallback: callback, expectedState: state)
        let tokens: TokenResponse
        do {
            tokens = try await OAuthClient.exchangeCode(code, verifier: pkce.verifier, metadata: metadata, clientID: clientID, clientSecret: clientSecret, resource: resource)
        } catch let error as OAuthTokenError {
            throw LitmusError.oauth(error.code == "invalid_client" ? "Client ID 或 Client Secret 不正确" : (error.detail ?? error.code))
        }
        var credentials = Credentials(
            serverURL: base, clientID: clientID, clientSecret: clientSecret,
            tokenEndpoint: metadata.tokenEndpoint, accessToken: "", refreshToken: nil, expiresAt: Date()
        )
        credentials.apply(tokens)
        try store.save(credentials)

        lastServer = base.absoluteString
        lastClientID = clientID
        notice = nil
        phase = .signedIn(makeSession(credentials))
    }

    func signOut() async {
        if let session {
            await session.tokens.signOut()
        } else {
            try? store.clear()
        }
        phase = .signedOut
    }

    /// Call with any error from the API: a signed-out error returns to the login page.
    /// Returns true when it was handled that way.
    @discardableResult
    func handle(_ error: any Error) -> Bool {
        guard (error as? LitmusError) == .signedOut else { return false }
        sessionEnded()
        return true
    }

    private func sessionEnded() {
        guard session != nil else { return }
        try? store.clear()
        notice = "登录已失效，请重新登录"
        phase = .signedOut
    }

    private func makeSession(_ credentials: Credentials) -> Session {
        // AppModel lives as long as the app, so the strong capture is fine.
        let tokens = TokenManager(credentials: credentials, store: store, onSignOut: { [self] in
            await self.sessionEnded()
        })
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let client = MCPClient(endpoint: credentials.mcpEndpoint, tokens: tokens, clientVersion: version)
        return Session(serverURL: credentials.serverURL, clientID: credentials.clientID, tokens: tokens, api: LitmusAPI(caller: client))
    }
}
