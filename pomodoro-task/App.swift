//
//  App.swift
//  pomodoro-task
//

import SwiftUI

@main
struct pomodoro_taskApp: App {
    @State private var timerManager: TimerManager
    @State private var hotKeyManager: HotKeyManager

    init() {
        let timerManager = TimerManager()
        let hotKeyManager = HotKeyManager()

        hotKeyManager.onAction = { [timerManager] action in
            switch action {
            case .toggleStartPause:
                timerManager.isRunning ? timerManager.pause() : timerManager.start()
            case .skip:
                timerManager.skip()
            case .reset:
                timerManager.reset()
            case .togglePanel:
                // Wired once the Floating Panel exists (ADR 0002).
                break
            }
        }

        _timerManager = State(initialValue: timerManager)
        _hotKeyManager = State(initialValue: hotKeyManager)
    }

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
