import Foundation
import Testing
@testable import Litmus

/// Decodes the real server responses in `Fixtures` through the same path the app uses.
struct ModelDecodingTests {
    private func result(_ json: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
    }

    @Test func projectOverviewAll_decodesProjectSummaries() throws {
        let overview = try MCPClient.decodeToolResult(result(Fixtures.overviewAll), as: OverviewResult.self)
        #expect(overview.scope == "all")
        let projects = try #require(overview.projects)
        #expect(projects.count == 1)
        let p = projects[0]
        #expect(p.id.hasPrefix("prj_"))
        #expect(p.name == "litmus")
        #expect(p.threadCounts.active == 1)
        #expect(p.threadCounts.hidden == 1)
        #expect(p.todosDone == 1 && p.todosTotal == 2)
        #expect(p.lastUpdatedBy == "main:iOS")
        #expect(p.lastUpdatedByUser)
        #expect(overview.project == nil)
    }

    @Test func projectOverviewProject_decodesDetailWithThreads() throws {
        let overview = try MCPClient.decodeToolResult(result(Fixtures.overviewProject), as: OverviewResult.self)
        #expect(overview.scope == "project")
        let detail = try #require(overview.project)
        #expect(detail.summary.name == "litmus")
        #expect(detail.includeHidden)
        #expect(!detail.threads.isEmpty)
        #expect(detail.threads.contains { $0.hidden })
        #expect(overview.projects == nil)
    }

    @Test func getThread_decodesTodosAndEvents() throws {
        let detail = try MCPClient.decodeToolResult(result(Fixtures.getThread), as: ThreadDetailResult.self).thread
        #expect(detail.thread.id.hasPrefix("thr_"))
        #expect(detail.thread.status == .active)
        #expect(detail.todos.count == 2)
        #expect(detail.todos.contains { $0.state == .done })
        #expect(!detail.events.isEmpty)
        #expect(detail.events.allSatisfy { $0.actorIsUser == ($0.actor == "main:iOS") })
    }

    @Test func listThreads_decodes() throws {
        let threads = try MCPClient.decodeToolResult(result(Fixtures.listThreads), as: ThreadsResult.self).threads
        #expect(!threads.isEmpty)
    }

    @Test(arguments: [Fixtures.addTodo, Fixtures.updateTodo, Fixtures.removeTodo])
    func todoWrites_returnTodoAndThread(_ json: String) throws {
        let r = try MCPClient.decodeToolResult(result(json), as: TodoResult.self)
        #expect(r.todo.threadId == r.thread.id)
    }

    @Test(arguments: [Fixtures.setCurrent, Fixtures.setStatus, Fixtures.hideThread, Fixtures.renameThread])
    func threadWrites_returnThread(_ json: String) throws {
        let t = try MCPClient.decodeToolResult(result(json), as: ThreadResult.self).thread
        #expect(t.updatedBy == "main:iOS")
        #expect(t.updatedByUser)
    }

    @Test func hideThread_marksHidden() throws {
        let t = try MCPClient.decodeToolResult(result(Fixtures.hideThread), as: ThreadResult.self).thread
        #expect(t.hidden)
    }

    @Test func updateProjectInfo_returnsProject() throws {
        let p = try MCPClient.decodeToolResult(result(Fixtures.updateProjectInfo), as: ProjectResult.self).project
        #expect(p.id.hasPrefix("prj_"))
        #expect(p.updatedByUser)
    }

    @Test func applyingProjectWrite_updatesDetail() throws {
        var detail = try #require(try MCPClient.decodeToolResult(result(Fixtures.overviewProject), as: OverviewResult.self).project)
        var p = try MCPClient.decodeToolResult(result(Fixtures.updateProjectInfo), as: ProjectResult.self).project
        p.name = "renamed"
        p.goal = "new goal"
        detail.apply(p)
        #expect(detail.summary.name == "renamed")
        #expect(detail.goal == "new goal")
    }

    @Test(arguments: [(Fixtures.errorNotFound, "not_found"), (Fixtures.errorConflict, "conflict")])
    func errorResults_throwToolError(_ json: String, _ code: String) throws {
        do {
            _ = try MCPClient.decodeToolResult(result(json), as: ProjectResult.self)
            Issue.record("expected an error")
        } catch let LitmusError.tool(gotCode, message) {
            #expect(gotCode == code)
            #expect(!message.isEmpty)
        }
    }

    @Test func missingStructuredContent_isInvalidResponse() throws {
        let json = #"{"content":[{"type":"text","text":"hi"}]}"#
        #expect(throws: LitmusError.self) {
            _ = try MCPClient.decodeToolResult(try result(json), as: ProjectResult.self)
        }
    }

    @Test func unknownEnumValues_fallBackToUnknown() throws {
        let json = #""paused""#
        #expect(try JSONDecoder().decode(ThreadStatus.self, from: Data(json.utf8)) == .unknown)
        #expect(try JSONDecoder().decode(TodoState.self, from: Data(json.utf8)) == .unknown)
    }

    @Test func extraFields_areIgnored() throws {
        // The server may add fields at any time (contract: add only).
        let json = """
        {"structuredContent":{"thread":{"id":"thr_1","project_id":"prj_1","project_name":"p","name":"n",
        "current":"","status":"done","hidden":false,"todos_done":0,"todos_total":0,
        "created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-02T03:04:05Z",
        "updated_by":"thread:thr_1","updated_by_user":false,"brand_new_field":42}}}
        """
        let t = try MCPClient.decodeToolResult(result(json), as: ThreadResult.self).thread
        #expect(t.status == .done)
        #expect(t.updatedAt == Date(timeIntervalSince1970: 1_767_323_045))
    }
}
