//
//  App.swift
//  pomodoro-task
//

import SwiftUI

@main
struct pomodoro_taskApp: App {
    @State private var timerManager = TimerManager()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(manager: timerManager)
        } label: {
            Text("\(timerManager.currentSession.emoji) \(timerManager.formattedTime)")
                .monospacedDigit()
        }
        .menuBarExtraStyle(.window)
    }
}
