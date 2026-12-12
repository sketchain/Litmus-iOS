import SwiftUI

struct ProjectDetailView: View {
    let projectID: String
    let initialName: String

    @Environment(AppModel.self) private var model
    @Environment(\.litmus) private var api

    @State private var detail: ProjectDetail?
    @State private var showHidden = false
    @State private var editing = false
    @State private var loadError: String?
    @State private var alert: String?
    @State private var edit: EditRequest?

    var body: some View {
        List {
            if let detail {
                content(detail)
            } else if let loadError {
                ContentUnavailableView {
                    Label("加载失败", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("重试") { Task { await load() } }
                }
            }
        }
        .overlay {
            if detail == nil, loadError == nil { ProgressView() }
        }
        .navigationTitle(detail?.summary.name ?? initialName)
        .navigationBarTitleDisplayMode(.inline)
        .editToggle($editing)
        .refreshable { await load() }
        .task(id: showHidden) { await load() }
        .onAppear {
            // Coming back from a thread page: pick up its changes.
            if detail != nil { Task { await load() } }
        }
        .editSheet($edit)
        .errorAlert($alert)
    }

    @ViewBuilder
    private func content(_ d: ProjectDetail) -> some View {
        let names = Dictionary(d.threads.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })

        Section {
            if editing {
                EditableRow(editing: true, action: {
                    edit = EditRequest(title: "项目名", initial: d.summary.name, allowEmpty: false) { value in
                        updateProject({ $0.summary.name = value }) { try await $0.updateProject(projectID, name: value) }
                    }
                }) {
                    LabeledContent("名称", value: d.summary.name)
                }
            }
            EditableRow(editing: editing, action: {
                edit = EditRequest(title: "描述", initial: d.summary.description) { value in
                    updateProject({ $0.summary.description = value }) { try await $0.updateProject(projectID, description: value) }
                }
            }) {
                if d.summary.description.isEmpty {
                    Text("没有描述").foregroundStyle(.tertiary)
                } else {
                    Text(d.summary.description)
                }
            }
            HStack {
                TodoProgress(done: d.summary.todosDone, total: d.summary.todosTotal)
                Spacer()
                SourceLine(date: d.summary.lastUpdatedAt, actor: d.summary.lastUpdatedBy, byUser: d.summary.lastUpdatedByUser, threadNames: names)
            }
        }

        markdownSection("目标", d.goal) { value in
            updateProject({ $0.goal = value }) { try await $0.updateProject(projectID, goal: value) }
        }
        markdownSection("方向", d.direction) { value in
            updateProject({ $0.direction = value }) { try await $0.updateProject(projectID, direction: value) }
        }
        markdownSection("决策", d.decisions) { value in
            updateProject({ $0.decisions = value }) { try await $0.updateProject(projectID, decisions: value) }
        }

        Section {
            Toggle(isOn: $showHidden) {
                Label("显示隐藏的线程", systemImage: "eye.slash")
            }
            if d.threads.isEmpty {
                Text(showHidden ? "没有线程" : "没有可见的线程").foregroundStyle(.tertiary)
            }
            ForEach(d.threads) { thread in
                NavigationLink(value: Route.thread(id: thread.id, name: thread.name)) {
                    ThreadRow(thread: thread)
                }
                .swipeActions(edge: .trailing) {
                    if editing {
                        Button(thread.hidden ? "取消隐藏" : "隐藏", systemImage: thread.hidden ? "eye" : "eye.slash") {
                            setHidden(thread, !thread.hidden)
                        }
                        .tint(thread.hidden ? .blue : .gray)
                    }
                }
            }
        } header: {
            Text("线程（\(d.summary.threadCounts.visible)）")
        } footer: {
            if editing { Text("编辑模式下左滑线程可以隐藏或取消隐藏。") }
        }
    }

    private func markdownSection(_ title: String, _ text: String, save: @escaping (String) -> Void) -> some View {
        Section(title) {
            EditableRow(editing: editing, action: {
                edit = EditRequest(title: title, initial: text, multiline: true, save: save)
            }) {
                MarkdownView(text: text)
            }
        }
    }

    // MARK: - Data

    private func load() async {
        guard let api else { return }
        do {
            detail = try await api.project(projectID, includeHidden: showHidden)
            loadError = nil
        } catch is CancellationError {
        } catch {
            if model.handle(error) { return }
            if detail == nil {
                loadError = error.localizedDescription
            } else {
                alert = error.localizedDescription
            }
        }
    }

    /// Applies `local` at once, then calls the server; restores the previous state if it fails.
    private func updateProject(_ local: (inout ProjectDetail) -> Void, remote: @escaping @MainActor (LitmusAPI) async throws -> Project) {
        guard let api, var d = detail else { return }
        let before = d
        local(&d)
        detail = d
        Task {
            do {
                let project = try await remote(api)
                detail?.apply(project)
            } catch {
                detail = before
                if !model.handle(error) { alert = error.localizedDescription }
            }
        }
    }

    private func setHidden(_ thread: ThreadItem, _ hidden: Bool) {
        guard let api, var d = detail, let index = d.threads.firstIndex(where: { $0.id == thread.id }) else { return }
        let before = d
        if hidden, !showHidden {
            d.threads.remove(at: index)
        } else {
            d.threads[index].hidden = hidden
        }
        detail = d
        Task {
            do {
                _ = try await api.setHidden(thread.id, hidden)
                await load()
            } catch {
                detail = before
                if !model.handle(error) { alert = error.localizedDescription }
            }
        }
    }
}

struct ThreadRow: View {
    let thread: ThreadItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(thread.name).font(.headline)
                if thread.hidden {
                    Image(systemName: "eye.slash").foregroundStyle(.secondary).font(.caption)
                        .accessibilityLabel("已隐藏")
                }
                Spacer()
                StatusBadge(status: thread.status)
            }
            if !thread.current.isEmpty {
                Text(thread.current)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            HStack {
                TodoProgress(done: thread.todosDone, total: thread.todosTotal)
                Spacer()
                SourceLine(date: thread.updatedAt, actor: thread.updatedBy, byUser: thread.updatedByUser,
                           threadNames: [thread.id: thread.name])
            }
        }
        .padding(.vertical, 2)
        .opacity(thread.hidden ? 0.6 : 1)
    }
}
