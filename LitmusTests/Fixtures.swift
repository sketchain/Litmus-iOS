// Generated from real responses of the Litmus server (sketchain/Litmus, PR #4).
// Each value is the `result` of a `tools/call` JSON-RPC response. Tokens are redacted.

enum Fixtures {
    static let createProject = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 项目已创建 / Project created\n\n• ID: prj_f802f253e65d\n• Name: litmus\n• 项目 token / Project token: pt_REDACTED\n\n⚠️ token 只显示这一次，请妥善保存 / The token is shown only once — store it now.\n💡 把它交给要在本项目下工作的 agent，用于调用 open_thread / Give it to agents that should call open_thread in this project."
    }
  ],
  "structuredContent": {
    "project": {
      "id": "prj_f802f253e65d",
      "name": "litmus",
      "description": "状态服务",
      "goal": "",
      "direction": "",
      "decisions": "",
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    },
    "project_token": "pt_REDACTED"
  }
}
"""#

    static let openThread = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 线程已登记 / Thread opened\n\n• thread_id: thr_739800245044\n• Name: server\n• Project: litmus\n• 线程 token / Thread token: tt_REDACTED\n\n⚠️ token 只显示这一次，请妥善保存 / The token is shown only once — store it now.\n💡 之后请用线程 token 连接本服务，并在完成任务或待办变化时调用 set_current / set_status / add_todo / update_todo 同步。\n   From now on connect with the thread token and sync via set_current / set_status / add_todo / update_todo whenever you finish a task or your todos change.\n\n   claude mcp add --transport http status http://127.0.0.1:8431/status/mcp --header \"Authorization: Bearer tt_REDACTED\"\n"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server",
      "current": "",
      "status": "active",
      "hidden": false,
      "todos_done": 0,
      "todos_total": 0,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    },
    "thread_token": "tt_REDACTED",
    "mcp_url": "http://127.0.0.1:8431/status/mcp"
  }
}
"""#

    static let addTodo = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 已添加待办 / Todo added\n• todo_id: todo_af42b60281b4\n• [ ] 多 client"
    }
  ],
  "structuredContent": {
    "todo": {
      "id": "todo_af42b60281b4",
      "thread_id": "thr_739800245044",
      "text": "多 client",
      "state": "todo",
      "position": 1,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z"
    },
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server",
      "current": "",
      "status": "active",
      "hidden": false,
      "todos_done": 0,
      "todos_total": 1,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let updateTodo = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 待办已更新 / Todo updated\n• [x] 多 client `todo_af42b60281b4`"
    }
  ],
  "structuredContent": {
    "todo": {
      "id": "todo_af42b60281b4",
      "thread_id": "thr_739800245044",
      "text": "多 client",
      "state": "done",
      "position": 1,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z"
    },
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server",
      "current": "",
      "status": "active",
      "hidden": false,
      "todos_done": 1,
      "todos_total": 2,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let setCurrent = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 当前 / Current (thr_739800245044): 写测试"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server",
      "current": "写测试",
      "status": "active",
      "hidden": false,
      "todos_done": 1,
      "todos_total": 2,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let setStatus = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 状态 / Status (thr_96dcd5b315f9): 🔴 blocked"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_96dcd5b315f9",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "ios",
      "current": "",
      "status": "blocked",
      "hidden": false,
      "todos_done": 0,
      "todos_total": 0,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let hideThread = #"""
{
  "content": [
    {
      "type": "text",
      "text": "🙈 已隐藏 / Hidden: ios `thr_96dcd5b315f9`"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_96dcd5b315f9",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "ios",
      "current": "",
      "status": "blocked",
      "hidden": true,
      "todos_done": 0,
      "todos_total": 0,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let updateProjectInfo = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 项目信息已更新 / Project info updated: litmus (prj_f802f253e65d)"
    }
  ],
  "structuredContent": {
    "project": {
      "id": "prj_f802f253e65d",
      "name": "litmus",
      "description": "多 agent 状态服务",
      "goal": "# 目标\n- 发布 v1\n- **iOS** 客户端",
      "direction": "先服务端，后客户端",
      "decisions": "1. SQLite\n2. 单二进制",
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let overviewAll = #"""
{
  "content": [
    {
      "type": "text",
      "text": "📊 项目总览 / Projects (1)\n\n📁 litmus `prj_f802f253e65d`\n   线程/threads 1 (🟢 1 active · 🔴 0 blocked · ✅ 0 done · 🙈 1 hidden) · 待办/todos 1/2 · 更新/updated 2026-12-12 01:23 UTC · 修改/by 用户（iOS）/ user (iOS)\n   ✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n\n💡 project_overview(project) 查看单个项目 / for one project's details."
    }
  ],
  "structuredContent": {
    "scope": "all",
    "projects": [
      {
        "id": "prj_f802f253e65d",
        "name": "litmus",
        "description": "多 agent 状态服务",
        "thread_counts": {
          "visible": 1,
          "active": 1,
          "blocked": 0,
          "done": 0,
          "hidden": 1
        },
        "todos_done": 1,
        "todos_total": 2,
        "created_at": "2026-12-12T01:23:03Z",
        "updated_at": "2026-12-12T01:23:03Z",
        "updated_by": "main:iOS",
        "updated_by_user": true,
        "last_updated_at": "2026-12-12T01:23:03Z",
        "last_updated_by": "main:iOS",
        "last_updated_by_user": true
      }
    ]
  }
}
"""#

    static let overviewProject = #"""
{
  "content": [
    {
      "type": "text",
      "text": "📁 litmus `prj_f802f253e65d`\n多 agent 状态服务\n最近修改 / Last modified: 用户（iOS）/ user (iOS) · 2026-12-12 01:23 UTC\n✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n\n## 目标 / Goal\n# 目标\n- 发布 v1\n- **iOS** 客户端\n\n## 方向 / Direction\n先服务端，后客户端\n\n## 决策 / Decisions\n1. SQLite\n2. 单二进制\n\n## 线程 / Threads (2，含 1 个已隐藏 / incl. 1 hidden)\n🔴 ios `thr_96dcd5b315f9` · blocked · 待办/todos 0/0 · 2026-12-12 01:23 UTC · 🙈 hidden · 修改/by 用户（iOS）/ user (iOS)\n   ↳ -\n   ✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n🟢 server `thr_739800245044` · active · 待办/todos 1/2 · 2026-12-12 01:23 UTC · 修改/by 用户（iOS）/ user (iOS)\n   ↳ 写测试\n   ✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n"
    }
  ],
  "structuredContent": {
    "scope": "project",
    "project": {
      "id": "prj_f802f253e65d",
      "name": "litmus",
      "description": "多 agent 状态服务",
      "thread_counts": {
        "visible": 1,
        "active": 1,
        "blocked": 0,
        "done": 0,
        "hidden": 1
      },
      "todos_done": 1,
      "todos_total": 2,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true,
      "last_updated_at": "2026-12-12T01:23:03Z",
      "last_updated_by": "main:iOS",
      "last_updated_by_user": true,
      "goal": "# 目标\n- 发布 v1\n- **iOS** 客户端",
      "direction": "先服务端，后客户端",
      "decisions": "1. SQLite\n2. 单二进制",
      "include_hidden": true,
      "threads": [
        {
          "id": "thr_96dcd5b315f9",
          "project_id": "prj_f802f253e65d",
          "project_name": "litmus",
          "name": "ios",
          "current": "",
          "status": "blocked",
          "hidden": true,
          "todos_done": 0,
          "todos_total": 0,
          "created_at": "2026-12-12T01:23:03Z",
          "updated_at": "2026-12-12T01:23:03Z",
          "updated_by": "main:iOS",
          "updated_by_user": true
        },
        {
          "id": "thr_739800245044",
          "project_id": "prj_f802f253e65d",
          "project_name": "litmus",
          "name": "server",
          "current": "写测试",
          "status": "active",
          "hidden": false,
          "todos_done": 1,
          "todos_total": 2,
          "created_at": "2026-12-12T01:23:03Z",
          "updated_at": "2026-12-12T01:23:03Z",
          "updated_by": "main:iOS",
          "updated_by_user": true
        }
      ]
    }
  }
}
"""#

    static let listThreads = #"""
{
  "content": [
    {
      "type": "text",
      "text": "🧵 线程 / Threads (1)\n\n🟢 server `thr_739800245044` · 项目/project: litmus · active · 待办/todos 1/2 · 2026-12-12 01:23 UTC · 修改/by 用户（iOS）/ user (iOS)\n   ↳ 写测试\n   ✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n"
    }
  ],
  "structuredContent": {
    "threads": [
      {
        "id": "thr_739800245044",
        "project_id": "prj_f802f253e65d",
        "project_name": "litmus",
        "name": "server",
        "current": "写测试",
        "status": "active",
        "hidden": false,
        "todos_done": 1,
        "todos_total": 2,
        "created_at": "2026-12-12T01:23:03Z",
        "updated_at": "2026-12-12T01:23:03Z",
        "updated_by": "main:iOS",
        "updated_by_user": true
      }
    ]
  }
}
"""#

    static let getThread = #"""
{
  "content": [
    {
      "type": "text",
      "text": "🧵 server `thr_739800245044`\n• 项目 / Project: litmus\n• 状态 / Status: 🟢 active\n• 当前 / Current: 写测试\n• 创建 / Created: 2026-12-12 01:23 UTC · 更新 / Updated: 2026-12-12 01:23 UTC\n• 最近修改 / Last modified by: 用户（iOS）/ user (iOS)\n✏️ 用户在 iOS 上手动修改过（2026-12-12 01:23 UTC）/ edited by the user on iOS (2026-12-12 01:23 UTC)\n\n待办 / Todos (1/2)\n[x] 多 client `todo_af42b60281b4`\n[ ] structuredContent `todo_2c5afd8f8373`\n\n最近变更 / Recent events (5)\n• 2026-12-12 01:23 UTC 用户（iOS）/ user (iOS) set_current: \"\" → \"写测试\"\n• 2026-12-12 01:23 UTC 用户（iOS）/ user (iOS) update_todo: \"todo_af42b60281b4 todo 多 client\" → \"todo_af42b60281b4 done 多 client\"\n• 2026-12-12 01:23 UTC 用户（iOS）/ user (iOS) add_todo: \"\" → \"todo_2c5afd8f8373 structuredContent\"\n• 2026-12-12 01:23 UTC 用户（iOS）/ user (iOS) add_todo: \"\" → \"todo_af42b60281b4 多 client\"\n• 2026-12-12 01:23 UTC 用户（iOS）/ user (iOS) open_thread: \"\" → \"server\"\n"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server",
      "current": "写测试",
      "status": "active",
      "hidden": false,
      "todos_done": 1,
      "todos_total": 2,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true,
      "todos": [
        {
          "id": "todo_af42b60281b4",
          "thread_id": "thr_739800245044",
          "text": "多 client",
          "state": "done",
          "position": 1,
          "created_at": "2026-12-12T01:23:03Z",
          "updated_at": "2026-12-12T01:23:03Z"
        },
        {
          "id": "todo_2c5afd8f8373",
          "thread_id": "thr_739800245044",
          "text": "structuredContent",
          "state": "todo",
          "position": 2,
          "created_at": "2026-12-12T01:23:03Z",
          "updated_at": "2026-12-12T01:23:03Z"
        }
      ],
      "events": [
        {
          "id": 8,
          "project_id": "prj_f802f253e65d",
          "thread_id": "thr_739800245044",
          "actor": "main:iOS",
          "actor_is_user": true,
          "action": "set_current",
          "before": "",
          "after": "写测试",
          "created_at": "2026-12-12T01:23:03Z"
        },
        {
          "id": 7,
          "project_id": "prj_f802f253e65d",
          "thread_id": "thr_739800245044",
          "actor": "main:iOS",
          "actor_is_user": true,
          "action": "update_todo",
          "before": "todo_af42b60281b4 todo 多 client",
          "after": "todo_af42b60281b4 done 多 client",
          "created_at": "2026-12-12T01:23:03Z"
        },
        {
          "id": 6,
          "project_id": "prj_f802f253e65d",
          "thread_id": "thr_739800245044",
          "actor": "main:iOS",
          "actor_is_user": true,
          "action": "add_todo",
          "before": "",
          "after": "todo_2c5afd8f8373 structuredContent",
          "created_at": "2026-12-12T01:23:03Z"
        },
        {
          "id": 5,
          "project_id": "prj_f802f253e65d",
          "thread_id": "thr_739800245044",
          "actor": "main:iOS",
          "actor_is_user": true,
          "action": "add_todo",
          "before": "",
          "after": "todo_af42b60281b4 多 client",
          "created_at": "2026-12-12T01:23:03Z"
        },
        {
          "id": 3,
          "project_id": "prj_f802f253e65d",
          "thread_id": "thr_739800245044",
          "actor": "main:iOS",
          "actor_is_user": true,
          "action": "open_thread",
          "before": "",
          "after": "server",
          "created_at": "2026-12-12T01:23:03Z"
        }
      ]
    }
  }
}
"""#

    static let renameThread = #"""
{
  "content": [
    {
      "type": "text",
      "text": "✅ 已重命名 / Renamed: `thr_739800245044` → server-main"
    }
  ],
  "structuredContent": {
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server-main",
      "current": "写测试",
      "status": "active",
      "hidden": false,
      "todos_done": 1,
      "todos_total": 2,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let removeTodo = #"""
{
  "content": [
    {
      "type": "text",
      "text": "🗑️ 待办已删除 / Todo removed: 多 client `todo_af42b60281b4`"
    }
  ],
  "structuredContent": {
    "todo": {
      "id": "todo_af42b60281b4",
      "thread_id": "thr_739800245044",
      "text": "多 client",
      "state": "done",
      "position": 1,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z"
    },
    "thread": {
      "id": "thr_739800245044",
      "project_id": "prj_f802f253e65d",
      "project_name": "litmus",
      "name": "server-main",
      "current": "写测试",
      "status": "active",
      "hidden": false,
      "todos_done": 0,
      "todos_total": 1,
      "created_at": "2026-12-12T01:23:03Z",
      "updated_at": "2026-12-12T01:23:03Z",
      "updated_by": "main:iOS",
      "updated_by_user": true
    }
  }
}
"""#

    static let errorNotFound = #"""
{
  "content": [
    {
      "type": "text",
      "text": "❌ [not_found] 线程不存在 / thread not found: thr_000000000000"
    }
  ],
  "isError": true,
  "structuredContent": {
    "code": "not_found",
    "message": "线程不存在 / thread not found: thr_000000000000"
  }
}
"""#

    static let errorConflict = #"""
{
  "content": [
    {
      "type": "text",
      "text": "❌ [conflict] 项目名已存在 / project name already exists: litmus"
    }
  ],
  "isError": true,
  "structuredContent": {
    "code": "conflict",
    "message": "项目名已存在 / project name already exists: litmus"
  }
}
"""#

    static let discovery = #"""
{
  "authorization_endpoint": "http://127.0.0.1:8431/status/authorize",
  "code_challenge_methods_supported": [
    "S256"
  ],
  "grant_types_supported": [
    "authorization_code",
    "refresh_token"
  ],
  "issuer": "http://127.0.0.1:8431/status",
  "response_types_supported": [
    "code"
  ],
  "token_endpoint": "http://127.0.0.1:8431/status/token",
  "token_endpoint_auth_methods_supported": [
    "client_secret_post",
    "client_secret_basic"
  ]
}
"""#

}
