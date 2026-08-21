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

    /// The just-completed Pomodoro awaiting Progress and a note, or `nil` when
    /// no prompt is showing.
    private(set) var pendingPrompt: PendingPrompt?

    /// Asks the panel to open on the prompt. Set by the composition root.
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

        // An open prompt holds a reference to the Task it credited. Drop it
        // rather than leave a deleted model reachable — the prompt stays usable
        // and its Pomodoro stays counted, it just no longer has a Task to
        // advance. Its History entry keeps the title snapshot (ADR 0003).
        if pendingPrompt?.task === task {
            pendingPrompt?.task = nil
        }

        store.deleteTask(task)
    }

    // MARK: - End-of-session prompt

    /// Credits the Task active *at this moment* — not the one active when the
    /// Session started, and never a split (CONTEXT.md).
    ///
    /// The History entry is written straight away rather than held until the
    /// prompt is submitted. A finished Pomodoro is earned, and losing it because
    /// the panel was dismissed would be worse than an entry with no note. The
    /// prompt fills in Progress and the note afterwards.
    private func recordCompletedPomodoro() {
        let creditedTask = activeTask
        let entry = store.recordPomodoro(task: creditedTask, progressPercent: nil, note: "")

        // The prompt only appears for a Session that had an Active Task — there
        // is nothing to attribute Progress to otherwise (CONTEXT.md).
        guard let creditedTask else { return }

        pendingPrompt = PendingPrompt(
            entry: entry,
            task: creditedTask,
            taskTitle: creditedTask.title,
            // Opens where the Task actually is, so a second Pomodoro nudges
            // Progress forward instead of re-entering it from zero.
            initialProgress: creditedTask.progressPercent ?? 0,
            previousNote: creditedTask.lastNote
        )
        onPromptRequested?()
    }

    /// Saves the Progress and note against the Pomodoro that triggered the
    /// prompt — the entry captured at completion, so switching the Active Task
    /// while the prompt is open cannot redirect the credit.
    func submitPrompt(progressPercent: Int, note: String) {
        guard let pendingPrompt else { return }

        store.completePrompt(
            for: pendingPrompt.entry,
            task: pendingPrompt.task,
            progressPercent: progressPercent,
            note: note
        )
        self.pendingPrompt = nil
    }

    /// Closes the prompt without Progress or a note. The Pomodoro itself is
    /// already recorded and still counts.
    func dismissPrompt() {
        pendingPrompt = nil
    }
}

/// A completed Pomodoro waiting on the end-of-session prompt.
struct PendingPrompt {
    /// Already persisted; the prompt updates it in place.
    let entry: HistoryEntry

    /// The Task this Pomodoro credited, whose Progress and last note the prompt
    /// advances. Cleared if that Task is deleted while the prompt is open.
    var task: TaskItem?

    /// Snapshotted so the prompt keeps naming the Task it credited even if the
    /// Active Task changes underneath it — or the Task is deleted.
    let taskTitle: String

    /// Where the slider opens: the Task's Progress as it stood before this
    /// Pomodoro.
    let initialProgress: Int

    /// The Task's previous note, shown read-only as context. The editor itself
    /// starts empty, since a note describes *this* Session.
    let previousNote: String
}
