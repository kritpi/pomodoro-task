//
//  HistoryView.swift
//  pomodoro-task
//

import SwiftData
import SwiftUI

/// The Floating Panel's History pane: every Pomodoro, newest first.
///
/// Read-only by design — History is the work journal, and entries are written
/// once at completion (CONTEXT.md).
struct HistoryView: View {
    let store: DataStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if store.historyEntries.isEmpty {
                    Text("No Pomodoros yet. Completed focus sessions land here.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                } else {
                    ForEach(HistoryRowModel.rows(from: store.historyEntries)) { row in
                        if let heading = row.dayHeading {
                            Text(heading)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .textCase(.uppercase)
                                .padding(.top, 2)
                        }

                        HistoryRow(row: row)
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

/// One History row with the context it needs to read as a Pomodoro in a
/// sequence rather than a standalone task.
///
/// Deliberately outside the view so the ordering logic — which is easy to get
/// backwards against a newest-first list — can be exercised directly.
struct HistoryRowModel: Identifiable {
    let entry: HistoryEntry

    /// Progress at this Task's previous Pomodoro, for the `50% → 70%` display.
    let previousProgress: Int?

    /// True when the row above is the same Task, so its title can recede.
    let isRepeatOfNewer: Bool

    /// Set on the first row of each calendar day.
    let dayHeading: String?

    var id: PersistentIdentifier { entry.persistentModelID }

    /// Decorates a flat, newest-first entry list. Computed from entries already
    /// in memory — no extra query.
    static func rows(from entries: [HistoryEntry]) -> [HistoryRowModel] {
        entries.enumerated().map { index, entry in
            // The list runs newest first, so a Task's chronologically *earlier*
            // Pomodoros are further down.
            let older = entries.dropFirst(index + 1)
            let previousForTask = older.first { $0.taskTitleSnapshot == entry.taskTitleSnapshot }
            let nextNewer = index > 0 ? entries[index - 1] : nil

            return HistoryRowModel(
                entry: entry,
                previousProgress: previousForTask?.progressPercent,
                isRepeatOfNewer: nextNewer?.taskTitleSnapshot == entry.taskTitleSnapshot,
                dayHeading: dayHeading(at: index, in: entries)
            )
        }
    }

    /// A heading on the first entry of each calendar day.
    private static func dayHeading(at index: Int, in entries: [HistoryEntry]) -> String? {
        let day = entries[index].completedAt
        let calendar = Calendar.current

        if index > 0, calendar.isDate(entries[index - 1].completedAt, inSameDayAs: day) {
            return nil
        }

        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}

private struct HistoryRow: View {
    let row: HistoryRowModel

    private var entry: HistoryEntry { row.entry }

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            // Marks the row as one completed Focus Session. Without it a run of
            // rows sharing a task title reads as duplicate tasks.
            Text("🍅")
                .font(.caption)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    // The title as it read at completion time. A deleted or
                    // renamed Task still shows what it was called then (ADR
                    // 0003). Dimmed when the row above is the same Task, so a
                    // sequence reads as one task progressing.
                    Text(entry.taskTitleSnapshot ?? "No task")
                        .font(.callout)
                        .foregroundStyle(titleStyle)
                        .lineLimit(1)

                    Spacer()

                    progressLabel

                    Text(entry.completedAt, format: timestampFormat)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }

                if !entry.note.isEmpty {
                    Text(.renderedNote(entry.note))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.25), in: .rect(cornerRadius: 6))
    }

    private var titleStyle: HierarchicalShapeStyle {
        if entry.taskTitleSnapshot == nil { return .secondary }
        return row.isRepeatOfNewer ? .tertiary : .primary
    }

    /// Shows Progress as movement where the Task has an earlier Pomodoro, so the
    /// journal reads as advancement rather than a series of unrelated figures.
    @ViewBuilder
    private var progressLabel: some View {
        if let progress = entry.progressPercent {
            HStack(spacing: 2) {
                if let previous = row.previousProgress, previous != progress {
                    Text("\(previous)% →")
                        .foregroundStyle(.tertiary)
                }

                Text("\(progress)%")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            .monospacedDigit()
        }
    }

    /// Time of day within a day group; the day itself comes from the heading.
    private var timestampFormat: Date.FormatStyle {
        .dateTime.hour().minute()
    }
}
