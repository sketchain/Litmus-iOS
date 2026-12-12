import SwiftUI

enum Route: Hashable {
    case project(id: String, name: String)
    case thread(id: String, name: String)
}

struct ProjectListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.litmus) private var api

    @State private var projects: [ProjectSummary] = []
    @State private var loaded = false
    @State private var error: String?
    @State private var confirmLogout = false

    var body: some View {
        NavigationStack {
            List {
                if let error, projects.isEmpty {
                    ContentUnavailableView {
                        Label("加载失败", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(error)
                    } actions: {
                        Button("重试") { Task { await load() } }
                    }
                } else if loaded, projects.isEmpty {
                    ContentUnavailableView("还没有项目", systemImage: "folder", description: Text("让主线程（claude.ai）调用 create_project 新建项目。"))
                }
                ForEach(projects) { project in
                    NavigationLink(value: Route.project(id: project.id, name: project.name)) {
                        ProjectRow(project: project)
                    }
                }
            }
            .overlay {
                if !loaded, error == nil { ProgressView() }
            }
            .navigationTitle("项目")
            .refreshable { await load() }
            .task { await load() }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .project(let id, let name):
                    ProjectDetailView(projectID: id, initialName: name)
                case .thread(let id, let name):
                    ThreadDetailView(threadID: id, initialName: name)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        if let session = model.session {
                            Section(session.serverURL.absoluteString) {
                                Text("Client：\(session.clientID)")
                            }
                        }
                        Button("退出登录", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            confirmLogout = true
                        }
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                    .accessibilityLabel("账户")
                }
            }
            .confirmationDialog("退出登录？", isPresented: $confirmLogout, titleVisibility: .visible) {
                Button("退出登录", role: .destructive) {
                    Task { await model.signOut() }
                }
            } message: {
                Text("会删除本机保存的 token 和 client secret。")
            }
        }
    }

    private func load() async {
        guard let api else { return }
        do {
            projects = try await api.projects()
            error = nil
        } catch {
            if model.handle(error) { return }
            self.error = error.localizedDescription
        }
        loaded = true
    }
}

private struct ProjectRow: View {
    let project: ProjectSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(project.name).font(.headline)
                Spacer()
                TodoProgress(done: project.todosDone, total: project.todosTotal)
            }
            if !project.description.isEmpty {
                Text(project.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            HStack(spacing: 10) {
                count(project.threadCounts.active, .active)
                count(project.threadCounts.blocked, .blocked)
                count(project.threadCounts.done, .done)
                if project.threadCounts.hidden > 0 {
                    Label("\(project.threadCounts.hidden)", systemImage: "eye.slash")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("隐藏 \(project.threadCounts.hidden)")
                }
            }
            .font(.caption)
            SourceLine(date: project.lastUpdatedAt, actor: project.lastUpdatedBy, byUser: project.lastUpdatedByUser)
        }
        .padding(.vertical, 2)
    }

    private func count(_ n: Int, _ status: ThreadStatus) -> some View {
        Label("\(n)", systemImage: status.symbol)
            .foregroundStyle(n > 0 ? status.color : .secondary)
            .accessibilityLabel("\(Formatting.statusLabel(status)) \(n)")
    }
}
