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

                    // Shows the move, so it's obvious the slider opened where
                    // the Task already was rather than at zero.
                    if Int(progress) != prompt.initialProgress {
                        Text("\(prompt.initialProgress)% →")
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

            VStack(alignment: .leading, spacing: 4) {
                Text("Notes — blockers, next steps")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // Last Session's note, read-only. The editor below starts empty
                // because a note describes the Session that just ended, but
                // seeing what you last wrote is exactly the context you want
                // while writing the next one.
                if !prompt.previousNote.isEmpty {
                    ScrollView {
                        Text(.renderedNote(prompt.previousNote))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 46)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(.quaternary.opacity(0.25), in: .rect(cornerRadius: 5))
                }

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
        // Seeded here rather than in a `@State` initialiser, which would not
        // re-run when SwiftUI reuses this view for the next Pomodoro's prompt.
        .onAppear { progress = Double(prompt.initialProgress) }
    }
}
