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

    /// Every Pomodoro, most recent first — the History pane's contents.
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
        backfillTaskProgressFromHistory()
    }

    /// Seeds `progressPercent`/`lastNote` on Tasks written before Progress lived
    /// on the Task, so their next prompt opens where they actually are rather
    /// than back at zero.
    ///
    /// Naturally idempotent: it only touches Tasks whose Progress is still nil,
    /// and filling one makes it non-nil. A Task with no logged Progress simply
    /// stays nil and costs one lookup per launch.
    ///
    /// Matching by title snapshot is the fragile lookup ADR 0006 exists to
    /// avoid, and is used here only because a one-time bridge has no better
    /// handle. A Task renamed since its entries were written finds no match and
    /// is left alone — the same outcome as no backfill at all, never a wrong one.
    private func backfillTaskProgressFromHistory() {
        let stale = (openTasks + completedTasks).filter { $0.progressPercent == nil }
        guard !stale.isEmpty else { return }

        var didChange = false

        for task in stale {
            let match = historyEntries.first {
                $0.taskTitleSnapshot == task.title && $0.progressPercent != nil
            }
            guard let match else { continue }

            task.progressPercent = match.progressPercent
            if task.lastNote.isEmpty {
                let lastNoted = historyEntries.first {
                    $0.taskTitleSnapshot == task.title && !$0.note.isEmpty
                }
                task.lastNote = lastNoted?.note ?? ""
            }
            didChange = true
        }

        guard didChange else { return }

        save()
        refreshTasks()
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
        let byNewest = [SortDescriptor(\TaskItem.createdAt, order: .reverse)]

        openTasks = fetch(
            FetchDescriptor<TaskItem>(
                predicate: #Predicate { !$0.isCompleted },
                sortBy: byNewest
            )
        )
        completedTasks = fetch(
            FetchDescriptor<TaskItem>(
                predicate: #Predicate { $0.isCompleted },
                sortBy: byNewest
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
    func recordPomodoro(task: TaskItem?, progressPercent: Int?, note: String) -> HistoryEntry {
        let entry = HistoryEntry(
            taskTitleSnapshot: task?.title,
            progressPercent: progressPercent,
            note: note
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
    /// - Parameter task: the Task credited at completion, or `nil` if the Session
    ///   was untracked or the Task has since been deleted. Its current Progress
    ///   and last note advance with the entry, in the same save.
    func completePrompt(
        for entry: HistoryEntry,
        task: TaskItem?,
        progressPercent: Int,
        note: String
    ) {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        entry.progressPercent = progressPercent
        entry.note = trimmedNote

        // History records what Progress *was* at this Pomodoro; the Task carries
        // what it *is* now, which is what the next prompt opens on.
        task?.progressPercent = progressPercent
        if !trimmedNote.isEmpty {
            task?.lastNote = trimmedNote
        }

        save()
        refreshHistory()
        refreshTasks()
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
