//
//  MenuBarView.swift
//  pomodoro-task
//

import SwiftUI

struct MenuBarView: View {
    let manager: TimerManager

    private var sessionInCycle: Int {
        manager.completedFocusSessions % 4 + 1
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("\(manager.currentSession.emoji) \(manager.currentSession.label)")
                    .font(.headline)

                Text(manager.formattedTime)
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }

            VStack(spacing: 2) {
                Text("Session \(sessionInCycle) of 4")
                Text("Today: \(manager.dailyCompletedCount) 🍅 · Lifetime: \(manager.lifetimeCompletedCount)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    manager.isRunning ? manager.pause() : manager.start()
                } label: {
                    Image(systemName: manager.isRunning ? "pause.fill" : "play.fill")
                        .frame(width: 24, height: 24)
                }
                .keyboardShortcut(.space, modifiers: [])

                Button {
                    manager.skip()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .frame(width: 24, height: 24)
                }

                Button {
                    manager.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 24, height: 24)
                }
            }
            .buttonStyle(.bordered)

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 240)
    }
}

#Preview {
    MenuBarView(manager: TimerManager())
}
