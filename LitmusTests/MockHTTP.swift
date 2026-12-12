import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import Litmus

/// A URLProtocol that answers from per-host handlers, so parallel tests don't collide:
/// each test registers its own unique host.
final class MockURLProtocol: URLProtocol {
    typealias Handler = @Sendable (URLRequest, Data) throws -> (Int, [String: String], Data)

    private static let lock = NSLock()
    nonisolated(unsafe) private static var handlers: [String: Handler] = [:]

    static func register(host: String, _ handler: @escaping Handler) {
        lock.lock(); defer { lock.unlock() }
        handlers[host] = handler
    }

    private static func handler(for host: String) -> Handler? {
        lock.lock(); defer { lock.unlock() }
        return handlers[host]
    }

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host, let handler = Self.handler(for: host) else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        do {
            let (status, headers, data) = try handler(request, Self.body(of: request))
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n <= 0 { break }
            data.append(buffer, count: n)
        }
        return data
    }
}

/// Thread-safe recorder for assertions inside handlers.
final class Recorder<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [T] = []

    func append(_ item: T) {
        lock.lock(); defer { lock.unlock() }
        items.append(item)
    }

    var all: [T] {
        lock.lock(); defer { lock.unlock() }
        return items
    }
}

/// Token provider with a fixed token sequence for refresh.
actor StubTokens: AccessTokenProvider {
    private var token: String
    private var nextTokens: [String]
    private(set) var refreshCount = 0

    init(_ token: String, next: [String] = []) {
        self.token = token
        self.nextTokens = next
    }

    func accessToken() async throws -> String { token }

    func refreshAfterUnauthorized(rejected: String) async throws -> String {
        refreshCount += 1
        guard !nextTokens.isEmpty else { throw LitmusError.signedOut }
        token = nextTokens.removeFirst()
        return token
    }
}

final class MemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Credentials?

    init(_ credentials: Credentials? = nil) { stored = credentials }

    func load() throws -> Credentials? {
        lock.lock(); defer { lock.unlock() }
        return stored
    }

    func save(_ credentials: Credentials) throws {
        lock.lock(); defer { lock.unlock() }
        stored = credentials
    }

    func clear() throws {
        lock.lock(); defer { lock.unlock() }
        stored = nil
    }
}

/// Parses a JSON-RPC request body.
func rpc(_ body: Data) -> (id: Int?, method: String, params: JSONValue?) {
    let value = (try? JSONDecoder().decode(JSONValue.self, from: body)) ?? .null
    var id: Int?
    if case .int(let i) = value["id"] ?? .null { id = Int(i) }
    return (id, value["method"]?.stringValue ?? "", value["params"])
}

func rpcResult(id: Int?, _ resultJSON: String) -> Data {
    Data(#"{"jsonrpc":"2.0","id":\#(id ?? 0),"result":\#(resultJSON)}"#.utf8)
}

let initializeResult = #"{"protocolVersion":"2025-06-18","capabilities":{"tools":{}},"serverInfo":{"name":"litmus","version":"0.1.0"}}"#
