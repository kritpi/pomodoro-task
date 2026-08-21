//
//  TaskItem.swift
//  pomodoro-task
//

import Foundation
import SwiftData

/// A unit of work being tracked, with an estimated Pomodoro count.
///
/// Named `TaskItem` rather than `Task` so it doesn't shadow Swift concurrency's
/// `Task` in every file that touches it. "Task" stays the domain term in prose
/// and UI (see CONTEXT.md).
@Model
final class TaskItem {
    var title: String

    /// The user's original guess at how many Pomodoros this needs. Never
    /// auto-adjusted to match actuals.
    var estimatedPomodoros: Int

    /// Set only by an explicit user action — never derived from Progress
    /// reaching 100% or from the completed count reaching the estimate.
    var isCompleted: Bool

    /// How done the Task is, 0-100, as last assessed at an end-of-session
    /// prompt — `nil` until the first Pomodoro is logged against it.
    ///
    /// Genuinely Task state, not a cache of History: CONTEXT.md defines Progress
    /// as "how done *a Task* is", which History merely samples at each Pomodoro.
    /// Keeping it here is also what lets the next prompt open where the Task
    /// actually is instead of back at zero. Never reconciled with
    /// `completedPomodoros` — the two are shown independently.
    var progressPercent: Int?

    /// The most recent note written about this Task, shown read-only as context
    /// in the next end-of-session prompt.
    ///
    /// Defaulted so SwiftData can migrate stores written before this property
    /// existed without a mapping model.
    var lastNote: String = ""

    /// Pomodoros credited to this Task, stored rather than derived from
    /// History.
    ///
    /// History holds only a title *snapshot* (ADR 0003), so counting entries by
    /// title would reset this to zero the moment the Task is renamed. Uncapped —
    /// it may exceed `estimatedPomodoros`, which displays as an overrun. See
    /// ADR 0006.
    var completedPomodoros: Int

    var createdAt: Date

    init(
        title: String,
        estimatedPomodoros: Int = 1,
        completedPomodoros: Int = 0,
        progressPercent: Int? = nil,
        lastNote: String = "",
        isCompleted: Bool = false,
        createdAt: Date = .now
    ) {
        self.title = title
        self.estimatedPomodoros = estimatedPomodoros
        self.completedPomodoros = completedPomodoros
        self.progressPercent = progressPercent
        self.lastNote = lastNote
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}
