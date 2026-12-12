import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Supplies OAuth access tokens to the MCP client.
protocol AccessTokenProvider: Sendable {
    /// A valid access token, refreshed ahead of expiry when needed.
    func accessToken() async throws -> String
    /// Called after the server rejected `rejected` with 401: returns a fresh token
    /// or throws `LitmusError.signedOut`.
    func refreshAfterUnauthorized(rejected: String) async throws -> String
}

/// Minimal MCP client over Streamable HTTP (JSON-RPC 2.0, POST to the MCP endpoint).
///
/// - `initialize` + `notifications/initialized` run lazily before the first call.
/// - Responses may be `application/json` or `text/event-stream`.
/// - `Mcp-Session-Id` is kept and sent back; when the server no longer knows the
///   session (400 / 404), the client re-initializes once and retries.
/// - A 401 triggers one token refresh and one retry.
/// - Only `structuredContent` of tool results is read, never the text content.
actor MCPClient {
    static let protocolVersion = "2025-06-18"

    private let endpoint: URL
    private let tokens: any AccessTokenProvider
    private let session: URLSession
    private let clientVersion: String

    private var sessionID: String?
    private var negotiatedVersion: String?
    private var initTask: Task<Void, any Error>?
    private var nextID = 1

    init(endpoint: URL, tokens: any AccessTokenProvider, session: URLSession = .shared, clientVersion: String = "dev") {
        self.endpoint = endpoint
        self.tokens = tokens
        self.session = session
        self.clientVersion = clientVersion
    }

    /// Calls a tool and decodes its `structuredContent` as `T`.
    /// A result with `isError` throws `LitmusError.tool(code:message:)`.
    func callTool<T: Decodable & Sendable>(_ name: String, arguments: [String: JSONValue] = [:], as type: T.Type = T.self) async throws -> T {
        let params = ToolCallParams(name: name, arguments: arguments)
        let result: JSONValue
        do {
            try await ensureInitialized()
            result = try await request(method: "tools/call", params: params)
        } catch MCPTransportError.sessionExpired {
            resetSession()
            do {
                try await ensureInitialized()
                result = try await request(method: "tools/call", params: params)
            } catch MCPTransportError.sessionExpired {
                throw LitmusError.invalidResponse("MCP 会话无法建立")
            }
        }
        return try Self.decodeToolResult(result, as: T.self)
    }

    /// Decodes a `tools/call` result: structuredContent as `T`, or the error payload.
    static func decodeToolResult<T: Decodable>(_ result: JSONValue, as type: T.Type) throws -> T {
        guard let structured = result["structuredContent"] else {
            throw LitmusError.invalidResponse("工具结果缺少 structuredContent")
        }
        if case .bool(true) = result["isError"] ?? .bool(false) {
            if let payload = try? structured.decode(ToolErrorPayload.self) {
                throw LitmusError.tool(code: payload.code, message: payload.message)
            }
            throw LitmusError.invalidResponse("无法解析错误信息")
        }
        do {
            return try structured.decode(T.self)
        } catch {
            throw LitmusError.invalidResponse(String(describing: error))
        }
    }

    // MARK: - Session

    private func resetSession() {
        sessionID = nil
        negotiatedVersion = nil
        initTask = nil
    }

    private func ensureInitialized() async throws {
        if let initTask {
            return try await initTask.value
        }
        let task = Task { try await self.initialize() }
        initTask = task
        do {
            try await task.value
        } catch {
            initTask = nil
            throw error
        }
    }

    private func initialize() async throws {
        let params = InitializeParams(
            protocolVersion: Self.protocolVersion,
            capabilities: [:],
            clientInfo: .init(name: "Litmus-iOS", version: clientVersion)
        )
        let result = try await request(method: "initialize", params: params)
        negotiatedVersion = result["protocolVersion"]?.stringValue ?? Self.protocolVersion
        try await notify(method: "notifications/initialized")
    }

    // MARK: - Transport

    private func request<P: Encodable & Sendable>(method: String, params: P) async throws -> JSONValue {
        let id = nextID
        nextID += 1
        let body = try JSONEncoder().encode(RPCRequest(id: id, method: method, params: params))
        let (data, response) = try await send(body, isInitialize: method == "initialize")
        let message = try Self.extractResponse(data: data, contentType: response.value(forHTTPHeaderField: "Content-Type"), id: id)
        if let error = message.error {
            throw LitmusError.invalidResponse("JSON-RPC \(error.code): \(error.message)")
        }
        guard let result = message.result else {
            throw LitmusError.invalidResponse("JSON-RPC 响应缺少 result")
        }
        return result
    }

    private func notify(method: String) async throws {
        let body = try JSONEncoder().encode(RPCRequest<[String: JSONValue]>(id: nil, method: method, params: [:]))
        _ = try await send(body, isInitialize: false)
    }

    private func send(_ body: Data, isInitialize: Bool) async throws -> (Data, HTTPURLResponse) {
        var token = try await tokens.accessToken()
        var (data, response) = try await post(body, token: token)
        if response.statusCode == 401 {
            token = try await tokens.refreshAfterUnauthorized(rejected: token)
            (data, response) = try await post(body, token: token)
            if response.statusCode == 401 {
                throw LitmusError.signedOut
            }
        }
        if isInitialize, let sid = response.value(forHTTPHeaderField: "Mcp-Session-Id"), !sid.isEmpty {
            sessionID = sid
        }
        switch response.statusCode {
        case 200 ..< 300:
            return (data, response)
        case 400 where sessionID != nil && !isInitialize,
             404 where sessionID != nil && !isInitialize:
            throw MCPTransportError.sessionExpired
        default:
            throw LitmusError.http(status: response.statusCode, body: String(decoding: data.prefix(500), as: UTF8.self))
        }
    }

    private func post(_ body: Data, token: String) async throws -> (Data, HTTPURLResponse) {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.httpBody = body
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let sessionID {
            req.setValue(sessionID, forHTTPHeaderField: "Mcp-Session-Id")
        }
        if let negotiatedVersion {
            req.setValue(negotiatedVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw LitmusError.invalidResponse("不是 HTTP 响应")
        }
        return (data, http)
    }

    /// Finds the JSON-RPC response with `id` in a JSON or SSE body.
    static func extractResponse(data: Data, contentType: String?, id: Int) throws -> RPCResponse {
        let decoder = JSONDecoder()
        if contentType?.lowercased().contains("text/event-stream") == true {
            for payload in sseDataPayloads(String(decoding: data, as: UTF8.self)) {
                if let message = try? decoder.decode(RPCResponse.self, from: Data(payload.utf8)), message.id == id {
                    return message
                }
            }
            throw LitmusError.invalidResponse("事件流中没有 id 为 \(id) 的响应")
        }
        do {
            return try decoder.decode(RPCResponse.self, from: data)
        } catch {
            throw LitmusError.invalidResponse(String(describing: error))
        }
    }

    /// The `data:` payload of each event in a text/event-stream body.
    static func sseDataPayloads(_ text: String) -> [String] {
        var payloads: [String] = []
        var current: [String] = []
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
        for line in lines {
            if line.isEmpty {
                if !current.isEmpty {
                    payloads.append(current.joined(separator: "\n"))
                    current = []
                }
            } else if line.hasPrefix("data:") {
                var value = line.dropFirst(5)
                if value.hasPrefix(" ") { value = value.dropFirst() }
                current.append(String(value))
            }
        }
        if !current.isEmpty {
            payloads.append(current.joined(separator: "\n"))
        }
        return payloads
    }
}

enum MCPTransportError: Error {
    case sessionExpired
}

// MARK: - Wire types

struct RPCRequest<P: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let id: Int?
    let method: String
    let params: P
}

struct RPCResponse: Decodable, Sendable {
    struct RPCError: Decodable, Sendable {
        let code: Int
        let message: String
    }

    let id: Int?
    let result: JSONValue?
    let error: RPCError?
}

struct ToolCallParams: Encodable, Sendable {
    let name: String
    let arguments: [String: JSONValue]
}

struct InitializeParams: Encodable, Sendable {
    struct ClientInfo: Encodable, Sendable {
        let name: String
        let version: String
    }

    let protocolVersion: String
    let capabilities: [String: JSONValue]
    let clientInfo: ClientInfo
}
