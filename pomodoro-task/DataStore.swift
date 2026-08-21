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

    @ObservationIgnored let container: ModelContainer

    private let logger = Logger(subsystem: "amp2q.pomodoro-task", category: "DataStore")

    private var context: ModelContext { container.mainContext }

    init() {
        let schema = Schema([TaskItem.self, HistoryEntry.self])

        do {
            container = try ModelContainer(for: schema)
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

    /// Tasks for the picker, newest first. Completed Tasks are excluded by
    /// default — selecting one as Active reopens it (CONTEXT.md).
    func tasks(includingCompleted: Bool = false) -> [TaskItem] {
        var descriptor = FetchDescriptor<TaskItem>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        if !includingCompleted {
            descriptor.predicate = #Predicate { !$0.isCompleted }
        }
        return fetch(descriptor)
    }

    @discardableResult
    func addTask(title: String, estimatedPomodoros: Int) -> TaskItem {
        let task = TaskItem(title: title, estimatedPomodoros: estimatedPomodoros)
        context.insert(task)
        save()
        return task
    }

    func deleteTask(_ task: TaskItem) {
        // History entries keep their title snapshots and are untouched by this
        // (ADR 0003) — only the Task's own completed count goes with it.
        context.delete(task)
        save()
    }

    /// Persists in-place edits to a Task (rename, estimate change, completion
    /// toggle), which SwiftData tracks on the model object itself.
    func saveChanges() {
        save()
    }

    // MARK: - History

    /// Records one completed Pomodoro and credits its Task, in a single save so
    /// the entry and the Task's count commit together (ADR 0006).
    func recordPomodoro(task: TaskItem?, progressPercent: Int?, note: String) {
        let entry = HistoryEntry(
            taskTitleSnapshot: task?.title,
            progressPercent: progressPercent,
            note: note
        )
        context.insert(entry)
        task?.completedPomodoros += 1
        save()
        refreshCounts()
    }

    /// Every Pomodoro, most recent first.
    func history() -> [HistoryEntry] {
        fetch(
            FetchDescriptor<HistoryEntry>(
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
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
