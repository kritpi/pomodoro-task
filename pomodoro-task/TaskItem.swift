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
        isCompleted: Bool = false,
        createdAt: Date = .now
    ) {
        self.title = title
        self.estimatedPomodoros = estimatedPomodoros
        self.completedPomodoros = completedPomodoros
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}
