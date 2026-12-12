import SwiftUI

struct ThreadDetailView: View {
    let threadID: String
    let initialName: String

    @Environment(AppModel.self) private var model
    @Environment(\.litmus) private var api

    @State private var detail: ThreadDetail?
    @State private var editing = false
    @State private var loadError: String?
    @State private var alert: String?
    @State private var edit: EditRequest?
    @State private var newTodo = ""
    @FocusState private var newTodoFocused: Bool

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
        .navigationTitle(detail?.thread.name ?? initialName)
        .navigationBarTitleDisplayMode(.inline)
        .editToggle($editing)
        .refreshable { await load() }
        .task { await load() }
        .editSheet($edit)
        .errorAlert($alert)
    }

    @ViewBuilder
    private func content(_ d: ThreadDetail) -> some View {
        let t = d.thread
        let names = [t.id: t.name]

        Section {
            if editing {
                EditableRow(editing: true, action: {
                    edit = EditRequest(title: "线程名", initial: t.name, allowEmpty: false) { value in
                        updateThread({ $0.thread.name = value }) { try await $0.renameThread(threadID, to: value) }
                    }
                }) {
                    LabeledContent("名称", value: t.name)
                }
            }
            EditableRow(editing: editing, action: {
                edit = EditRequest(title: "当前在做", initial: t.current) { value in
                    updateThread({ $0.thread.current = value }) { try await $0.setCurrent(threadID, value) }
                }
            }) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("当前").font(.caption).foregroundStyle(.secondary)
                    Text(t.current.isEmpty ? "（未填写）" : t.current)
                        .foregroundStyle(t.current.isEmpty ? .tertiary : .primary)
                }
            }
            if editing {
                Picker("状态", selection: Binding(
                    get: { t.status },
                    set: { status in
                        updateThread({ $0.thread.status = status }) { try await $0.setStatus(threadID, status) }
                    }
                )) {
                    ForEach(ThreadStatus.editable, id: \.self) { status in
                        Label(Formatting.statusLabel(status), systemImage: status.symbol).tag(status)
                    }
                }
                Toggle("隐藏线程", isOn: Binding(
                    get: { t.hidden },
                    set: { hidden in
                        updateThread({ $0.thread.hidden = hidden }) { try await $0.setHidden(threadID, hidden) }
                    }
                ))
            } else {
                LabeledContent("状态") { StatusBadge(status: t.status) }
                if t.hidden {
                    Label("已隐藏（线程用自己的 token 调用时会自动取消隐藏）", systemImage: "eye.slash")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            LabeledContent("项目", value: t.projectName)
            LabeledContent("最近修改") {
                SourceLine(date: t.updatedAt, actor: t.updatedBy, byUser: t.updatedByUser, threadNames: names)
            }
        }

        Section {
            if d.todos.isEmpty, !editing {
                Text("没有待办").foregroundStyle(.tertiary)
            }
            ForEach(d.todos) { todo in
                TodoRow(todo: todo, editing: editing, onToggle: {
                    setTodoState(todo, todo.state.next)
                }, onEditText: {
                    edit = EditRequest(title: "待办", initial: todo.text, allowEmpty: false) { value in
                        updateTodo(todo, local: { $0.text = value }) { try await $0.updateTodo(thread: threadID, todo: todo.id, text: value) }
                    }
                }, onSetState: { state in
                    setTodoState(todo, state)
                })
                .swipeActions(edge: .trailing) {
                    if editing {
                        Button("删除", systemImage: "trash", role: .destructive) { removeTodo(todo) }
                    }
                }
            }
            if editing {
                HStack {
                    TextField("新待办", text: $newTodo)
                        .focused($newTodoFocused)
                        .submitLabel(.done)
                        .onSubmit(addTodo)
                    Button("添加", systemImage: "plus.circle.fill", action: addTodo)
                        .labelStyle(.iconOnly)
                        .disabled(newTodo.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        } header: {
            Text("待办（\(t.todosDone)/\(t.todosTotal)）")
        } footer: {
            if editing { Text("点圆圈切换状态（待办 → 进行中 → 完成），点文字修改，左滑删除。") }
        }

        Section("最近变更") {
            if d.events.isEmpty {
                Text("没有记录").foregroundStyle(.tertiary)
            }
            ForEach(d.events) { event in
                EventRow(event: event, threadNames: names)
            }
        }
    }

    // MARK: - Data

    private func load() async {
        guard let api else { return }
        do {
            detail = try await api.thread(threadID)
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

    /// Optimistic change: apply locally, call the server, roll back on failure.
    /// On success the server's object replaces the local one and the event list is reloaded.
    private func perform(_ local: (inout ThreadDetail) -> Void, remote: @escaping @MainActor (LitmusAPI) async throws -> (inout ThreadDetail) -> Void) {
        guard let api, var d = detail else { return }
        let before = d
        local(&d)
        detail = d
        Task {
            do {
                let apply = try await remote(api)
                if var current = detail {
                    apply(&current)
                    detail = current
                }
                await load()
            } catch {
                detail = before
                if !model.handle(error) { alert = error.localizedDescription }
            }
        }
    }

    private func updateThread(_ local: (inout ThreadDetail) -> Void, remote: @escaping @MainActor (LitmusAPI) async throws -> ThreadItem) {
        perform(local) { api in
            let thread = try await remote(api)
            return { $0.thread = thread }
        }
    }

    private func updateTodo(_ todo: Todo, local: @escaping (inout Todo) -> Void, remote: @escaping @MainActor (LitmusAPI) async throws -> TodoResult) {
        perform({ d in
            if let i = d.todos.firstIndex(where: { $0.id == todo.id }) { local(&d.todos[i]) }
        }) { api in
            let result = try await remote(api)
            return { d in
                if let i = d.todos.firstIndex(where: { $0.id == result.todo.id }) { d.todos[i] = result.todo }
                d.thread = result.thread
            }
        }
    }

    private func setTodoState(_ todo: Todo, _ state: TodoState) {
        guard state != todo.state else { return }
        updateTodo(todo, local: { $0.state = state }) { try await $0.updateTodo(thread: threadID, todo: todo.id, state: state) }
    }

    private func removeTodo(_ todo: Todo) {
        perform({ d in
            d.todos.removeAll { $0.id == todo.id }
        }) { api in
            let result = try await api.removeTodo(thread: threadID, todo: todo.id)
            return { $0.thread = result.thread }
        }
    }

    private func addTodo() {
        let text = newTodo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        newTodo = ""
        newTodoFocused = true
        let placeholderID = "pending-\(UUID().uuidString)"
        perform({ d in
            let position = (d.todos.map(\.position).max() ?? 0) + 1
            d.todos.append(Todo(id: placeholderID, threadId: threadID, text: text, state: .todo, position: position, createdAt: Date(), updatedAt: Date()))
        }) { api in
            let result = try await api.addTodo(thread: threadID, text: text)
            return { d in
                if let i = d.todos.firstIndex(where: { $0.id == placeholderID }) { d.todos[i] = result.todo }
                d.thread = result.thread
            }
        }
    }
}

private struct TodoRow: View {
    let todo: Todo
    let editing: Bool
    let onToggle: () -> Void
    let onEditText: () -> Void
    let onSetState: (TodoState) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if editing {
                    Button(action: onToggle) {
                        Image(systemName: todo.state.symbol)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("切换状态，当前：\(Formatting.stateLabel(todo.state))")
                } else {
                    Image(systemName: todo.state.symbol)
                        .accessibilityLabel(Formatting.stateLabel(todo.state))
                }
            }
            .foregroundStyle(todo.state.color)
            .font(.title3)

            if editing {
                Button(action: onEditText) {
                    Text(todo.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Text(todo.text)
                    .strikethrough(todo.state == .done, color: .secondary)
                    .foregroundStyle(todo.state == .done ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if todo.state == .doing, !editing {
                Text("进行中").font(.caption).foregroundStyle(.orange)
            }
        }
        .opacity(todo.id.hasPrefix("pending-") ? 0.5 : 1)
        .contextMenu {
            if editing {
                ForEach(TodoState.editable, id: \.self) { state in
                    Button(Formatting.stateLabel(state), systemImage: state.symbol) { onSetState(state) }
                        .disabled(state == todo.state)
                }
            }
        }
    }
}

private struct EventRow: View {
    let event: ChangeEvent
    let threadNames: [String: String]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(Formatting.actionLabel(event.action)).font(.subheadline.weight(.medium))
                Spacer()
                Text(Formatting.absolute(event.createdAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(Formatting.actor(event.actor, threadNames: threadNames))
                .font(.caption)
                .foregroundStyle(event.actorIsUser ? Color.accentColor : .secondary)
            if !event.before.isEmpty || !event.after.isEmpty {
                Text(change)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
    }

    private var change: String {
        if event.before.isEmpty { return event.after }
        if event.after.isEmpty { return event.before + " → （删除）" }
        return "\(event.before) → \(event.after)"
    }
}
