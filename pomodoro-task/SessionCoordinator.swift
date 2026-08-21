//
//  SessionCoordinator.swift
//  pomodoro-task
//

import Foundation
import Observation

/// Holds the Active Task and joins the timer to the data layer.
///
/// This exists so `TimerManager` can stay a pure state machine: the Active Task
/// is a `TaskItem`, a SwiftData model, and CLAUDE.md keeps persistence out of
/// the timer layer. The timer reports that a Pomodoro finished; deciding what it
/// was for, and writing it down, happens here.
@Observable
@MainActor
final class SessionCoordinator {
    /// The Task the in-progress (or about-to-start) Focus Session is for, or
    /// `nil` when the Session is untracked. At most one at a time.
    private(set) var activeTask: TaskItem?

    /// The Task whose detail view should be shown, or `nil` for the roster.
    ///
    /// Set when a Pomodoro completes (the detail view *is* the end-of-session
    /// prompt) and when a Task is opened from the roster — there is no separate
    /// prompt screen (ADR 0007).
    var openTask: TaskItem?

    /// Asks the panel to open. Set by the composition root.
    @ObservationIgnored var onPromptRequested: (() -> Void)?

    @ObservationIgnored private let timerManager: TimerManager
    @ObservationIgnored private let store: DataStore

    init(timerManager: TimerManager, store: DataStore) {
        self.timerManager = timerManager
        self.store = store

        timerManager.onPomodoroCompleted = { [weak self] in
            self?.recordCompletedPomodoro()
        }
    }

    /// Makes `task` the Active Task, or clears it when passed `nil`.
    ///
    /// Selecting a completed Task reopens it — there is no separate reopen
    /// action (CONTEXT.md).
    func activate(_ task: TaskItem?) {
        if let task, task.isCompleted {
            store.setCompleted(task, false)
        }
        activeTask = task
    }

    /// Clicking the Active Task again clears it, which is how a Session is made
    /// untracked without deleting anything.
    func toggleActive(_ task: TaskItem) {
        activate(task === activeTask ? nil : task)
    }

    /// Flips a Task's completion. Always an explicit user action — never
    /// inferred from Progress or from the completed count reaching the estimate
    /// (CONTEXT.md).
    func toggleCompleted(_ task: TaskItem) {
        store.setCompleted(task, !task.isCompleted)

        // A completed Task shouldn't stay active, but completing it must not
        // disturb a running Session — it just becomes untracked.
        if task.isCompleted, task === activeTask {
            activeTask = nil
        }
    }

    func rename(_ task: TaskItem, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        task.title = trimmed
        store.saveChanges()
    }

    /// Deleting the Active Task mid-Session does not block or reset the Session
    /// — it clears the Active Task and the Session carries on untracked, exactly
    /// as if none had been selected (CONTEXT.md).
    func delete(_ task: TaskItem) {
        if task === activeTask {
            activeTask = nil
        }

        // Never leave a deleted model on screen. The log rows it earned survive
        // and keep counting toward the totals — deleting a Task clears the
        // roster, it doesn't disown work already done (ADR 0007).
        if openTask === task {
            openTask = nil
        }

        store.deleteTask(task)
    }

    // MARK: - Session completion

    /// Credits the Task active *at this moment* — not the one active when the
    /// Session started, and never a split (CONTEXT.md).
    ///
    /// The log row is written immediately and unconditionally: a finished
    /// Pomodoro is earned, and it must count whether or not the detail view is
    /// ever opened, let alone saved.
    private func recordCompletedPomodoro() {
        let creditedTask = activeTask
        store.recordPomodoro(task: creditedTask, progressPercent: creditedTask?.progressPercent)

        // The detail view only opens for a Session that had an Active Task —
        // there is nothing to attribute Progress or a note to otherwise.
        guard let creditedTask else { return }

        openTask = creditedTask
        onPromptRequested?()
    }

    /// Opens a Task's detail view from the roster.
    func open(_ task: TaskItem) {
        openTask = task
    }

    /// Returns to the roster.
    func closeDetail() {
        openTask = nil
    }

    /// Saves an edit made in the detail view.
    func save(_ task: TaskItem, progressPercent: Int, note: String) {
        store.updateTask(task, progressPercent: progressPercent, note: note)
    }
}
