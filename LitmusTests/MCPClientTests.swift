import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import Litmus

struct MCPClientTests {
    private func makeClient(host: String, tokens: any AccessTokenProvider = StubTokens("at1")) -> MCPClient {
        MCPClient(endpoint: URL(string: "https://\(host)/status/mcp")!, tokens: tokens, session: MockURLProtocol.session())
    }

    /// A server that issues session "s1" on initialize and answers tools/call with `toolResult`.
    private func standardServer(host: String, toolResult: String, seen: Recorder<URLRequest>? = nil, methods: Recorder<String>? = nil) {
        MockURLProtocol.register(host: host) { req, body in
            seen?.append(req)
            let call = rpc(body)
            methods?.append(call.method)
            switch call.method {
            case "initialize":
                return (200, ["Content-Type": "application/json", "Mcp-Session-Id": "s1"], rpcResult(id: call.id, initializeResult))
            case "notifications/initialized":
                return (202, [:], Data())
            default:
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, toolResult))
            }
        }
    }

    @Test func callTool_initializesOnceAndSendsSessionHeaders() async throws {
        let host = "init.test"
        let seen = Recorder<URLRequest>()
        let methods = Recorder<String>()
        standardServer(host: host, toolResult: Fixtures.listThreads, seen: seen, methods: methods)
        let client = makeClient(host: host)

        _ = try await client.callTool("list_threads", arguments: [:], as: ThreadsResult.self)
        _ = try await client.callTool("list_threads", arguments: [:], as: ThreadsResult.self)

        #expect(methods.all == ["initialize", "notifications/initialized", "tools/call", "tools/call"])
        let requests = seen.all
        #expect(requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "Bearer at1" })
        #expect(requests.allSatisfy { $0.value(forHTTPHeaderField: "Accept")?.contains("text/event-stream") == true })
        #expect(requests[0].value(forHTTPHeaderField: "Mcp-Session-Id") == nil)
        #expect(requests[1...].allSatisfy { $0.value(forHTTPHeaderField: "Mcp-Session-Id") == "s1" })
        #expect(requests[1...].allSatisfy { $0.value(forHTTPHeaderField: "MCP-Protocol-Version") == "2025-06-18" })
        #expect(requests.allSatisfy { $0.url?.path == "/status/mcp" })
    }

    @Test func callTool_sendsNameAndArguments() async throws {
        let host = "args.test"
        let params = Recorder<JSONValue>()
        MockURLProtocol.register(host: host) { _, body in
            let call = rpc(body)
            switch call.method {
            case "initialize":
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, initializeResult))
            case "notifications/initialized":
                return (202, [:], Data())
            default:
                if let p = call.params { params.append(p) }
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, Fixtures.setStatus))
            }
        }
        let api = LitmusAPI(caller: makeClient(host: host))
        let thread = try await api.setStatus("thr_1", .blocked)

        #expect(thread.updatedByUser)
        let p = try #require(params.all.first)
        #expect(p["name"]?.stringValue == "set_status")
        #expect(p["arguments"]?["thread_id"]?.stringValue == "thr_1")
        #expect(p["arguments"]?["status"]?.stringValue == "blocked")
    }

    @Test func toolError_throwsCodeAndMessage() async throws {
        let host = "toolerr.test"
        standardServer(host: host, toolResult: Fixtures.errorConflict)
        let api = LitmusAPI(caller: makeClient(host: host))
        await #expect(throws: LitmusError.tool(code: "conflict", message: "项目名已存在 / project name already exists: litmus")) {
            _ = try await api.updateProject("prj_1", name: "litmus")
        }
    }

    @Test func sseResponse_isParsed() async throws {
        let host = "sse.test"
        MockURLProtocol.register(host: host) { _, body in
            let call = rpc(body)
            switch call.method {
            case "initialize":
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, initializeResult))
            case "notifications/initialized":
                return (202, [:], Data())
            default:
                let note = #"{"jsonrpc":"2.0","method":"notifications/message","params":{}}"#
                // SSE data lines carry compact JSON (no raw newlines).
                let value = try JSONDecoder().decode(JSONValue.self, from: rpcResult(id: call.id, Fixtures.setCurrent))
                let result = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
                let stream = "event: message\ndata: \(note)\n\nevent: message\ndata: \(result)\n\n"
                return (200, ["Content-Type": "text/event-stream"], Data(stream.utf8))
            }
        }
        let thread = try await LitmusAPI(caller: makeClient(host: host)).setCurrent("thr_1", "x")
        #expect(thread.id.hasPrefix("thr_"))
    }

    @Test func unauthorized_refreshesOnceAndRetries() async throws {
        let host = "refresh.test"
        let auths = Recorder<String>()
        MockURLProtocol.register(host: host) { req, body in
            let auth = req.value(forHTTPHeaderField: "Authorization") ?? ""
            auths.append(auth)
            guard auth == "Bearer at2" else {
                return (401, ["WWW-Authenticate": "Bearer"], Data(#"{"error":"invalid_token"}"#.utf8))
            }
            let call = rpc(body)
            switch call.method {
            case "initialize":
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, initializeResult))
            case "notifications/initialized":
                return (202, [:], Data())
            default:
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, Fixtures.listThreads))
            }
        }
        let tokens = StubTokens("at1", next: ["at2"])
        _ = try await makeClient(host: host, tokens: tokens).callTool("list_threads", arguments: [:], as: ThreadsResult.self)
        #expect(await tokens.refreshCount == 1)
        #expect(auths.all.first == "Bearer at1")
    }

    @Test func unauthorizedAfterRefresh_signsOut() async throws {
        let host = "signedout.test"
        MockURLProtocol.register(host: host) { _, _ in (401, [:], Data()) }
        let client = makeClient(host: host, tokens: StubTokens("at1", next: ["at2"]))
        await #expect(throws: LitmusError.signedOut) {
            _ = try await client.callTool("list_threads", arguments: [:], as: ThreadsResult.self)
        }
    }

    @Test func expiredSession_reinitializesAndRetries() async throws {
        let host = "session.test"
        let methods = Recorder<String>()
        let sessions = Recorder<String>()
        MockURLProtocol.register(host: host) { req, body in
            let call = rpc(body)
            methods.append(call.method)
            let sid = req.value(forHTTPHeaderField: "Mcp-Session-Id") ?? ""
            switch call.method {
            case "initialize":
                let next = sessions.all.isEmpty ? "old" : "new"
                sessions.append(next)
                return (200, ["Content-Type": "application/json", "Mcp-Session-Id": next], rpcResult(id: call.id, initializeResult))
            case "notifications/initialized":
                return (202, [:], Data())
            default:
                if sid == "old" { return (404, [:], Data("session not found".utf8)) }
                return (200, ["Content-Type": "application/json"], rpcResult(id: call.id, Fixtures.listThreads))
            }
        }
        _ = try await makeClient(host: host).callTool("list_threads", arguments: [:], as: ThreadsResult.self)
        #expect(methods.all == ["initialize", "notifications/initialized", "tools/call", "initialize", "notifications/initialized", "tools/call"])
    }

    @Test func serverError_isHTTPError() async throws {
        let host = "500.test"
        MockURLProtocol.register(host: host) { _, _ in (500, [:], Data("boom".utf8)) }
        await #expect(throws: LitmusError.http(status: 500, body: "boom")) {
            _ = try await makeClient(host: host).callTool("list_threads", arguments: [:], as: ThreadsResult.self)
        }
    }

    @Test func ssePayloads_handleMultilineAndCRLF() {
        let text = "id: 1\r\ndata: {\"a\":\r\ndata: 1}\r\n\r\n: comment\n\ndata:{\"b\":2}\n"
        #expect(MCPClient.sseDataPayloads(text) == ["{\"a\":\n1}", "{\"b\":2}"])
    }
}
