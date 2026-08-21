//
//  HistoryEntry.swift
//  pomodoro-task
//

import Foundation
import SwiftData

/// One completed Pomodoro — a Focus Session that counted down to zero naturally.
///
/// Append-only and immutable. Skipped Sessions, reset Sessions, and Breaks are
/// never recorded here, so `HistoryEntry.count` *is* the lifetime Pomodoro count
/// (ADR 0001).
@Model
final class HistoryEntry {
    /// The Active Task's title as it read at completion time, or `nil` if the
    /// Session was untracked.
    ///
    /// A snapshot string rather than a relationship, so deleting or renaming the
    /// Task leaves the journal intact — a deleted Task still reads as "Fix login
    /// bug" here instead of collapsing into "No task" (ADR 0003).
    var taskTitleSnapshot: String?

    var completedAt: Date

    /// The user's subjective 0–100 assessment from the end-of-session slider.
    /// `nil` when the Session was untracked, since the prompt only appears for a
    /// Session that had an Active Task.
    var progressPercent: Int?

    /// Raw markdown as typed. Rendered read-only on display (ADR 0004).
    var note: String

    init(
        taskTitleSnapshot: String? = nil,
        completedAt: Date = .now,
        progressPercent: Int? = nil,
        note: String = ""
    ) {
        self.taskTitleSnapshot = taskTitleSnapshot
        self.completedAt = completedAt
        self.progressPercent = progressPercent
        self.note = note
    }
}
