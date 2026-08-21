//
//  TaskItem.swift
//  pomodoro-task
//

import Foundation
import SwiftData

/// A unit of work being tracked — the app's central entity.
///
/// A Task owns everything durable about the work: its estimate, the Pomodoros
/// spent on it, how done it is, and a single living note. The per-Pomodoro log
/// exists only to count and to date those Pomodoros (ADR 0007).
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

    /// Pomodoros credited to this Task, stored rather than derived from the log
    /// so a rename can't reset it (ADR 0006).
    var completedPomodoros: Int

    /// How done the Task is, 0-100, as last assessed — `nil` until first set.
    /// Task state that the log samples at each Pomodoro, never reconciled with
    /// `completedPomodoros`.
    var progressPercent: Int?

    /// The Task's living note: blockers, next steps, whatever is worth keeping.
    ///
    /// One document per Task, edited over time rather than a new note per
    /// Session — what matters is the *current* state of the work, not a series
    /// of stale snapshots (ADR 0007). Raw markdown as typed, rendered read-only
    /// on display (ADR 0004).
    ///
    /// `originalName` migrates the column this replaces in place, so notes
    /// written before the Task owned them survive untouched.
    @Attribute(originalName: "lastNote") var note: String = ""

    /// Set only by an explicit user action — never inferred from Progress
    /// reaching 100% or the count reaching the estimate.
    var isCompleted: Bool

    /// When the Task was marked done; cleared if it is reopened. Orders the Done
    /// pane, which is about when work *finished*, not when it started.
    var completedAt: Date?

    var createdAt: Date

    /// Stable identity for linking log entries to this Task.
    ///
    /// Optional only so stores written before it existed migrate without a
    /// mapping model; `DataStore` assigns one to every Task at startup. Entries
    /// link by this rather than by title so the link survives a rename — the
    /// reason ADR 0007 supersedes ADR 0003's snapshot-as-link.
    var taskID: UUID?

    init(
        title: String,
        estimatedPomodoros: Int = 1,
        completedPomodoros: Int = 0,
        progressPercent: Int? = nil,
        note: String = "",
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        createdAt: Date = .now,
        taskID: UUID = UUID()
    ) {
        self.title = title
        self.estimatedPomodoros = estimatedPomodoros
        self.completedPomodoros = completedPomodoros
        self.progressPercent = progressPercent
        self.note = note
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.taskID = taskID
    }
}
