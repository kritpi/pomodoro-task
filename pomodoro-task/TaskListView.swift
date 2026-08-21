//
//  TaskListView.swift
//  pomodoro-task
//

import SwiftData
import SwiftUI

/// The Floating Panel's Task pane: add, rename, complete, delete, and choose the
/// Active Task.
struct TaskListView: View {
    let store: DataStore
    let coordinator: SessionCoordinator

    @State private var newTaskTitle = ""
    @State private var newTaskEstimate = 1
    @State private var showsCompleted = false
    @State private var renamingTaskID: PersistentIdentifier?

    var body: some View {
        VStack(spacing: 8) {
            newTaskField

            // The scroller absorbs whatever height the pane container gives it,
            // so the panel's window geometry stays stable as Tasks come and go —
            // the window is sized once per open, and a list that grew the
            // content would clip instead of resizing it.
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(store.openTasks) { task in
                        row(for: task)
                    }

                    if showsCompleted {
                        ForEach(store.completedTasks) { task in
                            row(for: task)
                        }
                    }

                    if store.openTasks.isEmpty && !showsCompleted {
                        Text("No tasks — a Session without one is untracked.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                    }
                }
            }
            .frame(maxHeight: .infinity)

            if !store.completedTasks.isEmpty {
                Button {
                    showsCompleted.toggle()
                } label: {
                    Label(
                        showsCompleted
                            ? "Hide completed (\(store.completedTasks.count))"
                            : "Show completed (\(store.completedTasks.count))",
                        systemImage: showsCompleted ? "chevron.down" : "chevron.right"
                    )
                    .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var newTaskField: some View {
        HStack(spacing: 6) {
            TextField("New task", text: $newTaskTitle)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addTask)

            Stepper(value: $newTaskEstimate, in: 1...99) {
                Text("\(newTaskEstimate) 🍅")
                    .font(.caption)
                    .monospacedDigit()
            }
            .fixedSize()

            Button("Add", action: addTask)
                .disabled(trimmedNewTitle.isEmpty)
        }
    }

    private func row(for task: TaskItem) -> some View {
        TaskRow(
            task: task,
            isActive: task === coordinator.activeTask,
            isRenaming: renamingTaskID == task.persistentModelID,
            onToggleActive: { coordinator.toggleActive(task) },
            onToggleCompleted: { coordinator.toggleCompleted(task) },
            onBeginRename: { renamingTaskID = task.persistentModelID },
            onCommitRename: { newTitle in
                coordinator.rename(task, to: newTitle)
                renamingTaskID = nil
            },
            onDelete: {
                if renamingTaskID == task.persistentModelID { renamingTaskID = nil }
                coordinator.delete(task)
            }
        )
    }

    private var trimmedNewTitle: String {
        newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func addTask() {
        guard !trimmedNewTitle.isEmpty else { return }

        store.addTask(title: trimmedNewTitle, estimatedPomodoros: newTaskEstimate)
        newTaskTitle = ""
        newTaskEstimate = 1
    }
}

/// One Task. Click to make it Active, click again to go untracked; double-click
/// the title to rename.
private struct TaskRow: View {
    let task: TaskItem
    let isActive: Bool
    let isRenaming: Bool
    let onToggleActive: () -> Void
    let onToggleCompleted: () -> Void
    let onBeginRename: () -> Void
    let onCommitRename: (String) -> Void
    let onDelete: () -> Void

    @State private var isHovering = false
    @State private var draftTitle = ""

    /// A Task may exceed its estimate; the count is never capped and the
    /// estimate is never quietly raised to match (CONTEXT.md).
    private var isOverrun: Bool {
        task.completedPomodoros > task.estimatedPomodoros
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onToggleCompleted) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
            }
            .buttonStyle(.plain)
            .help(task.isCompleted ? "Reopen task" : "Mark complete")

            if isRenaming {
                TextField("Task title", text: $draftTitle)
                    .textFieldStyle(.roundedBorder)
                    .font(.callout)
                    .onSubmit { onCommitRename(draftTitle) }
                    .onAppear { draftTitle = task.title }
            } else {
                Text(task.title)
                    .font(.callout)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Progress and the Pomodoro count sit side by side and are never
            // merged into one bar or reconciled with each other (CONTEXT.md).
            HStack(spacing: 4) {
                Text("\(task.completedPomodoros)/\(task.estimatedPomodoros)")
                    .foregroundStyle(isOverrun ? .orange : .secondary)
                    .help(isOverrun ? "Over the original estimate" : "Completed of estimated Pomodoros")

                if let progress = task.progressPercent {
                    Text("·")
                        .foregroundStyle(.quaternary)

                    Text("\(progress)%")
                        .foregroundStyle(.secondary)
                        .help("Your last assessment of how done this task is")
                }
            }
            .font(.caption)
            .monospacedDigit()

            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(isHovering ? 1 : 0)
            .help("Delete task")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isActive ? Color.accentColor.opacity(0.18) : .clear)
        )
        .contentShape(.rect)
        // Ordered before the single-tap gesture so a double-click renames
        // instead of toggling the Active Task twice.
        .onTapGesture(count: 2, perform: onBeginRename)
        .onTapGesture(perform: onToggleActive)
        .onHover { isHovering = $0 }
    }
}
