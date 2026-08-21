//
//  TaskDetailView.swift
//  pomodoro-task
//

import SwiftUI

/// A Task's own screen: what it is, how far along, and its living note.
///
/// This *is* the end-of-session prompt — finishing a Pomodoro opens exactly this
/// view rather than a separate one-shot form, so a note can be fixed any time
/// and not only in the seconds after a timer ends (ADR 0007).
struct TaskDetailView: View {
    let task: TaskItem
    let summary: SessionSummary
    let onSave: (Int, String) -> Void
    let onClose: () -> Void

    /// True when opened by a completing Pomodoro rather than from the roster.
    let isSessionEnd: Bool

    @State private var progress: Double = 0
    @State private var note = ""
    @State private var isEditingNote = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            progressControl

            noteSection

            footer
        }
        .onAppear {
            progress = Double(task.progressPercent ?? 0)
            note = task.note
            // A finished Pomodoro means there is something to write down, so go
            // straight to the editor. Opening from the roster is usually to read.
            isEditingNote = isSessionEnd
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .keyboardShortcut(.escape, modifiers: [])
            .help("Back to tasks")

            VStack(alignment: .leading, spacing: 2) {
                if isSessionEnd {
                    Text("🍅 Pomodoro complete")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(task.title)
                    .font(.headline)
                    .lineLimit(1)
            }

            Spacer()

            Text("\(task.completedPomodoros)/\(task.estimatedPomodoros)")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(
                    task.completedPomodoros > task.estimatedPomodoros ? .orange : .secondary
                )
        }
    }

    private var progressControl: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Progress")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                if let previous = task.progressPercent, Int(progress) != previous {
                    Text("\(previous)% →")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }

                Text("\(Int(progress))%")
                    .font(.caption)
                    .monospacedDigit()
            }

            Slider(value: $progress, in: 0...100, step: 5)
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Notes — blockers, next steps")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(isEditingNote ? "Preview" : "Edit") {
                    isEditingNote.toggle()
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if isEditingNote {
                // Raw markdown as typed, no live conversion (ADR 0004).
                TextEditor(text: $note)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: 132)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 6))
            } else {
                ScrollView {
                    if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("No notes yet.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        MarkdownNote(text: note)
                            .font(.callout)
                    }
                }
                .frame(height: 132)
                .padding(6)
                .background(.quaternary.opacity(0.25), in: .rect(cornerRadius: 6))
            }
        }
    }

    private var footer: some View {
        HStack {
            if !summary.isEmpty {
                Text(summaryText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Button("Save") {
                onSave(Int(progress), note)
            }
            .keyboardShortcut(.return, modifiers: .command)
        }
    }

    /// A summary, never a list of dates — a per-session log is exactly what the
    /// task-centric model exists to avoid.
    private var summaryText: String {
        var parts = ["\(summary.pomodoros) 🍅"]

        if summary.days > 1 {
            parts.append("over \(summary.days) days")
        }
        if let last = summary.lastWorked {
            parts.append("last \(last.formatted(.dateTime.month(.abbreviated).day()))")
        }

        return parts.joined(separator: " · ")
    }
}
