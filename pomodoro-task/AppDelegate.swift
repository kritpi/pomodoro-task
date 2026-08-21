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
    private var timerManager: TimerManager?
    private var hotKeyManager: HotKeyManager?
    private var statusItemController: StatusItemController?
    private var panelController: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Belt and braces alongside INFOPLIST_KEY_LSUIElement: no Dock icon, no
        // menu bar, but still able to activate and own a key window.
        NSApp.setActivationPolicy(.accessory)

        let timerManager = TimerManager()
        let panelController = PanelController(rootView: PanelRootView(manager: timerManager))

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

        self.timerManager = timerManager
        self.panelController = panelController
        self.statusItemController = statusItemController
        self.hotKeyManager = hotKeyManager
    }
}
