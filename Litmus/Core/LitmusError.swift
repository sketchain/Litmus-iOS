import Foundation

/// Errors surfaced to the UI. Messages are Chinese; server messages are shown as-is
/// (they are bilingual).
enum LitmusError: Error, Equatable, Sendable, LocalizedError {
    /// A tool returned `isError` with `{code, message}` in structuredContent.
    /// `code` is forbidden / not_found / invalid_argument / conflict (or internal).
    case tool(code: String, message: String)
    /// The session ended: refresh failed or credentials were removed. Back to login.
    case signedOut
    /// Unexpected HTTP status.
    case http(status: Int, body: String)
    /// The server answered something that is not valid MCP / JSON-RPC.
    case invalidResponse(String)
    /// OAuth failure (discovery, authorization or token endpoint).
    case oauth(String)
    /// Input validation on the device.
    case invalidInput(String)

    var errorDescription: String? {
        switch self {
        case .tool(let code, let message):
            return "\(Self.title(forCode: code))：\(message)"
        case .signedOut:
            return "登录已失效，请重新登录"
        case .http(let status, let body):
            let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "服务器返回 HTTP \(status)" : "服务器返回 HTTP \(status)：\(trimmed)"
        case .invalidResponse(let detail):
            return "无法解析服务器响应：\(detail)"
        case .oauth(let detail):
            return "登录失败：\(detail)"
        case .invalidInput(let detail):
            return detail
        }
    }

    static func title(forCode code: String) -> String {
        switch code {
        case "forbidden": return "没有权限"
        case "not_found": return "不存在"
        case "invalid_argument": return "参数无效"
        case "conflict": return "冲突"
        default: return "服务器错误"
        }
    }
}
