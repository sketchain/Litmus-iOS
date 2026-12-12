import AuthenticationServices
import SwiftUI

struct LoginView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webAuth

    @State private var server = ""
    @State private var clientID = ""
    @State private var clientSecret = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                if let notice = model.notice {
                    Section {
                        Label(notice, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
                Section {
                    TextField("https://example.com/status", text: $server)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("服务器地址")
                } footer: {
                    Text("填服务端配置里的 public_url，可以带子路径，例如 https://mcp.icmp.day/status。")
                }
                Section {
                    TextField("Client ID", text: $clientID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Client Secret", text: $clientSecret)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("OAuth Client")
                } footer: {
                    Text("服务端启动时会打印 iOS client 的 ID 和 secret（默认 ID 是 litmus-ios）。secret 只保存在本机钥匙串里。")
                }
                if let error {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }
                Section {
                    Button {
                        Task { await signIn() }
                    } label: {
                        HStack {
                            Spacer()
                            if busy { ProgressView() } else { Text("登录").bold() }
                            Spacer()
                        }
                    }
                    .disabled(busy || server.isEmpty || clientID.isEmpty || clientSecret.isEmpty)
                }
            }
            .navigationTitle("Litmus")
            .onAppear {
                if server.isEmpty { server = model.lastServer }
                if clientID.isEmpty { clientID = model.lastClientID }
            }
        }
    }

    private func signIn() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            try await model.signIn(server: server, clientID: clientID, clientSecret: clientSecret) { url in
                try await webAuth.authenticate(
                    using: url,
                    callback: .customScheme(OAuthClient.callbackScheme),
                    preferredBrowserSession: .ephemeral,
                    additionalHeaderFields: [:]
                )
            }
            clientSecret = ""
        } catch let authError as ASWebAuthenticationSessionError where authError.code == .canceledLogin {
            // User closed the browser sheet.
        } catch {
            self.error = error.localizedDescription
        }
    }
}
