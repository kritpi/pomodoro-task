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
            task.isCompleted = false
            store.saveChanges()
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
        task.isCompleted.toggle()

        // A completed Task shouldn't stay active, but completing it must not
        // disturb a running Session — it just becomes untracked.
        if task.isCompleted, task === activeTask {
            activeTask = nil
        }

        store.saveChanges()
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
        store.deleteTask(task)
    }

    /// Credits the Task active *at this moment* — not the one active when the
    /// Session started, and never a split (CONTEXT.md).
    ///
    /// Step 5 routes this through the end-of-session prompt when there is an
    /// Active Task; until then every Pomodoro is written straight through with
    /// no Progress or note.
    private func recordCompletedPomodoro() {
        store.recordPomodoro(task: activeTask, progressPercent: nil, note: "")
    }
}
