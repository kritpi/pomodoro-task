//
//  TaskRosterView.swift
//  pomodoro-task
//

import SwiftUI

/// The Floating Panel's task list — Active or Done.
///
/// Replaces the old split of a Tasks picker beside a History log: a Task is now
/// the record, so finished work stays here rather than becoming a separate log
/// (ADR 0007).
struct TaskRosterView: View {
    let store: DataStore
    let coordinator: SessionCoordinator
    let showsCompleted: Bool

    @State private var newTaskTitle = ""
    @State private var newTaskEstimate = 1

    private var tasks: [TaskItem] {
        showsCompleted ? store.completedTasks : store.openTasks
    }

    var body: some View {
        VStack(spacing: 8) {
            if !showsCompleted {
                newTaskField
            }

            // The scroller absorbs whatever height the pane container gives it,
            // so the panel's geometry stays stable as Tasks come and go — the
            // window is sized once per open.
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(tasks) { task in
                        TaskRow(
                            task: task,
                            isActive: task === coordinator.activeTask,
                            onActivate: { coordinator.toggleActive(task) },
                            onOpen: { coordinator.open(task) },
                            onToggleCompleted: { coordinator.toggleCompleted(task) },
                            onDelete: { coordinator.delete(task) }
                        )
                    }

                    if tasks.isEmpty {
                        Text(emptyMessage)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var emptyMessage: String {
        showsCompleted
            ? "Nothing finished yet. Completed tasks land here."
            : "No tasks — a Session without one is untracked."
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

/// One Task. Clicking the row opens its detail; ▶ makes it the Active Task.
private struct TaskRow: View {
    let task: TaskItem
    let isActive: Bool
    let onActivate: () -> Void
    let onOpen: () -> Void
    let onToggleCompleted: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false
    @State private var isConfirmingDelete = false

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

            // Activation is its own control rather than a click on the row,
            // which now opens the Task instead.
            Button(action: onActivate) {
                Image(systemName: isActive ? "pause.circle.fill" : "play.circle")
                    .foregroundStyle(isActive ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .help(isActive ? "Stop tracking this task" : "Make this the active task")

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.callout)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(1)

                if !task.note.isEmpty {
                    // A hint that there's something written, without turning the
                    // row into the note itself.
                    Text(task.note.replacingOccurrences(of: "\n", with: " "))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Progress and the Pomodoro count sit side by side and are never
            // merged into one bar or reconciled with each other (CONTEXT.md).
            HStack(spacing: 4) {
                Text("\(task.completedPomodoros)/\(task.estimatedPomodoros)")
                    .foregroundStyle(isOverrun ? .orange : .secondary)
                    .help(isOverrun ? "Over the original estimate" : "Completed of estimated Pomodoros")

                if let progress = task.progressPercent {
                    Text("·").foregroundStyle(.quaternary)
                    Text("\(progress)%").foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            .monospacedDigit()

            Button {
                // Deleting a Task with work against it is destructive to the
                // record, so it can't happen on a stray click. Completing, not
                // deleting, is how a Task is finished (CONTEXT.md).
                if task.completedPomodoros > 0 {
                    isConfirmingDelete = true
                } else {
                    onDelete()
                }
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(isHovering ? 1 : 0)
            .help("Delete task")
            .confirmationDialog(
                "Delete “\(task.title)”?",
                isPresented: $isConfirmingDelete
            ) {
                Button("Delete", role: .destructive, action: onDelete)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Its \(task.completedPomodoros) Pomodoros stay in your totals, but the task and its notes are gone.")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isActive ? Color.accentColor.opacity(0.18) : .clear)
        )
        .contentShape(.rect)
        .onTapGesture(perform: onOpen)
        .onHover { isHovering = $0 }
    }
}
