//
//  HistoryView.swift
//  pomodoro-task
//

import SwiftUI

/// The Floating Panel's History pane: every Pomodoro, newest first.
///
/// Read-only by design — History is the work journal, and entries are written
/// once at completion (CONTEXT.md).
struct HistoryView: View {
    let store: DataStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if store.historyEntries.isEmpty {
                    Text("No Pomodoros yet. Completed focus sessions land here.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                } else {
                    ForEach(store.historyEntries) { entry in
                        HistoryRow(entry: entry)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The pane container fixes the height; both panes fill the same box so
        // switching between them cannot resize the panel, which is measured once
        // per open.
        .frame(maxHeight: .infinity)
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                // The title as it read at completion time. A deleted or renamed
                // Task still shows what it was called then (ADR 0003).
                Text(entry.taskTitleSnapshot ?? "No task")
                    .font(.callout)
                    .foregroundStyle(entry.taskTitleSnapshot == nil ? .secondary : .primary)
                    .lineLimit(1)

                Spacer()

                if let progress = entry.progressPercent {
                    Text("\(progress)%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Text(entry.completedAt, format: timestampFormat)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }

            if !entry.note.isEmpty {
                Text(renderedNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.25), in: .rect(cornerRadius: 6))
    }

    /// Today's Pomodoros show a time; older ones show a date, since "14:32" on
    /// its own is meaningless three days later.
    private var timestampFormat: Date.FormatStyle {
        Calendar.current.isDateInToday(entry.completedAt)
            ? .dateTime.hour().minute()
            : .dateTime.month(.abbreviated).day().hour().minute()
    }

    /// Renders the note's markdown read-only (ADR 0004).
    ///
    /// `inlineOnlyPreservingWhitespace` keeps the note's line breaks and applies
    /// inline styling — bold, italic, code, links. The `.full` syntax would
    /// interpret headings and lists but flattens everything into one paragraph
    /// when handed to `Text`, which reads far worse for a multi-line note. Block
    /// markers like `##` therefore stay literal.
    ///
    /// Falls back to the raw string if the note isn't valid markdown, so a note
    /// is never lost to a parse error.
    private var renderedNote: AttributedString {
        (try? AttributedString(
            markdown: entry.note,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(entry.note)
    }
}
