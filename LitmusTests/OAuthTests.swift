import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import Litmus

struct OAuthTests {
    @Test(arguments: [
        ("mcp.icmp.day/status", "https://mcp.icmp.day/status"),
        ("https://mcp.icmp.day/status/", "https://mcp.icmp.day/status"),
        ("https://mcp.icmp.day/status/mcp", "https://mcp.icmp.day/status"),
        ("  https://mcp.icmp.day/status/mcp/  ", "https://mcp.icmp.day/status"),
        ("https://mcp.icmp.day", "https://mcp.icmp.day"),
        ("http://127.0.0.1:8420", "http://127.0.0.1:8420"),
        ("HTTPS://Example.com/a/b?x=1#y", "https://Example.com/a/b"),
    ])
    func normalizeServerURL(_ input: String, _ expected: String) throws {
        #expect(try OAuthClient.normalizeServerURL(input).absoluteString == expected)
    }

    @Test(arguments: ["", "   ", "ftp://example.com", "https://"])
    func normalizeServerURL_rejectsInvalid(_ input: String) {
        #expect(throws: LitmusError.self) { try OAuthClient.normalizeServerURL(input) }
    }

    @Test func mcpEndpoint_keepsSubpath() throws {
        let base = try OAuthClient.normalizeServerURL("https://mcp.icmp.day/status")
        #expect(OAuthClient.mcpEndpoint(for: base).absoluteString == "https://mcp.icmp.day/status/mcp")
    }

    @Test func discoveryCandidates_subpath() throws {
        let base = try OAuthClient.normalizeServerURL("https://mcp.icmp.day/status")
        #expect(OAuthClient.discoveryCandidates(for: base).map(\.absoluteString) == [
            "https://mcp.icmp.day/status/.well-known/oauth-authorization-server",
            "https://mcp.icmp.day/.well-known/oauth-authorization-server/status",
            "https://mcp.icmp.day/status/.well-known/openid-configuration",
            "https://mcp.icmp.day/.well-known/openid-configuration/status",
        ])
    }

    @Test func discoveryCandidates_root() throws {
        let base = try OAuthClient.normalizeServerURL("http://127.0.0.1:8420")
        #expect(OAuthClient.discoveryCandidates(for: base).map(\.absoluteString) == [
            "http://127.0.0.1:8420/.well-known/oauth-authorization-server",
            "http://127.0.0.1:8420/.well-known/openid-configuration",
        ])
    }

    @Test func discover_fallsBackToPathInsertedURL() async throws {
        let host = "discover.test"
        let paths = Recorder<String>()
        MockURLProtocol.register(host: host) { req, _ in
            let path = req.url?.path ?? ""
            paths.append(path)
            if path == "/.well-known/oauth-authorization-server/status" {
                return (200, ["Content-Type": "application/json"], Data(Fixtures.discovery.utf8))
            }
            return (404, [:], Data())
        }
        let meta = try await OAuthClient.discover(base: URL(string: "https://\(host)/status")!, session: MockURLProtocol.session())
        #expect(meta.tokenEndpoint.path == "/status/token")
        #expect(meta.authorizationEndpoint.path == "/status/authorize")
        #expect(paths.all == ["/status/.well-known/oauth-authorization-server", "/.well-known/oauth-authorization-server/status"])
    }

    @Test func authorizeURL_containsPKCEParameters() throws {
        let meta = try JSONDecoder().decode(AuthServerMetadata.self, from: Data(Fixtures.discovery.utf8))
        let url = try #require(OAuthClient.authorizeURL(
            metadata: meta, clientID: "litmus-ios", challenge: "CH", state: "ST",
            resource: URL(string: "http://127.0.0.1:8431/status/mcp")!
        ))
        let items = Dictionary(uniqueKeysWithValues: (URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(url.path == "/status/authorize")
        #expect(items["response_type"] == "code")
        #expect(items["client_id"] == "litmus-ios")
        #expect(items["redirect_uri"] == "litmus://oauth/callback")
        #expect(items["code_challenge"] == "CH")
        #expect(items["code_challenge_method"] == "S256")
        #expect(items["state"] == "ST")
    }

    @Test func callback_extractsCodeAndChecksState() throws {
        let ok = URL(string: "litmus://oauth/callback?code=abc&state=s1")!
        #expect(try OAuthClient.code(fromCallback: ok, expectedState: "s1") == "abc")
        #expect(throws: LitmusError.self) { try OAuthClient.code(fromCallback: ok, expectedState: "other") }
        let denied = URL(string: "litmus://oauth/callback?error=access_denied&state=s1")!
        #expect(throws: LitmusError.oauth("access_denied")) { try OAuthClient.code(fromCallback: denied, expectedState: "s1") }
    }

    @Test func formEncode_escapesReservedCharacters() {
        let body = String(decoding: OAuthClient.formEncode(["b": "a+b=c&d", "a": "litmus://oauth/callback"]), as: UTF8.self)
        #expect(body == "a=litmus%3A%2F%2Foauth%2Fcallback&b=a%2Bb%3Dc%26d")
    }

    @Test func exchangeCode_postsFormAndParsesTokens() async throws {
        let host = "token.test"
        let bodies = Recorder<String>()
        MockURLProtocol.register(host: host) { req, body in
            bodies.append(String(decoding: body, as: UTF8.self))
            #expect(req.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
            return (200, ["Content-Type": "application/json"], Data(#"{"access_token":"A","token_type":"Bearer","expires_in":3600,"refresh_token":"R","scope":""}"#.utf8))
        }
        let meta = AuthServerMetadata(issuer: nil, authorizationEndpoint: URL(string: "https://\(host)/authorize")!, tokenEndpoint: URL(string: "https://\(host)/token")!)
        let tokens = try await OAuthClient.exchangeCode(
            "C", verifier: "V", metadata: meta, clientID: "litmus-ios", clientSecret: "S",
            resource: URL(string: "https://\(host)/mcp")!, session: MockURLProtocol.session()
        )
        #expect(tokens.accessToken == "A")
        #expect(tokens.refreshToken == "R")
        let body = try #require(bodies.all.first)
        for part in ["grant_type=authorization_code", "code=C", "code_verifier=V", "client_id=litmus-ios", "client_secret=S"] {
            #expect(body.contains(part))
        }
    }

    @Test func tokenError_isParsed() async throws {
        let host = "tokenerr.test"
        MockURLProtocol.register(host: host) { _, _ in
            (400, ["Content-Type": "application/json"], Data(#"{"error":"invalid_grant","error_description":"expired"}"#.utf8))
        }
        await #expect(throws: OAuthTokenError(status: 400, code: "invalid_grant", detail: "expired")) {
            _ = try await OAuthClient.refresh("R", tokenEndpoint: URL(string: "https://\(host)/token")!, clientID: "c", clientSecret: "s", session: MockURLProtocol.session())
        }
    }
}
