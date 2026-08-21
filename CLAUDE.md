# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A minimalist native macOS Menu Bar Pomodoro & task-tracking app for developers: a `MenuBarExtra` status item with an animated tomato-state icon and live countdown, plus a floating Spotlight/Claude-style popover panel for task tracking, progress notes, and session history. The app is a background agent (no Dock icon, no main window) — `Info.plist` must set `LSUIElement = true`.

The codebase currently contains only the default Xcode SwiftUI template (`pomodoro_taskApp.swift` / `ContentView.swift`); the architecture below is the target structure to build toward, not yet implemented.

## Build & Run

This is an Xcode project (`pomodoro-task.xcodeproj`), scheme `pomodoro-task`, target `pomodoro-task`. There is no SPM package manifest and no CLI test runner configured — use `xcodebuild` or Xcode itself.

```bash
xcodebuild -project pomodoro-task.xcodeproj -scheme pomodoro-task -configuration Debug build
```

Run a single test (once a test target exists):

```bash
xcodebuild test -project pomodoro-task.xcodeproj -scheme pomodoro-task -destination 'platform=macOS' -only-testing:pomodoro-taskTests/SomeTestClass/testSomeMethod
```

Open in Xcode for interactive development/debugging:

```bash
open pomodoro-task.xcodeproj
```

- Deployment target: macOS 26.5 (`MACOSX_DEPLOYMENT_TARGET`)
- Swift version: 5.0 (write Swift 5.9+ idioms per the project brief)
- Bundle ID: `amp2q.pomodoro-task`

## Architecture

MVVM with clean separation of three layers:

- **UI layer** — SwiftUI views only: the `MenuBarExtra` status item view and the floating popover panel (task list, timer display, session-end prompt). Views should be dumb renderers of view-model state, no timer or persistence logic.
- **Service/Timer layer** — a `TimerManager` (or similar) owning Pomodoro state machine and countdown logic: 25-min focus / 5-min short break / 15-min long break after every 4th cycle. This layer drives menu bar icon state (🍅 focus, ☕️ short break, 🎉 long break) and exposes Start/Pause/Skip/Reset actions independent of any view.
- **Data layer** — local persistence (SwiftData or equivalent lightweight store) for tasks, completed-Pomodoro counts (lifetime + daily), and session history/notes. Keep persistence concerns out of the timer and view layers.

## Feature Roadmap (for scoping work)

1. **Phase 1 (MVP)** — menu bar status item with animated state + live countdown; core timer logic (25/5/15 with 4-cycle long-break rule); Start/Pause/Skip/Reset controls (menu bar dropdown + global shortcuts); lifetime/daily completed-Pomodoro counter.
2. **Phase 2** — floating Spotlight-style popover panel; task CRUD with estimated Pomodoro counts; end-of-session prompt (0–100% progress slider + markdown note field for blockers/next steps); switching active task mid-session; completed-task strikeout and history log.
3. **Phase 3** — custom tomato vector/Lottie animations per timer state; native macOS notifications and audio chimes.

When implementing a feature, place it in the phase-appropriate layer above rather than mixing timer/persistence/UI concerns in one type.
