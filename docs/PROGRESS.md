# Progress Log

## Milestone 1: Core Timer Engine & Menu Bar UI — implemented, pending on-device verification

**Status:** Code complete and builds cleanly (`xcodebuild` — `BUILD SUCCEEDED`, no warnings from project code). Not yet confirmed running correctly in a live Xcode session (see Open Issue below).

### What was built

- [`pomodoro-task/TimerManager.swift`](pomodoro-task/TimerManager.swift) — `@Observable` Pomodoro state machine.
  - `SessionType` enum: `.focus` (25m, 🍅), `.shortBreak` (5m, ☕️), `.longBreak` (15m, 🎉).
  - Timestamp-based countdown: stores `targetEndTime: Date?` on `start()` and recomputes `remainingSeconds` from it every second (via a `Timer.publish` tick used only as a UI refresh signal), instead of naively decrementing a counter. Keeps the countdown accurate across app/system sleep or timer throttling.
  - Controls: `start()`, `pause()`, `skip()`, `reset()`.
  - Cycle logic: after 4 completed focus sessions, the next break is `.longBreak` instead of `.shortBreak`; cycle count resets after a long break.
  - Daily/lifetime completed-Pomodoro counters, persisted via `UserDefaults` (daily count rolls over based on calendar day). **Skip does not increment these counters** — only a session that counts down to 0 naturally does.
- [`pomodoro-task/MenuBarView.swift`](pomodoro-task/MenuBarView.swift) — the `.window`-style dropdown: session label, large monospaced countdown, "Session X of 4" + daily/lifetime counts, Start/Pause · Skip · Reset buttons, and a Quit button (needed since the app has no Dock menu).
- [`pomodoro-task/App.swift`](pomodoro-task/App.swift) — new `@main` entry point using `MenuBarExtra(.window style)`. Menu bar label shows live `🍅 24:59`-style text with `.monospacedDigit()` so digit width doesn't jitter.
- Removed the default template's `pomodoro_taskApp.swift` and `ContentView.swift` (superseded by the above).
- `project.pbxproj`: added `INFOPLIST_KEY_LSUIElement = YES` to both Debug and Release configs so the app runs as a background agent with no Dock icon. Verified `true` in the built `.app`'s `Info.plist`.

### Design decisions confirmed during planning

- Menu bar status item shows emoji + live `mm:ss`, not emoji-only.
- Skip advances the state machine but does **not** count toward completed-Pomodoro totals.
- Old `WindowGroup`/`ContentView` boilerplate was removed rather than left in place, since `MenuBarExtra` fully replaces it.

### Open issue — needs user verification in Xcode

Running the app from Xcode logged:

```
Unable to re-register with Process Instance Registry, error: Error Domain=NSCocoaErrorDomain Code=4097
"connection to service named com.apple.linkd.autoShortcut"
UserInfo={NSDebugDescription=connection to service named com.apple.linkd.autoShortcut}
```

Working theory: this is a benign macOS system-log line from the Shortcuts "auto shortcut" suggestion service (`linkd`), commonly seen for `LSUIElement` / menu-bar-only apps that have no Dock icon for `linkd` to register against — not necessarily a crash or a bug in this code. **Not yet confirmed** whether the 🍅 menu bar icon actually appeared and the app kept running, or whether it crashed/failed to launch. Next step once confirmed:
- If harmless: no action needed, just noise to ignore.
- If it correlates with a real crash: capture the fuller console output (any `Fatal error:` or Swift stack trace nearby) and debug from there.

### Verification still needed

- [ ] Confirm menu bar icon appears and app stays running (see Open Issue above).
- [ ] Click the icon → dropdown opens with countdown/session/controls.
- [ ] Start ticks the countdown and live-updates the menu bar label; Pause freezes it; Reset returns to 25:00; Skip jumps to Short Break without changing counters.
- [ ] After 4 completed focus sessions, break becomes Long Break (🎉).
- [ ] Quit button terminates the app.
- [ ] No Dock icon appears while running.
- [ ] Countdown stays accurate after the Mac sleeps/wakes mid-session.

### Next up

Phase 2 per [CLAUDE.md](CLAUDE.md): task CRUD with estimated Pomodoro counts, end-of-session progress/notes prompt, switching active task mid-session, completed-task history log — plus moving persistence from ad-hoc `UserDefaults` counters to a proper SwiftData-backed data layer.
