import Foundation
import Testing
@testable import Litmus

struct FormattingTests {
    @Test(arguments: [
        ("main:iOS", "我（iOS）"),
        ("main:ios", "我（iOS）"),
        ("main:claude.ai", "主线程（claude.ai）"),
        ("main", "主线程"),
        ("thread:thr_1", "线程「server」"),
        ("thread:thr_2", "线程 thr_2"),
        ("project:litmus", "项目 token（litmus）"),
        ("", "—"),
    ])
    func actorLabels(_ actor: String, _ expected: String) {
        #expect(Formatting.actor(actor, threadNames: ["thr_1": "server"]) == expected)
    }

    @Test func relativeTime() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(Formatting.relative(now.addingTimeInterval(-10), now: now) == "刚刚")
        #expect(Formatting.relative(now.addingTimeInterval(-300), now: now) == "5 分钟前")
        #expect(Formatting.relative(now.addingTimeInterval(-7200), now: now) == "2 小时前")
        #expect(Formatting.relative(now.addingTimeInterval(-86400 * 3), now: now) == "3 天前")
    }

    @Test func requireText_trimsAndRejectsEmpty() throws {
        #expect(try Formatting.requireText("  hi \n", field: "名称") == "hi")
        #expect(throws: LitmusError.invalidInput("名称不能为空")) { try Formatting.requireText("   ", field: "名称") }
    }
}
