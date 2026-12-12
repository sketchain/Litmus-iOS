import Testing
@testable import Litmus

struct MarkdownBlockTests {
    @Test func parsesCommonBlocks() {
        let source = """
        # 目标
        做一个 **多 agent** 状态服务。
        第二行

        - 一
          - 二
        1. 甲
        - [x] 完成

        > 引用
        ---
        ```
        let x = 1
        ```
        #不是标题
        """
        #expect(MarkdownBlock.parse(source) == [
            .heading(level: 1, text: "目标"),
            .paragraph("做一个 **多 agent** 状态服务。\n第二行"),
            .bullet(indent: 0, marker: "•", text: "一"),
            .bullet(indent: 1, marker: "•", text: "二"),
            .bullet(indent: 0, marker: "1.", text: "甲"),
            .bullet(indent: 0, marker: "☑", text: "完成"),
            .quote("引用"),
            .rule,
            .code("let x = 1"),
            .paragraph("#不是标题"),
        ])
    }

    @Test func emptyAndUnclosedFence() {
        #expect(MarkdownBlock.parse("  \n\n").isEmpty)
        #expect(MarkdownBlock.parse("```\ncode") == [.code("code")])
    }
}
