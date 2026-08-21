//
//  DataStore.swift
//  pomodoro-task
//

import Foundation
import Observation
import SwiftData
import os

/// Owns the SwiftData stack and every read and write the app performs.
///
/// Keeping queries here means the timer layer never imports SwiftData and the
/// views never assemble predicates, per the layering in CLAUDE.md.
@Observable
@MainActor
final class DataStore {
    /// Pomodoros completed since midnight.
    ///
    /// A cache of the History query below, not a second source of truth — it is
    /// recomputed from History after every write, never incremented on its own
    /// (ADR 0001). It exists so SwiftUI has something observable to read.
    private(set) var dailyPomodoroCount = 0

    /// Lifetime Pomodoros. Same caching arrangement as `dailyPomodoroCount`.
    private(set) var lifetimePomodoroCount = 0

    /// Open Tasks, newest first — the default contents of the Task list.
    private(set) var openTasks: [TaskItem] = []

    /// Completed Tasks, hidden behind a disclosure toggle so they stay out of
    /// the picker by default (CONTEXT.md).
    private(set) var completedTasks: [TaskItem] = []

    /// Every Pomodoro, most recent first.
    ///
    /// Never rendered as a list (ADR 0007) — held for counting and for dating a
    /// Task's work in its detail view.
    private(set) var historyEntries: [HistoryEntry] = []

    @ObservationIgnored let container: ModelContainer

    private let logger = Logger(subsystem: "amp2q.pomodoro-task", category: "DataStore")

    private var context: ModelContext { container.mainContext }

    /// - Parameter inMemory: Use a throwaway store instead of the on-disk one.
    ///   SwiftUI previews pass `true` so they don't write into real history.
    init(inMemory: Bool = false) {
        let schema = Schema([TaskItem.self, HistoryEntry.self])

        do {
            if inMemory {
                container = try ModelContainer(
                    for: schema,
                    configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                )
            } else {
                container = try ModelContainer(for: schema)
            }
        } catch {
            // A menu bar timer that refuses to launch is worse than one that
            // forgets. Fall back to memory so the timer still works, and say so
            // loudly rather than silently discarding the user's history.
            logger.error("Could not open the persistent store (\(error.localizedDescription)). Falling back to in-memory storage — this session's tasks and history will not be saved.")
            container = try! ModelContainer(
                for: schema,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
        }

        refreshCounts()
        refreshTasks()
        refreshHistory()
        migrateToTaskCentricModel()
    }

    /// Divides notes folded together from separate log entries during migration.
    private static let noteSeparator = "\n\n---\n\n"

    /// Brings stores written before the task-centric model up to date (ADR 0007).
    ///
    /// Runs at startup and is idempotent — each step only touches records still
    /// missing the thing it supplies, so a second launch does nothing.
    private func migrateToTaskCentricModel() {
        let tasks = openTasks + completedTasks
        var didChange = false

        // 1. Every Task needs a stable identity before anything can link to it.
        for task in tasks where task.taskID == nil {
            task.taskID = UUID()
            didChange = true
        }

        // 2. Link existing entries to their Task. Matching on the title snapshot
        //    is the fragile lookup ADR 0006 warns about, used once here because
        //    entries written before identities existed have no better handle. A
        //    Task renamed since simply finds no match and is left alone, which
        //    loses a session date rather than attaching a wrong one.
        for entry in historyEntries where entry.taskID == nil {
            guard let snapshot = entry.taskTitleSnapshot,
                  let match = tasks.first(where: { $0.title == snapshot }) else { continue }

            entry.taskID = match.taskID
            didChange = true
        }

        // 3. Fold each Task's old per-entry notes into its living note.
        //    "One living note" means only the latest would otherwise survive;
        //    merging instead means nothing written is silently discarded, and
        //    the user can prune by hand.
        for task in tasks {
            let carried = historyEntries
                .filter { $0.taskID != nil && $0.taskID == task.taskID }
                .sorted { $0.completedAt > $1.completedAt }
                .map(\.note)
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

            // Compare whole segments, not substrings: a short note like "no"
            // is contained in a longer one like "no2" without being the same
            // note, and substring matching silently drops it.
            let existing = Set(
                task.note
                    .components(separatedBy: Self.noteSeparator)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            )
            let missing = carried.filter {
                !existing.contains($0.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            guard !missing.isEmpty else { continue }

            let merged = ([task.note] + missing)
                .filter { !$0.isEmpty }
                .joined(separator: Self.noteSeparator)

            task.note = merged
            didChange = true
        }

        // 4. A Task already completed before `completedAt` existed has no
        //    finish date; fall back to its last Pomodoro so the Done pane can
        //    order it, and to creation if it never had one.
        for task in tasks where task.isCompleted && task.completedAt == nil {
            let lastWorked = historyEntries
                .filter { $0.taskID != nil && $0.taskID == task.taskID }
                .map(\.completedAt)
                .max()

            task.completedAt = lastWorked ?? task.createdAt
            didChange = true
        }

        guard didChange else { return }

        save()
        refreshTasks()
        refreshHistory()
    }

    // MARK: - Pomodoro counts

    /// Recomputes both counts from History.
    ///
    /// Every History entry is one completed Pomodoro, so the lifetime total is
    /// just the row count and the daily total is a date-filtered count — no
    /// stored counter to keep in step, and the daily figure rolls over at
    /// midnight with no scheduled reset (ADR 0001).
    ///
    /// Called after every write. A long-running app that crosses midnight
    /// without completing a Pomodoro keeps yesterday's figure on screen until
    /// the next one lands, which is a display lag of no consequence.
    func refreshCounts() {
        let startOfToday = Calendar.current.startOfDay(for: .now)

        lifetimePomodoroCount = count(FetchDescriptor<HistoryEntry>())
        dailyPomodoroCount = count(
            FetchDescriptor<HistoryEntry>(
                predicate: #Predicate { $0.completedAt >= startOfToday }
            )
        )
    }

    // MARK: - Tasks

    /// Reloads the cached Task lists. Called after every write, for the same
    /// reason as `refreshCounts` — SwiftUI needs observable properties to read.
    func refreshTasks() {
        openTasks = fetch(
            FetchDescriptor<TaskItem>(
                predicate: #Predicate { !$0.isCompleted },
                sortBy: [SortDescriptor(\TaskItem.createdAt, order: .reverse)]
            )
        )
        // Done is about when work *finished*, so it orders by completion rather
        // than creation.
        completedTasks = fetch(
            FetchDescriptor<TaskItem>(
                predicate: #Predicate { $0.isCompleted },
                sortBy: [SortDescriptor(\TaskItem.completedAt, order: .reverse)]
            )
        )
    }

    @discardableResult
    func addTask(title: String, estimatedPomodoros: Int) -> TaskItem {
        let task = TaskItem(title: title, estimatedPomodoros: estimatedPomodoros)
        context.insert(task)
        save()
        refreshTasks()
        return task
    }

    func deleteTask(_ task: TaskItem) {
        // History entries keep their title snapshots and are untouched by this
        // (ADR 0003) — only the Task's own completed count goes with it.
        context.delete(task)
        save()
        refreshTasks()
    }

    /// Persists in-place edits to a Task (rename, estimate change, completion
    /// toggle), which SwiftData tracks on the model object itself.
    func saveChanges() {
        save()
        refreshTasks()
    }

    // MARK: - History

    /// Records one completed Pomodoro and credits its Task, in a single save so
    /// the entry and the Task's count commit together (ADR 0006).
    @discardableResult
    func recordPomodoro(task: TaskItem?, progressPercent: Int?) -> HistoryEntry {
        let entry = HistoryEntry(
            taskID: task?.taskID,
            taskTitleSnapshot: task?.title,
            progressPercent: progressPercent
        )
        context.insert(entry)
        task?.completedPomodoros += 1
        save()
        refreshCounts()
        refreshTasks()
        refreshHistory()
        return entry
    }

    /// Fills in the Progress and note the end-of-session prompt collected.
    ///
    /// The entry is written the moment the Pomodoro completes, so the count can
    /// never be lost by dismissing the prompt; this fills in the rest while the
    /// prompt is still on screen. It is not a licence to rewrite History later —
    /// whether a past entry can be edited after the fact is still an open
    /// question.
    /// Persists an edit to a Task's Progress and living note.
    ///
    /// Unlike the prompt-only write it replaces, this is callable any time —
    /// the Task detail view is reachable from the roster, not just in the
    /// seconds after a Session ends (ADR 0007).
    func updateTask(_ task: TaskItem, progressPercent: Int, note: String) {
        task.progressPercent = progressPercent
        task.note = note
        save()
        refreshTasks()
    }

    /// Marks a Task done or reopens it, keeping `completedAt` in step so the
    /// Done pane can order by when work actually finished.
    func setCompleted(_ task: TaskItem, _ isCompleted: Bool) {
        task.isCompleted = isCompleted
        task.completedAt = isCompleted ? .now : nil
        save()
        refreshTasks()
    }

    /// How much work a Task has absorbed, for the summary line in its detail
    /// view.
    ///
    /// A summary rather than a list of dates: a per-session log is exactly what
    /// the task-centric model exists to get away from (ADR 0007).
    func sessionSummary(for task: TaskItem) -> SessionSummary {
        guard let taskID = task.taskID else {
            return SessionSummary(pomodoros: 0, days: 0, lastWorked: nil)
        }

        let entries = historyEntries.filter { $0.taskID == taskID }
        let days = Set(entries.map { Calendar.current.startOfDay(for: $0.completedAt) })

        return SessionSummary(
            pomodoros: entries.count,
            days: days.count,
            lastWorked: entries.map(\.completedAt).max()
        )
    }

    /// Reloads the cached History list, newest first.
    func refreshHistory() {
        historyEntries = fetch(
            FetchDescriptor<HistoryEntry>(
                sortBy: [SortDescriptor(\HistoryEntry.completedAt, order: .reverse)]
            )
        )
    }

    // MARK: - Plumbing

    private func fetch<T>(_ descriptor: FetchDescriptor<T>) -> [T] {
        do {
            return try context.fetch(descriptor)
        } catch {
            logger.error("Fetch failed for \(String(describing: T.self)): \(error.localizedDescription)")
            return []
        }
    }

    private func count<T>(_ descriptor: FetchDescriptor<T>) -> Int {
        do {
            return try context.fetchCount(descriptor)
        } catch {
            logger.error("Count failed for \(String(describing: T.self)): \(error.localizedDescription)")
            return 0
        }
    }

    private func save() {
        do {
            try context.save()
        } catch {
            logger.error("Save failed: \(error.localizedDescription)")
        }
    }
}

/// How much work a Task has absorbed, summarised rather than enumerated.
struct SessionSummary {
    let pomodoros: Int
    let days: Int
    let lastWorked: Date?

    var isEmpty: Bool { pomodoros == 0 }
}
