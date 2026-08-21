//
//  TimerPaneView.swift
//  pomodoro-task
//

import SwiftUI

/// The Floating Panel's timer pane: current Session, countdown, cycle position,
/// Pomodoro counts, and the transport controls.
struct TimerPaneView: View {
    let manager: TimerManager
    let store: DataStore
    let coordinator: SessionCoordinator

    private var sessionInCycle: Int {
        manager.completedFocusSessions % 4 + 1
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("\(manager.currentSession.emoji) \(manager.currentSession.label)")
                    .font(.headline)

                Text(manager.formattedTime)
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .monospacedDigit()

                Text(coordinator.activeTask?.title ?? "Untracked session")
                    .font(.callout)
                    .foregroundStyle(coordinator.activeTask == nil ? .tertiary : .secondary)
                    .lineLimit(1)
            }

            VStack(spacing: 2) {
                Text("Session \(sessionInCycle) of 4")
                Text("Today: \(store.dailyPomodoroCount) 🍅 · Lifetime: \(store.lifetimePomodoroCount)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    manager.isRunning ? manager.pause() : manager.start()
                } label: {
                    Image(systemName: manager.isRunning ? "pause.fill" : "play.fill")
                        .frame(width: 28, height: 24)
                }
                .keyboardShortcut(.space, modifiers: [])
                .help(manager.isRunning ? "Pause (⌥⇧P)" : "Start (⌥⇧P)")

                Button {
                    manager.skip()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .frame(width: 28, height: 24)
                }
                .help("Skip (⌥⇧S)")

                Button {
                    manager.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 28, height: 24)
                }
                .help("Reset (⌥⇧R)")

                #if DEBUG
                Button {
                    manager.fastForwardToEnd()
                } label: {
                    Image(systemName: "forward.frame.fill")
                        .frame(width: 28, height: 24)
                }
                .help("Debug: jump to the end of this session, counting it as completed")
                #endif
            }
            .buttonStyle(.bordered)
        }
    }
}

#Preview {
    let manager = TimerManager()
    let store = DataStore(inMemory: true)
    return TimerPaneView(
        manager: manager,
        store: store,
        coordinator: SessionCoordinator(timerManager: manager, store: store)
    )
        .padding(20)
        .frame(width: 420)
}
