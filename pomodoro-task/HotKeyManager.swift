//
//  HotKeyManager.swift
//  pomodoro-task
//

import Carbon.HIToolbox
import Foundation
import os

/// A system-wide shortcut the app claims, whether or not it is focused.
///
/// Raw values are the `EventHotKeyID.id` the Carbon callback dispatches on, so
/// they must stay stable and non-zero.
enum HotKeyAction: UInt32, CaseIterable {
    case toggleStartPause = 1
    case skip = 2
    case reset = 3
    case togglePanel = 4

    /// Carbon virtual key code (`kVK_*`), which is layout-independent — `⌥⇧P`
    /// stays on the same physical key under a Dvorak or AZERTY layout.
    var keyCode: Int {
        switch self {
        case .toggleStartPause: kVK_ANSI_P
        case .skip: kVK_ANSI_S
        case .reset: kVK_ANSI_R
        case .togglePanel: kVK_Space
        }
    }

    /// Carbon modifier mask. Every shortcut is `⌥⇧`-prefixed; see ADR 0005.
    var modifiers: Int { optionKey | shiftKey }

    /// Used only in log messages when registration fails.
    var displayName: String {
        switch self {
        case .toggleStartPause: "⌥⇧P (start/pause)"
        case .skip: "⌥⇧S (skip)"
        case .reset: "⌥⇧R (reset)"
        case .togglePanel: "⌥⇧Space (toggle panel)"
        }
    }
}

/// Registers the app's global hotkeys and reports presses through `onAction`.
///
/// Uses Carbon's `RegisterEventHotKey`, which asks the window server to reserve
/// one specific combo and call back only on that combo. The alternative —
/// `NSEvent.addGlobalMonitorForEvents` — observes every keystroke system-wide
/// and so requires Accessibility trust, which a sandboxed process can never
/// obtain; it would register successfully and then silently never fire. See
/// ADR 0005. This is the only file in the project that touches Carbon.
final class HotKeyManager {
    /// Called on the main thread when a registered combo is pressed.
    var onAction: ((HotKeyAction) -> Void)?

    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?
    private let logger = Logger(subsystem: "amp2q.pomodoro-task", category: "HotKeyManager")

    /// Four-char code identifying this app's hotkeys to the Carbon event system.
    fileprivate static let signature: OSType = Array("pmdr".utf8)
        .reduce(OSType(0)) { ($0 << 8) + OSType($1) }

    init() {
        installEventHandler()
        for action in HotKeyAction.allCases {
            register(action)
        }
    }

    deinit {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        // The callback is a C function pointer and cannot capture, so `self` is
        // threaded through as unretained user data. Safe because the handler is
        // removed in `deinit`, before `self` can dangle.
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        if status != noErr {
            logger.error("Failed to install hotkey event handler (OSStatus \(status)). No global shortcuts will fire.")
        }
    }

    private func register(_ action: HotKeyAction) {
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.rawValue)
        var ref: EventHotKeyRef?

        let status = RegisterEventHotKey(
            UInt32(action.keyCode),
            UInt32(action.modifiers),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        guard status == noErr, let ref else {
            // Most often means macOS or another app already owns the combo.
            // Hotkeys are hardcoded this phase, so the fallback is a log line
            // rather than a remapping prompt.
            logger.error("Could not register \(action.displayName, privacy: .public) (OSStatus \(status)) — the combo may already be claimed by another app.")
            return
        }

        hotKeyRefs.append(ref)
    }
}

/// Carbon dispatches this on the main run loop, so `onAction` always runs on the
/// main thread.
private let hotKeyEventHandler: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )

    guard status == noErr,
          hotKeyID.signature == HotKeyManager.signature,
          let action = HotKeyAction(rawValue: hotKeyID.id) else {
        return OSStatus(eventNotHandledErr)
    }

    let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    manager.onAction?(action)
    return noErr
}
