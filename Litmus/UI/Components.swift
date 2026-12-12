import SwiftUI

extension ThreadStatus {
    var color: Color {
        switch self {
        case .active: .green
        case .blocked: .red
        case .done: .gray
        case .unknown: .secondary
        }
    }

    var symbol: String {
        switch self {
        case .active: "circle.fill"
        case .blocked: "exclamationmark.octagon.fill"
        case .done: "checkmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }
}

extension TodoState {
    var symbol: String {
        switch self {
        case .todo: "circle"
        case .doing: "circle.lefthalf.filled"
        case .done: "checkmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }

    var color: Color {
        switch self {
        case .todo: .secondary
        case .doing: .orange
        case .done: .green
        case .unknown: .secondary
        }
    }

    /// Next state when tapping the checkbox: todo → doing → done → todo.
    var next: TodoState {
        switch self {
        case .todo: .doing
        case .doing: .done
        case .done, .unknown: .todo
        }
    }
}

struct StatusBadge: View {
    let status: ThreadStatus

    var body: some View {
        Label(Formatting.statusLabel(status), systemImage: status.symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(status.color)
            .labelStyle(.titleAndIcon)
    }
}

/// "3/5" with a small progress ring.
struct TodoProgress: View {
    let done: Int
    let total: Int

    var body: some View {
        HStack(spacing: 4) {
            Gauge(value: Double(done), in: 0 ... Double(max(total, 1))) {}
                .gaugeStyle(.accessoryCircularCapacity)
                .scaleEffect(0.4)
                .frame(width: 18, height: 18)
            Text("\(done)/\(total)")
                .monospacedDigit()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityLabel("待办 \(done)/\(total)")
    }
}

/// "3 分钟前 · 我（iOS）" with a pencil when the change came from the iOS app.
struct SourceLine: View {
    let date: Date
    let actor: String
    let byUser: Bool
    var threadNames: [String: String] = [:]

    var body: some View {
        HStack(spacing: 4) {
            if byUser {
                Image(systemName: "pencil")
            }
            Text("\(Formatting.relative(date)) · \(Formatting.actor(actor, threadNames: threadNames))")
        }
        .font(.caption)
        .foregroundStyle(byUser ? Color.accentColor : .secondary)
    }
}

/// Sheet for editing one text value. Single-line uses a TextField, multi-line a TextEditor.
struct TextEditSheet: View {
    let title: String
    let multiline: Bool
    var allowEmpty = true
    let onSave: (String) -> Void

    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(title: String, initial: String, multiline: Bool = false, allowEmpty: Bool = true, onSave: @escaping (String) -> Void) {
        self.title = title
        self.multiline = multiline
        self.allowEmpty = allowEmpty
        self.onSave = onSave
        _text = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            Form {
                if multiline {
                    TextEditor(text: $text)
                        .frame(minHeight: 280)
                        .font(.body.monospaced())
                } else {
                    TextField(title, text: $text, axis: .vertical)
                        .lineLimit(1 ... 6)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(multiline ? text : text.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(!allowEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// What a sheet is editing.
struct EditRequest: Identifiable {
    let id = UUID()
    let title: String
    let initial: String
    var multiline = false
    var allowEmpty = true
    let save: (String) -> Void
}

extension View {
    func editSheet(_ request: Binding<EditRequest?>) -> some View {
        sheet(item: request) { r in
            TextEditSheet(title: r.title, initial: r.initial, multiline: r.multiline, allowEmpty: r.allowEmpty, onSave: r.save)
        }
    }

    /// Alert for a failed change; the message is the error description.
    func errorAlert(_ message: Binding<String?>) -> some View {
        alert("操作失败", isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }

    /// The pencil toggle in the navigation bar.
    func editToggle(_ editing: Binding<Bool>) -> some View {
        toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    withAnimation { editing.wrappedValue.toggle() }
                } label: {
                    Image(systemName: editing.wrappedValue ? "pencil.circle.fill" : "pencil")
                }
                .accessibilityLabel(editing.wrappedValue ? "完成编辑" : "编辑")
            }
        }
    }
}

/// A row that, in edit mode, shows a pencil and opens an editor when tapped.
struct EditableRow<Content: View>: View {
    let editing: Bool
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        if editing {
            Button(action: action) {
                HStack(alignment: .firstTextBaseline) {
                    content
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "pencil")
                        .foregroundStyle(Color.accentColor)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }
}
