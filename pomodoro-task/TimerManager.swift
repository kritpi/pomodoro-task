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
    private static let focusSessionsPerCycle = 4

    private(set) var currentSession: SessionType = .focus
    private(set) var remainingSeconds: Int
    private(set) var isRunning = false
    private(set) var completedFocusSessions = 0

    /// Called when a Focus Session counts down to zero naturally — i.e. one
    /// completed Pomodoro. Skipped and reset Sessions do not fire it, and
    /// neither do Breaks.
    ///
    /// A callback rather than a direct write keeps this layer free of
    /// persistence: `TimerManager` never imports SwiftData and does not know
    /// what an Active Task is.
    var onPomodoroCompleted: (() -> Void)?

    /// Wall-clock instant the running countdown will hit zero. Recomputing
    /// `remainingSeconds` from this each tick (instead of decrementing it)
    /// keeps the countdown accurate across sleep or timer throttling.
    private var targetEndTime: Date?
    private var tickCancellable: AnyCancellable?

    var formattedTime: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    init() {
        remainingSeconds = Int(SessionType.focus.duration)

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

    #if DEBUG
    /// Jumps straight to the end of the current Session, exactly as if it had
    /// counted down naturally — a Focus Session fast-forwarded this way *is* a
    /// completed Pomodoro and fires `onPomodoroCompleted`.
    ///
    /// This is the difference from `skip()`, which advances the state machine
    /// without crediting anything. Fast-forward exists to reach end-of-session
    /// behavior without waiting 25 minutes, so it has to take the same path a
    /// real completion does.
    ///
    /// Debug builds only: in a release build it would be a one-click way to
    /// inflate your own Pomodoro counts, which defeats the point of counting.
    /// It works whether or not the Session is currently running.
    func fastForwardToEnd() {
        targetEndTime = nil
        isRunning = false
        remainingSeconds = 0
        advanceToNextSession(countsAsCompleted: true)
    }
    #endif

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
                onPomodoroCompleted?()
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

}
