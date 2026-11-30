import LockInCore
import SwiftUI

struct SettingsView: View {
    let store: FocusStore
    @State private var newTitle = ""
    @FocusState private var newFieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Add a priority…", text: $newTitle)
                    .focused($newFieldFocused)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)

            Divider()

            if store.focuses.isEmpty {
                ContentUnavailableView(
                    "No priorities",
                    systemImage: "lock.open",
                    description: Text("Add what you want to lock in on.")
                )
            } else {
                List {
                    ForEach(store.focuses) { focus in
                        FocusRow(
                            focus: focus,
                            isActive: focus.id == store.state.activeID,
                            onRename: { store.rename(focus.id, to: $0) },
                            onDelete: { store.remove(focus.id) }
                        )
                    }
                    .onMove { store.move(fromOffsets: $0, toOffset: $1) }
                }
            }

            if let error = store.lastError {
                Text("Couldn't write log: \(error)")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(8)
            }
        }
        .frame(minWidth: 380, minHeight: 280)
        .onAppear { newFieldFocused = true }
    }

    private func add() {
        if store.add(title: newTitle) != nil { newTitle = "" }
        newFieldFocused = true
    }
}

private struct FocusRow: View {
    let focus: Focus
    let isActive: Bool
    let onRename: (String) -> Void
    let onDelete: () -> Void

    @State private var draft: String
    @FocusState private var editing: Bool

    init(focus: Focus, isActive: Bool, onRename: @escaping (String) -> Void, onDelete: @escaping () -> Void) {
        self.focus = focus
        self.isActive = isActive
        self.onRename = onRename
        self.onDelete = onDelete
        _draft = State(initialValue: focus.title)
    }

    var body: some View {
        HStack {
            Image(systemName: isActive ? "lock.fill" : "circle")
                .foregroundStyle(isActive ? Color.accentColor : .secondary)
                .frame(width: 18)
            TextField("Priority", text: $draft)
                .textFieldStyle(.plain)
                .focused($editing)
                .onSubmit(commit)
                .onChange(of: editing) { _, isEditing in
                    if !isEditing { commit() }
                }
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Remove")
        }
        .padding(.vertical, 2)
    }

    /// Log a rename only when the user finishes editing, not per keystroke.
    private func commit() {
        let cleaned = draft.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if cleaned.isEmpty {
            draft = focus.title // empty edit reverts; use trash to remove
        } else if cleaned != focus.title {
            onRename(cleaned)
            draft = cleaned
        }
    }
}
