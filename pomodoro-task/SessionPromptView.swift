//
//  SessionPromptView.swift
//  pomodoro-task
//

import SwiftUI

/// Shown when a Focus Session with an Active Task completes: how far along is
/// the Task, and what's worth remembering before the break.
struct SessionPromptView: View {
    let prompt: PendingPrompt
    let onSubmit: (Int, String) -> Void
    let onDismiss: () -> Void

    @State private var progress: Double = 0
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("🍅 Pomodoro complete")
                    .font(.headline)

                Text(prompt.taskTitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Progress")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text("\(Int(progress))%")
                        .font(.caption)
                        .monospacedDigit()
                }

                Slider(value: $progress, in: 0...100, step: 5)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Notes — blockers, next steps")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // Plain text, raw markdown as typed. Rendered read-only in
                // History; no live formatting while typing (ADR 0004).
                TextEditor(text: $note)
                    .font(.callout)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: 92)
                    .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 6))
            }

            HStack {
                Text("Markdown is saved as typed")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("Skip", action: onDismiss)
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Save") {
                    onSubmit(Int(progress), note)
                }
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
    }
}
