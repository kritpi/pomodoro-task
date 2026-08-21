//
//  HistoryEntry.swift
//  pomodoro-task
//

import Foundation
import SwiftData

/// One completed Pomodoro — a Focus Session that counted down to zero naturally.
///
/// Append-only, and **never shown as a list**. It exists to count: every entry
/// is one Pomodoro, so the row count is the lifetime total and a date-filtered
/// count is the daily total (ADR 0001). It also dates a Task's work for the
/// session summary in its detail view. Skipped Sessions, reset Sessions, and
/// Breaks are never recorded (ADR 0007).
///
/// The type keeps the name `HistoryEntry` although "History" has left the
/// ubiquitous language — renaming a `@Model` is a schema migration whose risk
/// isn't worth the tidiness. Treat the name as legacy.
@Model
final class HistoryEntry {
    /// Which Task this Pomodoro was for — `nil` when the Session was untracked.
    ///
    /// Identity rather than title, so the link survives renaming the Task
    /// (ADR 0007). Backfilled at startup for entries written before it existed.
    var taskID: UUID?

    /// The Task's title as it read at completion time, or `nil` if untracked.
    ///
    /// No longer how an entry finds its Task — that's `taskID` now. It survives
    /// only so an entry orphaned by deleting its Task stays identifiable rather
    /// than becoming anonymous.
    var taskTitleSnapshot: String?

    var completedAt: Date

    /// Progress as it stood at this Pomodoro, so a Task's advancement can be
    /// reconstructed. `nil` when untracked.
    var progressPercent: Int?

    /// Legacy: notes now live on the Task as one living document.
    ///
    /// Retained, unwritten, purely so the migration that folds these into
    /// `TaskItem.note` can't lose them if it misfires. Removed in a follow-up
    /// once migration is confirmed against real data.
    var note: String

    init(
        taskID: UUID? = nil,
        taskTitleSnapshot: String? = nil,
        completedAt: Date = .now,
        progressPercent: Int? = nil,
        note: String = ""
    ) {
        self.taskID = taskID
        self.taskTitleSnapshot = taskTitleSnapshot
        self.completedAt = completedAt
        self.progressPercent = progressPercent
        self.note = note
    }
}
