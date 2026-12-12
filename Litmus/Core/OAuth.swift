import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// RFC 8414 authorization server metadata (the fields the app uses).
struct AuthServerMetadata: Decodable, Sendable, Equatable {
    var issuer: String?
    var authorizationEndpoint: URL
    var tokenEndpoint: URL
    var codeChallengeMethodsSupported: [String]?

    private enum CodingKeys: String, CodingKey {
        case issuer
        case authorizationEndpoint = "authorization_endpoint"
        case tokenEndpoint = "token_endpoint"
        case codeChallengeMethodsSupported = "code_challenge_methods_supported"
    }
}

/// Token endpoint response.
struct TokenResponse: Decodable, Sendable {
    var accessToken: String
    var tokenType: String?
    var expiresIn: Int?
    var refreshToken: String?

    private enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}

/// OAuth error body (RFC 6749 §5.2).
struct OAuthErrorBody: Decodable, Sendable {
    var error: String
    var errorDescription: String?

    private enum CodingKeys: String, CodingKey {
        case error
        case errorDescription = "error_description"
    }
}

/// A token endpoint failure. `invalid_grant` / `invalid_client` mean the session is over.
struct OAuthTokenError: Error, Equatable, Sendable {
    var status: Int
    var code: String
    var detail: String?

    var endsSession: Bool {
        code == "invalid_grant" || code == "invalid_client" || code == "unauthorized_client"
    }
}

/// Server address handling and the OAuth 2.1 endpoints (authorization code + PKCE,
/// refresh, client_secret_post).
enum OAuthClient {
    static let redirectURI = "litmus://oauth/callback"
    static let callbackScheme = "litmus"

    /// Normalizes what the user typed as server address into Litmus's public_url:
    /// adds https:// when there is no scheme, drops query/fragment, trailing slashes
    /// and a trailing `/mcp` (people often paste the MCP endpoint).
    static func normalizeServerURL(_ input: String) throws -> URL {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw LitmusError.invalidInput("请填写服务器地址") }
        if !text.contains("://") {
            text = "https://" + text
        }
        guard var comps = URLComponents(string: text),
              let scheme = comps.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = comps.host, !host.isEmpty
        else {
            throw LitmusError.invalidInput("服务器地址无效")
        }
        comps.scheme = scheme
        comps.query = nil
        comps.fragment = nil
        var path = comps.path
        while path.hasSuffix("/") { path.removeLast() }
        if path.lowercased().hasSuffix("/mcp") { path.removeLast(4) }
        while path.hasSuffix("/") { path.removeLast() }
        comps.path = path
        guard let url = comps.url else { throw LitmusError.invalidInput("服务器地址无效") }
        return url
    }

    /// The MCP endpoint under a normalized server URL.
    static func mcpEndpoint(for base: URL) -> URL {
        base.appendingPathComponent("mcp")
    }

    /// Discovery URLs, most likely first: metadata under the public_url prefix (what
    /// Litmus serves behind a sub-path proxy), the RFC 8414 path-inserted form at the
    /// origin, then the OpenID Connect variants.
    static func discoveryCandidates(for base: URL) -> [URL] {
        let path = base.path
        var origin = URLComponents(url: base, resolvingAgainstBaseURL: false) ?? URLComponents()
        origin.path = ""
        let originString = origin.url?.absoluteString ?? base.absoluteString
        let prefixed = base.absoluteString
        var list = [
            prefixed + "/.well-known/oauth-authorization-server",
        ]
        if !path.isEmpty {
            list.append(originString + "/.well-known/oauth-authorization-server" + path)
        }
        list.append(prefixed + "/.well-known/openid-configuration")
        if !path.isEmpty {
            list.append(originString + "/.well-known/openid-configuration" + path)
        }
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }.compactMap(URL.init(string:))
    }

    static func discover(base: URL, session: URLSession = .shared) async throws -> AuthServerMetadata {
        var lastError: (any Error)?
        for url in discoveryCandidates(for: base) {
            do {
                var req = URLRequest(url: url)
                req.timeoutInterval = 15
                req.setValue("application/json", forHTTPHeaderField: "Accept")
                let (data, response) = try await session.data(for: req)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { continue }
                return try JSONDecoder().decode(AuthServerMetadata.self, from: data)
            } catch {
                lastError = error
            }
        }
        if let lastError {
            throw LitmusError.oauth("找不到 OAuth 元数据（\(lastError.localizedDescription)）")
        }
        throw LitmusError.oauth("找不到 OAuth 元数据，请确认服务器地址（public_url）")
    }

    static func authorizeURL(metadata: AuthServerMetadata, clientID: String, challenge: String, state: String, resource: URL) -> URL? {
        guard var comps = URLComponents(url: metadata.authorizationEndpoint, resolvingAgainstBaseURL: false) else { return nil }
        var items = comps.queryItems ?? []
        items += [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "resource", value: resource.absoluteString),
        ]
        comps.queryItems = items
        return comps.url
    }

    /// Extracts the code from the callback URL, checking `state`.
    static func code(fromCallback url: URL, expectedState: String) throws -> String {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if let error = value("error") {
            throw LitmusError.oauth(value("error_description") ?? error)
        }
        guard value("state") == expectedState else {
            throw LitmusError.oauth("state 不匹配")
        }
        guard let code = value("code"), !code.isEmpty else {
            throw LitmusError.oauth("回调里没有授权码")
        }
        return code
    }

    static func exchangeCode(
        _ code: String, verifier: String, metadata: AuthServerMetadata,
        clientID: String, clientSecret: String, resource: URL, session: URLSession = .shared
    ) async throws -> TokenResponse {
        try await tokenRequest(endpoint: metadata.tokenEndpoint, form: [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI,
            "code_verifier": verifier,
            "client_id": clientID,
            "client_secret": clientSecret,
            "resource": resource.absoluteString,
        ], session: session)
    }

    static func refresh(
        _ refreshToken: String, tokenEndpoint: URL, clientID: String, clientSecret: String,
        session: URLSession = .shared
    ) async throws -> TokenResponse {
        try await tokenRequest(endpoint: tokenEndpoint, form: [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": clientID,
            "client_secret": clientSecret,
        ], session: session)
    }

    static func formEncode(_ form: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = form.keys.sorted().map { key in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = form[key]?.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
            return "\(k)=\(v)"
        }.joined(separator: "&")
        return Data(body.utf8)
    }

    private static func tokenRequest(endpoint: URL, form: [String: String], session: URLSession) async throws -> TokenResponse {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = formEncode(form)
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw LitmusError.invalidResponse("不是 HTTP 响应")
        }
        guard http.statusCode == 200 else {
            let body = try? JSONDecoder().decode(OAuthErrorBody.self, from: data)
            throw OAuthTokenError(status: http.statusCode, code: body?.error ?? "http_\(http.statusCode)", detail: body?.errorDescription)
        }
        do {
            return try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw LitmusError.invalidResponse("令牌响应无效")
        }
    }
}
