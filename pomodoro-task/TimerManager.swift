//
//  TimerManager.swift
//  pomodoro-task
//

import Combine
import Foundation

enum SessionType {
    case focus
    case shortBreak
    case longBreak

    var duration: TimeInterval {
        switch self {
        case .focus: 25 * 60
        case .shortBreak: 5 * 60
        case .longBreak: 15 * 60
        }
    }

    var emoji: String {
        switch self {
        case .focus: "🍅"
        case .shortBreak: "☕️"
        case .longBreak: "🎉"
        }
    }

    var label: String {
        switch self {
        case .focus: "Focus"
        case .shortBreak: "Short Break"
        case .longBreak: "Long Break"
        }
    }
}

@Observable
final class TimerManager {
    private static let dailyCountKey = "TimerManager.dailyCompletedCount"
    private static let lifetimeCountKey = "TimerManager.lifetimeCompletedCount"
    private static let dailyCountDateKey = "TimerManager.dailyCompletedCount.date"
    private static let focusSessionsPerCycle = 4

    private(set) var currentSession: SessionType = .focus
    private(set) var remainingSeconds: Int
    private(set) var isRunning = false
    private(set) var completedFocusSessions = 0
    private(set) var dailyCompletedCount: Int
    private(set) var lifetimeCompletedCount: Int

    /// Wall-clock instant the running countdown will hit zero. Recomputing
    /// `remainingSeconds` from this each tick (instead of decrementing it)
    /// keeps the countdown accurate across sleep or timer throttling.
    private var targetEndTime: Date?
    private var tickCancellable: AnyCancellable?
    private let defaults: UserDefaults

    var formattedTime: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        remainingSeconds = Int(SessionType.focus.duration)
        lifetimeCompletedCount = defaults.integer(forKey: Self.lifetimeCountKey)

        let calendar = Calendar.current
        if let storedDate = defaults.object(forKey: Self.dailyCountDateKey) as? Date,
           calendar.isDateInToday(storedDate) {
            dailyCompletedCount = defaults.integer(forKey: Self.dailyCountKey)
        } else {
            dailyCompletedCount = 0
        }

        tickCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func start() {
        guard !isRunning else { return }
        let endTime = Date().addingTimeInterval(TimeInterval(remainingSeconds))
        targetEndTime = endTime
        isRunning = true
        updateRemainingSeconds(from: endTime)
    }

    func pause() {
        guard isRunning else { return }
        if let targetEndTime {
            updateRemainingSeconds(from: targetEndTime)
        }
        targetEndTime = nil
        isRunning = false
    }

    func skip() {
        targetEndTime = nil
        isRunning = false
        advanceToNextSession(countsAsCompleted: false)
    }

    func reset() {
        targetEndTime = nil
        isRunning = false
        remainingSeconds = Int(currentSession.duration)
    }

    private func tick() {
        guard isRunning, let targetEndTime else { return }
        updateRemainingSeconds(from: targetEndTime)
        if remainingSeconds == 0 {
            self.targetEndTime = nil
            isRunning = false
            advanceToNextSession(countsAsCompleted: true)
        }
    }

    private func updateRemainingSeconds(from endTime: Date) {
        remainingSeconds = max(0, Int(ceil(endTime.timeIntervalSinceNow)))
    }

    private func advanceToNextSession(countsAsCompleted: Bool) {
        switch currentSession {
        case .focus:
            completedFocusSessions += 1
            if countsAsCompleted {
                recordCompletedFocusSession()
            }
            currentSession = completedFocusSessions.isMultiple(of: Self.focusSessionsPerCycle)
                ? .longBreak
                : .shortBreak
        case .shortBreak:
            currentSession = .focus
        case .longBreak:
            completedFocusSessions = 0
            currentSession = .focus
        }
        remainingSeconds = Int(currentSession.duration)
    }

    private func recordCompletedFocusSession() {
        let calendar = Calendar.current
        let storedDate = defaults.object(forKey: Self.dailyCountDateKey) as? Date
        if let storedDate, calendar.isDateInToday(storedDate) {
            dailyCompletedCount += 1
        } else {
            dailyCompletedCount = 1
            defaults.set(Date(), forKey: Self.dailyCountDateKey)
        }
        lifetimeCompletedCount += 1

        defaults.set(dailyCompletedCount, forKey: Self.dailyCountKey)
        defaults.set(lifetimeCompletedCount, forKey: Self.lifetimeCountKey)
    }
}
