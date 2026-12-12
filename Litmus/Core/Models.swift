import Foundation

// Models mirror the server's `structuredContent` (see the tools' outputSchema in
// sketchain/Litmus). Keys are decoded from snake_case; dates are RFC 3339.

enum ThreadStatus: String, Codable, Sendable, CaseIterable, Hashable {
    case active, blocked, done
    case unknown

    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = ThreadStatus(rawValue: raw) ?? .unknown
    }

    static var editable: [ThreadStatus] { [.active, .blocked, .done] }
}

enum TodoState: String, Codable, Sendable, CaseIterable, Hashable {
    case todo, doing, done
    case unknown

    init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = TodoState(rawValue: raw) ?? .unknown
    }

    static var editable: [TodoState] { [.todo, .doing, .done] }
}

struct ThreadCounts: Decodable, Sendable, Hashable {
    var visible: Int
    var active: Int
    var blocked: Int
    var done: Int
    var hidden: Int
}

/// One row of the project list (`project_overview` without project).
struct ProjectSummary: Decodable, Sendable, Hashable, Identifiable {
    var id: String
    var name: String
    var description: String
    var threadCounts: ThreadCounts
    var todosDone: Int
    var todosTotal: Int
    var createdAt: Date
    /// Latest change to the project's own fields.
    var updatedAt: Date
    var updatedBy: String
    var updatedByUser: Bool
    /// Latest change to the project or any of its threads.
    var lastUpdatedAt: Date
    var lastUpdatedBy: String
    var lastUpdatedByUser: Bool
}

/// A project's own fields (write results).
struct Project: Decodable, Sendable, Hashable, Identifiable {
    var id: String
    var name: String
    var description: String
    var goal: String
    var direction: String
    var decisions: String
    var createdAt: Date
    var updatedAt: Date
    var updatedBy: String
    var updatedByUser: Bool
}

/// `project_overview` with project.
struct ProjectDetail: Decodable, Sendable, Hashable {
    var summary: ProjectSummary
    var goal: String
    var direction: String
    var decisions: String
    var includeHidden: Bool
    var threads: [ThreadItem]

    private enum CodingKeys: String, CodingKey {
        case goal, direction, decisions, includeHidden, threads
    }

    init(from decoder: any Decoder) throws {
        summary = try ProjectSummary(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        goal = try c.decode(String.self, forKey: .goal)
        direction = try c.decode(String.self, forKey: .direction)
        decisions = try c.decode(String.self, forKey: .decisions)
        includeHidden = try c.decode(Bool.self, forKey: .includeHidden)
        threads = try c.decode([ThreadItem].self, forKey: .threads)
    }

    /// Applies a project returned by a write.
    mutating func apply(_ p: Project) {
        summary.name = p.name
        summary.description = p.description
        summary.updatedAt = p.updatedAt
        summary.updatedBy = p.updatedBy
        summary.updatedByUser = p.updatedByUser
        goal = p.goal
        direction = p.direction
        decisions = p.decisions
    }
}

/// A thread with its todo counts. (Not named `Thread` to avoid Foundation.Thread.)
struct ThreadItem: Decodable, Sendable, Hashable, Identifiable {
    var id: String
    var projectId: String
    var projectName: String
    var name: String
    var current: String
    var status: ThreadStatus
    var hidden: Bool
    var todosDone: Int
    var todosTotal: Int
    var createdAt: Date
    var updatedAt: Date
    var updatedBy: String
    var updatedByUser: Bool
}

struct Todo: Decodable, Sendable, Hashable, Identifiable {
    var id: String
    var threadId: String
    var text: String
    var state: TodoState
    var position: Int
    var createdAt: Date
    var updatedAt: Date
}

struct ChangeEvent: Decodable, Sendable, Hashable, Identifiable {
    var id: Int64
    var projectId: String
    var threadId: String
    var actor: String
    var actorIsUser: Bool
    var action: String
    var before: String
    var after: String
    var createdAt: Date
}

/// `get_thread`: a thread with all todos and recent events (newest first).
struct ThreadDetail: Decodable, Sendable, Hashable {
    var thread: ThreadItem
    var todos: [Todo]
    var events: [ChangeEvent]

    private enum CodingKeys: String, CodingKey { case todos, events }

    init(from decoder: any Decoder) throws {
        thread = try ThreadItem(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        todos = try c.decode([Todo].self, forKey: .todos)
        events = try c.decode([ChangeEvent].self, forKey: .events)
    }
}

// MARK: - Tool results

struct OverviewResult: Decodable, Sendable {
    var scope: String
    var projects: [ProjectSummary]?
    var project: ProjectDetail?
}

struct ProjectResult: Decodable, Sendable {
    var project: Project
}

struct ThreadDetailResult: Decodable, Sendable {
    var thread: ThreadDetail
}

struct ThreadResult: Decodable, Sendable {
    var thread: ThreadItem
}

struct TodoResult: Decodable, Sendable {
    var todo: Todo
    var thread: ThreadItem
}

/// structuredContent of a failed tool call.
struct ToolErrorPayload: Decodable, Sendable {
    var code: String
    var message: String
}
