# Litmus-iOS

[Litmus](https://github.com/sketchain/Litmus) 的 iOS 原生客户端。Litmus 服务端登记多个 agent 的工作状态（项目 → 线程 → 待办），这个 App 让仓库所有者在手机上快速查看，也能直接修改。

- Swift 6 + SwiftUI，最低 iOS 26，界面中文
- 没有第三方依赖：网络用 URLSession，登录用 ASWebAuthenticationSession，token 和 client secret 存在钥匙串
- 以**主线程身份**接入：OAuth 2.1 + PKCE，用服务端单独给 App 配的 OAuth client（默认 `litmus-ios`，name 为 `iOS`）
- 直接调用服务端的 MCP 工具（Streamable HTTP 上的 JSON-RPC），只读工具结果里的 `structuredContent`

## 功能

**登录**

- 填服务器地址（服务端的 `public_url`，可以带子路径，例如 `https://mcp.icmp.day/status`；粘贴 `…/mcp` 也会自动去掉）、Client ID、Client Secret。
- App 先读 `.well-known/oauth-authorization-server` 元数据，再用系统浏览器走 `/authorize`（PKCE S256），回调 `litmus://oauth/callback`，最后换取 token。
- token 过期前自动续期。续期被服务端拒绝（refresh token 失效、secret 被轮换）时回到登录页。
- 右上角菜单可以退出登录，退出时清掉钥匙串里的 token 和 secret。同一时间只连一个服务器。

**查看**

- 首页：项目列表，每行显示名称、描述、各状态线程数（进行中 / 受阻 / 已完成 / 隐藏）、待办进度、最近更新时间和修改人。支持下拉刷新。
- 项目页：目标 / 方向 / 决策（按 Markdown 渲染）和线程列表。每个线程显示状态、当前在做什么、待办 x/y、更新时间、最近修改人。可以切换「显示隐藏的线程」。
- 线程页：当前、状态、待办、最近变更记录。
- 修改人显示：`main:iOS` 显示为「我（iOS）」并用强调色和铅笔图标标出；`main:claude.ai` 显示为「主线程（claude.ai）」；线程自己的修改显示线程名。

**编辑**

项目页和线程页右上角有铅笔按钮，点一下进入编辑模式，再点一下退出。不在编辑模式时一切只读。

| 页面 | 可以改的内容 |
|---|---|
| 项目页 | 名称、描述、目标、方向、决策；左滑线程可以隐藏或取消隐藏 |
| 线程页 | 名称、当前、状态、是否隐藏；待办可以新增、删除（左滑）、改文字（点文字）、改状态（点圆圈循环切换，或长按菜单直接选） |

每次修改都会立即调用对应的 MCP 工具（`update_project_info`、`rename_thread`、`set_current`、`set_status`、`hide_thread` / `unhide_thread`、`add_todo`、`update_todo`、`remove_todo`；线程类工具带 `thread_id`）。界面先显示修改后的样子；如果服务端返回失败，会弹出提示，界面恢复到修改前的状态。

用 App 做的修改，服务端会记成 `main:iOS`，并在给 Claude 看的输出里标注「✏️ 用户在 iOS 上手动修改过」，让 agent 知道这条状态是你亲手改的。

**不在这一版里**：新建项目、轮换项目 token（请让主线程在 claude.ai 里做）。

## 在服务端配置 iOS client

需要 Litmus 服务端 v0.1 及以上（支持多个 OAuth client 和 `structuredContent` 的版本）。

1. 在服务端配置里有一个 name 为 `iOS`、回调为 `litmus://oauth/callback` 的 client（默认配置已经包含）：

   ```yaml
   auth:
     clients:
       - id: "litmus-claude-ai"
         name: "claude.ai"
         redirect_uris:
           - "https://claude.ai/oauth/callback"
           - "https://claude.ai/api/oauth/callback"
           - "https://claude.ai/api/mcp/auth_callback"
       - id: "litmus-ios"
         name: "iOS"
         redirect_uris:
           - "litmus://oauth/callback"
   ```

   name 必须是 `iOS`（不区分大小写），服务端靠它识别「用户在手机上手动修改」。

2. 拿到这个 client 的 secret，任选一种：
   - 服务端启动时会在日志 banner 里打印每个 client 的 ID 和 secret；
   - 或者读配置目录里的 `secret.litmus-ios` 文件；
   - 或者自己用环境变量 `LITMUS_CLIENT_SECRET_LITMUS_IOS` 指定（优先级最高，Docker 部署推荐这样做）。

3. 确认 `public_url` 是手机能访问到的 HTTPS 地址（App 不允许明文 HTTP 连接外部服务器）。

4. 在 App 里填：
   - **服务器地址**：`public_url`，例如 `https://mcp.icmp.day/status`
   - **Client ID**：`litmus-ios`
   - **Client Secret**：上一步拿到的 secret

   点「登录」后会弹出系统浏览器页面，授权完成后自动回到 App。

轮换 secret（`litmus rotate-secret --client litmus-ios`）后，App 下次续期会失败并回到登录页，填新的 secret 重新登录即可。

## 签名并安装

CI 只产出**未签名**的 ipa（GitHub Releases 里的 `Litmus-<版本>-unsigned.ipa`），仓库里没有任何证书或描述文件。安装前需要你自己签名，下面几种方式任选一种。

**方式一：Xcode 直接装到自己的手机（最简单，需要 Mac）**

```sh
brew install xcodegen
xcodegen generate
open Litmus.xcodeproj
```

在 Litmus target 的 Signing & Capabilities 里选你的 Team（免费 Apple ID 也可以，7 天后需要重装），把 Bundle Identifier 改成你自己的（例如 `day.icmp.litmus.<你的名字>`），连上手机直接 Run。

**方式二：给 Release 里的 ipa 重新签名**

- 用 Sideloadly、AltStore 之类的工具，用自己的 Apple ID 直接签 ipa 并安装；
- 或者有付费开发者账号时，用 `codesign` 手工签：

  ```sh
  unzip Litmus-0.1.0-unsigned.ipa -d out
  cp your.mobileprovision out/Payload/Litmus.app/embedded.mobileprovision
  # entitlements.plist 从描述文件里提取：
  security cms -D -i your.mobileprovision > profile.plist
  /usr/libexec/PlistBuddy -x -c 'Print :Entitlements' profile.plist > entitlements.plist
  codesign -f -s "Apple Development: 你的名字 (XXXXXXXXXX)" --entitlements entitlements.plist out/Payload/Litmus.app
  (cd out && zip -qry ../Litmus-signed.ipa Payload)
  ```

  然后用 Apple Configurator、Xcode 的 Devices 窗口或 `xcrun devicectl device install app` 安装。

App 只用到钥匙串（不需要额外的 entitlement）和自定义回调 scheme `litmus`（由 ASWebAuthenticationSession 处理，不需要注册 URL Types）。

## 开发

工程由 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 根据 `project.yml` 生成，`.xcodeproj` 不进仓库。

```
Litmus/
  Core/       网络层与数据模型：MCPClient（JSON-RPC / Streamable HTTP）、OAuth、TokenManager、
              LitmusAPI（各工具的类型化封装）、Models（对应服务端 structuredContent）、Formatting
  Platform/   KeychainStore、PKCE（CryptoKit）
  UI/         SwiftUI 界面，只通过 LitmusAPI 访问服务端，不直接拼 JSON-RPC
  Resources/  图标和强调色
LitmusTests/  单元测试（Swift Testing）：用真实服务端的返回做 fixture 测模型解析，
              用 URLProtocol mock 测 MCP 客户端（会话、SSE、401 续期、会话过期重建）、OAuth 和续期逻辑
```

本地跑测试：

```sh
xcodegen generate
xcodebuild test -project Litmus.xcodeproj -scheme Litmus \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

**和服务端的契约**：模型字段以服务端各工具的 `outputSchema` 为准，未知字段会被忽略（服务端只加字段），未知的状态值解析为「未知」而不是报错。需要服务端没提供的数据时，应该去服务端加字段，不要解析给 Claude 看的那份文本。

## CI 与发版

- **CI**（`.github/workflows/ci.yml`）：PR 和 push 到 `dev` / `main` 时，在 macOS runner 上生成工程、跑单元测试，并做一次未签名的真机 Release 构建。
- **发版**（`.github/workflows/release.yml`）：`main` 每次有更新，读取 `VERSION`（`主版本.次版本`），在已有 tag 的基础上把补丁号 +1（第一个是 `v0.1.0`），跑测试、归档未签名的 Release 包、打成 ipa，然后建 GitHub Release 并附上 ipa 和 sha256。tag 由 Release 创建，构建失败不会留下空 tag。

## License

见 [LICENSE](LICENSE)。
