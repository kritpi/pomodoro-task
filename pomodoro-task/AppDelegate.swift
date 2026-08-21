//
//  AppDelegate.swift
//  pomodoro-task
//

import AppKit
import SwiftUI

/// Composition root. Owns the timer, the hotkeys, the Menu Bar Item, and the
/// Floating Panel, and wires them to each other.
///
/// The app is AppKit-driven rather than `MenuBarExtra`-driven because the Menu
/// Bar Item has to open a separate, unanchored window instead of its own
/// dropdown — see ADR 0002.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var dataStore: DataStore?
    private var timerManager: TimerManager?
    private var hotKeyManager: HotKeyManager?
    private var statusItemController: StatusItemController?
    private var panelController: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Belt and braces alongside INFOPLIST_KEY_LSUIElement: no Dock icon, no
        // menu bar, but still able to activate and own a key window.
        NSApp.setActivationPolicy(.accessory)

        let dataStore = DataStore()
        let timerManager = TimerManager()

        // Steps 4-5 replace this with the Active Task and the end-of-session
        // prompt; for now every Pomodoro is recorded as untracked so the
        // daily/lifetime counts are live.
        timerManager.onPomodoroCompleted = {
            dataStore.recordPomodoro(task: nil, progressPercent: nil, note: "")
        }

        let panelController = PanelController(
            rootView: PanelRootView(manager: timerManager, store: dataStore)
        )

        let statusItemController = StatusItemController(manager: timerManager)
        statusItemController.onClick = { panelController.toggle() }

        let hotKeyManager = HotKeyManager()
        hotKeyManager.onAction = { action in
            switch action {
            case .toggleStartPause:
                timerManager.isRunning ? timerManager.pause() : timerManager.start()
            case .skip:
                timerManager.skip()
            case .reset:
                timerManager.reset()
            case .togglePanel:
                panelController.toggle()
            }
        }

        self.dataStore = dataStore
        self.timerManager = timerManager
        self.panelController = panelController
        self.statusItemController = statusItemController
        self.hotKeyManager = hotKeyManager
    }
}
