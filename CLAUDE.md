# CLAUDE.md — Litmus-iOS 项目规则

> 每次开工前完整读一遍。这里的规则优先于你的默认习惯。

## 一、硬性规则

- **汇报用中文**（思考可以用英文）。
- **分支**：日常开发基于 `dev`。从 `dev` 拉 `feat/…`、`fix/…` 分支，PR 的目标分支是 `dev`。不要直接 push 到 `dev` 或 `main`，也不要自己合并 PR（由仓库所有者合并）。push 自己的功能分支、开 PR 是允许的。
- **commit**：Conventional Commits（`feat:`、`fix:`、`refactor:`、`test:`、`chore:`、`docs:`、`ci:`），英文，简洁。每个 commit message 末尾单独一行（放在 trailer 区）：
  `Co-authored-by: sketchain <176921327+sketchain@users.noreply.github.com>`
- **构建只能靠 CI**：你的运行环境是 Linux，没有 Xcode，本地编译不了。所有编译、测试、打包都通过 GitHub Actions 的 macOS runner 完成。push 之后等 CI、看 CI 结果这类等待，一律开 subagent、用 Sonnet 去做，确认真的跑完了再返回结果。其他与当前任务无关、又吃不上 cache 的等待类事情也交给 subagent。
- **禁止订阅**：除非超级有必要，主会话禁止订阅任何东西（包括 PR 动态订阅）。如果平台自动订阅了，立刻退订。
- **签名**：CI 只出**未签名**的 ipa，仓库所有者自己签名安装。仓库里不放任何证书、描述文件或签名相关的 secret。

## 二、项目是什么

Litmus-iOS 是 Litmus 服务端（sketchain/Litmus，多 agent 工作状态登记 MCP 服务）的 iOS 原生客户端，给仓库所有者在手机上快速查看、编辑各项目和线程的状态。

- 数据层级：项目（name、description、goal / direction / decisions）→ 线程（name、current、status = active / blocked / done、hidden）→ 待办（text、state = todo / doing / done）。
- App 以**主线程身份**接入：通过 OAuth 2.1 + PKCE 登录，用的是服务端为 App 单独配置的 OAuth client。
- App **直接调用服务端的 MCP 工具**（Streamable HTTP 上的 JSON-RPC），没有另外的 HTTP API。返回值只读工具结果里的 `structuredContent`，不解析给 Claude 看的那份文本；`structuredContent` 的字段以服务端的 `outputSchema` 为准。

## 三、技术约定

- Swift 6 + SwiftUI，最低支持 iOS 26。
- 工程用 XcodeGen 管理（`project.yml`），不要手改、也不要提交手写的 `.pbxproj` 改动。
- 尽量不引入第三方依赖。网络用 URLSession，OAuth 用 `ASWebAuthenticationSession`，token 和 client secret 存在 Keychain。
- 界面语言：中文。
- 网络层（MCP 客户端）、数据模型、界面分层，界面不直接拼 JSON-RPC。
- 发版：`VERSION` 文件存 `主版本.次版本`。`main` 每次有更新，CI 自动在已有 tag 的基础上把补丁号 +1，打 tag、建 GitHub Release，并附上未签名 ipa。

## 四、和服务端的契约

- 服务端 `structuredContent` 的字段是对外契约。如果需要的数据服务端没有提供，应该去改服务端加字段，不要从文本里硬抠。
- 错误按 `structuredContent` 里的 `{code, message}` 处理，code 是 `forbidden`、`not_found`、`invalid_argument`、`conflict` 之一。access token 过期时自动用 refresh token 续期，续期失败就回到登录页。
