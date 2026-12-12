import Foundation

/// Display helpers shared by the views (kept out of the UI layer so they can be tested).
enum Formatting {
    /// Human label for an event actor / updated_by value:
    /// `main:iOS` → 我（iOS）, `main:claude.ai` → 主线程（claude.ai）,
    /// `thread:<id>` → 线程「name」, `project:<name>` → 项目 token（name）.
    static func actor(_ actor: String, threadNames: [String: String] = [:]) -> String {
        if actor.isEmpty { return "—" }
        if actor == "main" { return "主线程" }
        if actor.hasPrefix("main:") {
            let client = String(actor.dropFirst(5))
            if client.caseInsensitiveCompare("iOS") == .orderedSame { return "我（iOS）" }
            return "主线程（\(client)）"
        }
        if actor.hasPrefix("thread:") {
            let id = String(actor.dropFirst(7))
            if let name = threadNames[id], !name.isEmpty { return "线程「\(name)」" }
            return "线程 \(id)"
        }
        if actor.hasPrefix("project:") { return "项目 token（\(actor.dropFirst(8))）" }
        return actor
    }

    /// Short Chinese relative time: 刚刚 / 5 分钟前 / 3 小时前 / 2 天前, older → date.
    static func relative(_ date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(Int(seconds / 60)) 分钟前" }
        if seconds < 86400 { return "\(Int(seconds / 3600)) 小时前" }
        if seconds < 86400 * 30 { return "\(Int(seconds / 86400)) 天前" }
        return absolute(date)
    }

    static func absolute(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }

    static func statusLabel(_ status: ThreadStatus) -> String {
        switch status {
        case .active: return "进行中"
        case .blocked: return "受阻"
        case .done: return "已完成"
        case .unknown: return "未知"
        }
    }

    static func stateLabel(_ state: TodoState) -> String {
        switch state {
        case .todo: return "待办"
        case .doing: return "进行中"
        case .done: return "完成"
        case .unknown: return "未知"
        }
    }

    static func actionLabel(_ action: String) -> String {
        let labels: [String: String] = [
            "create_project": "新建项目",
            "rotate_project_token": "轮换项目 token",
            "update_project_info": "修改项目",
            "open_thread": "新建线程",
            "rename_thread": "重命名",
            "hide_thread": "隐藏",
            "unhide_thread": "取消隐藏",
            "hide_self": "隐藏",
            "set_current": "更新当前",
            "set_status": "改状态",
            "add_todo": "加待办",
            "update_todo": "改待办",
            "remove_todo": "删待办",
        ]
        return labels[action] ?? action
    }

    /// Validates a non-empty single-line input.
    static func requireText(_ text: String, field: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LitmusError.invalidInput("\(field)不能为空") }
        return trimmed
    }
}
