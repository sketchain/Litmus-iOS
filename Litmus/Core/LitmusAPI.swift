import Foundation

/// Calls a tool and decodes structuredContent. Implemented by `MCPClient`; tests and
/// previews can substitute their own.
protocol ToolCaller: Sendable {
    func callTool<T: Decodable & Sendable>(_ name: String, arguments: [String: JSONValue], as type: T.Type) async throws -> T
}

extension MCPClient: ToolCaller {}

struct ThreadsResult: Decodable, Sendable {
    var threads: [ThreadItem]
}

/// Typed wrappers over the Litmus MCP tools the app uses (main identity).
struct LitmusAPI: Sendable {
    let caller: any ToolCaller

    // MARK: Reads

    func projects() async throws -> [ProjectSummary] {
        let result = try await caller.callTool("project_overview", arguments: [:], as: OverviewResult.self)
        return result.projects ?? []
    }

    func project(_ id: String, includeHidden: Bool) async throws -> ProjectDetail {
        let result = try await caller.callTool("project_overview", arguments: [
            "project": .string(id),
            "include_hidden": .bool(includeHidden),
        ], as: OverviewResult.self)
        guard let project = result.project else {
            throw LitmusError.invalidResponse("缺少 project 字段")
        }
        return project
    }

    func thread(_ id: String) async throws -> ThreadDetail {
        try await caller.callTool("get_thread", arguments: ["thread_id": .string(id)], as: ThreadDetailResult.self).thread
    }

    // MARK: Project writes

    /// Updates the given project fields; nil fields are left unchanged.
    func updateProject(
        _ id: String, name: String? = nil, description: String? = nil,
        goal: String? = nil, direction: String? = nil, decisions: String? = nil
    ) async throws -> Project {
        var args: [String: JSONValue] = ["project": .string(id)]
        if let name { args["name"] = .string(name) }
        if let description { args["description"] = .string(description) }
        if let goal { args["goal"] = .string(goal) }
        if let direction { args["direction"] = .string(direction) }
        if let decisions { args["decisions"] = .string(decisions) }
        return try await caller.callTool("update_project_info", arguments: args, as: ProjectResult.self).project
    }

    // MARK: Thread writes

    func renameThread(_ id: String, to name: String) async throws -> ThreadItem {
        try await threadCall("rename_thread", id, ["name": .string(name)])
    }

    func setCurrent(_ id: String, _ text: String) async throws -> ThreadItem {
        try await threadCall("set_current", id, ["text": .string(text)])
    }

    func setStatus(_ id: String, _ status: ThreadStatus) async throws -> ThreadItem {
        try await threadCall("set_status", id, ["status": .string(status.rawValue)])
    }

    func setHidden(_ id: String, _ hidden: Bool) async throws -> ThreadItem {
        try await threadCall(hidden ? "hide_thread" : "unhide_thread", id, [:])
    }

    // MARK: Todo writes

    func addTodo(thread: String, text: String) async throws -> TodoResult {
        try await caller.callTool("add_todo", arguments: [
            "thread_id": .string(thread), "text": .string(text),
        ], as: TodoResult.self)
    }

    func updateTodo(thread: String, todo: String, text: String? = nil, state: TodoState? = nil) async throws -> TodoResult {
        var args: [String: JSONValue] = ["thread_id": .string(thread), "todo_id": .string(todo)]
        if let text { args["text"] = .string(text) }
        if let state { args["state"] = .string(state.rawValue) }
        return try await caller.callTool("update_todo", arguments: args, as: TodoResult.self)
    }

    func removeTodo(thread: String, todo: String) async throws -> TodoResult {
        try await caller.callTool("remove_todo", arguments: [
            "thread_id": .string(thread), "todo_id": .string(todo),
        ], as: TodoResult.self)
    }

    private func threadCall(_ tool: String, _ id: String, _ extra: [String: JSONValue]) async throws -> ThreadItem {
        var args = extra
        args["thread_id"] = .string(id)
        return try await caller.callTool(tool, arguments: args, as: ThreadResult.self).thread
    }
}
