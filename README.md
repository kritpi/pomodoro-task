# pomodoro-task

A native macOS menu bar Pomodoro timer with task tracking, built for developers.

It lives in the menu bar as a read-only countdown and puts everything interactive behind one centered, Spotlight-style panel you summon with a keystroke. No Dock icon, no windows to manage, no permissions to grant.

```
menu bar:   🍅 24:32

⌥⇧Space  ──▶   ┌────────────────────────────────────┐
               │            🍅 Focus                │
               │             24:32                  │
               │          Fix login bug             │
               │      Session 2 of 4 · Today: 3 🍅  │
               │           ▶   ⏭   ↻                │
               │ ────────────────────────────────── │
               │        [ Active │ Done ]           │
               │  ○ ▶ Fix login bug      2/4 · 70%  │
               │  ○ ▶ Write tests        0/2        │
               └────────────────────────────────────┘
```

## What makes it different

**A task is a document, not a checkbox.** Each task carries one living note — blockers, next steps, whatever matters — that you keep editing as the work moves. Markdown renders: headings, lists, bold, inline code.

**Finishing a Pomodoro opens the task, not a form.** When a focus session ends, the panel opens that task's own screen with the note focused. It's the same screen you get by clicking the task at any other time, so you're never racing a modal to write something down.

**Progress carries forward.** The slider opens where the task actually is. A second Pomodoro nudges 50% to 70%; it doesn't ask you to re-enter it from zero.

**Your counts are honest.** Daily and lifetime totals are counted from a log of completed sessions, not incremented counters that can drift. Skipping a session doesn't count. Deleting a task doesn't retroactively reduce how much you've worked.

## Requirements

- macOS 26.5 or later
- Xcode (to build — there's no prebuilt release yet)

No Accessibility or Input Monitoring permission is needed. The app is sandboxed and its global shortcuts use Carbon's `RegisterEventHotKey`, which reserves specific key combinations rather than observing your keystrokes.

## Installation

Build from source:

```bash
git clone git@github.com:kritpi/pomodoro-task.git
```

```bash
cd pomodoro-task && xcodebuild -project pomodoro-task.xcodeproj -scheme pomodoro-task -configuration Release build
```

Then copy the built app into `/Applications`:

```bash
cp -R ~/Library/Developer/Xcode/DerivedData/pomodoro-task-*/Build/Products/Release/pomodoro-task.app /Applications/
```

Open it once from Finder (right-click → Open if Gatekeeper objects to a locally-signed build). The 🍅 appears in your menu bar; nothing appears in the Dock.

To launch it at login: **System Settings → General → Login Items → Open at Login → +**, then pick the app.

### Prefer Xcode?

```bash
open pomodoro-task.xcodeproj
```

Press ⌘R. The scheme is `pomodoro-task`.

## Walkthrough

### 1. Summon the panel

Press **⌥⇧Space**, or click the menu bar item. The panel opens centered on whichever screen your cursor is on and takes keyboard focus immediately, so you can start typing straight away. **Esc** or a click outside dismisses it.

### 2. Add a task

Type a title in the field, set an estimate with the stepper (how many Pomodoros you think it'll take), press **Enter**.

### 3. Start working

Click **▶** on a task to make it the *active task* — the timer pane shows its title so you always know what the running session is for. Then press **Space** in the panel, or **⌥⇧P** from anywhere, to start the countdown.

You don't need a task. A session with none is *untracked*: it still counts toward your daily and lifetime totals, it's just not attributed to anything.

### 4. Finish a Pomodoro

When 25 minutes elapse, the panel opens on that task's screen. Nudge the progress slider, edit the note, **⌘Enter** to save. The Pomodoro is already banked at this point — dismissing without saving costs you the note, never the count.

The timer moves to a 5-minute break automatically, and to a 15-minute long break after every 4th Pomodoro. Breaks pass silently: no prompt, no panel stealing your focus.

### 5. Review a task

Click any task row to open it. You get the rendered note, its progress, its Pomodoro count against your original estimate, and a summary of the work — `4 🍅 · over 3 days · last Aug 21`. Edit and save whenever; you're not restricted to the moments after a timer ends.

The count is never capped. Six Pomodoros against an estimate of four shows as `6/4` in orange — your estimate stays the guess you actually made.

### 6. Finish up

Tick a task's checkbox to complete it. It moves to the **Done** pane, ordered by when you finished it, keeping its note and its counts. Making a completed task active again reopens it.

Completing is how a task ends. Deleting is a separate, deliberate act — it asks first if the task has earned Pomodoros, and your totals never drop when you do it.

## Keyboard shortcuts

Global — these work from any app:

| | |
|---|---|
| `⌥⇧Space` | Show/hide the panel |
| `⌥⇧P` | Start / pause |
| `⌥⇧S` | Skip session |
| `⌥⇧R` | Reset session |

In the panel:

| | |
|---|---|
| `Space` | Start / pause |
| `Esc` | Close panel, or leave a task's screen |
| `⌘Enter` | Save a task's note |
| `⌘Q` | Quit |

Shortcuts are fixed in this version — there's no remapping UI yet. They're bound to physical keys, so they hold on non-QWERTY layouts.

## Where your data lives

SwiftData, inside the app's sandbox container:

```
~/Library/Containers/amp2q.pomodoro-task/Data/Library/Application Support/default.store
```

It's SQLite, so you can inspect it directly with `sqlite3` if you want to. Back that file up (along with its `-wal` and `-shm` siblings) before experimenting.

## Known limitations

- **A running session doesn't survive relaunch.** Quitting mid-Pomodoro resets to a fresh 25:00 and clears the active task. Deliberate — this is a long-running menu bar utility, and crash-safe session persistence isn't worth the complexity yet.
- **A task has one note, not one per session.** You get the current state of the work rather than a diary. There's no record of what you wrote on a particular day.
- **Untracked Pomodoros appear in no list.** They count toward your totals and that's the whole story.
- **No notifications or sounds yet.** A finished break changes the menu bar icon and nothing else. Planned for Phase 3.
- **The note editor is plain text.** You type raw markdown and it renders when displayed — there's no live formatting as you type.

## Development

MVVM, with the window lifecycle split out from the views. Kept strictly apart:

| Layer | Types | Rule |
|---|---|---|
| UI | `PanelRootView`, `TimerPaneView`, `TaskRosterView`, `TaskDetailView`, `MarkdownNote` | Dumb renderers of view-model state |
| Window lifecycle | `AppDelegate`, `StatusItemController`, `PanelController`, `FloatingPanel`, `HotKeyManager` | AppKit — status item, panel, focus, hotkeys |
| Timer | `TimerManager` | The state machine. Never imports SwiftData |
| Data | `TaskItem`, `HistoryEntry`, `DataStore` | All queries live here; views never build predicates |

`SessionCoordinator` joins them: it owns the active task and decides what a completed Pomodoro means, so the timer can stay ignorant of persistence.

Read [`CONTEXT.md`](CONTEXT.md) before changing anything — it defines the vocabulary (Session, Pomodoro, Task, Active Task, Progress, Pomodoro Log, Done) and the domain decisions. Architecture decisions live in [`docs/adr/`](docs/adr/); [`docs/PROGRESS.md`](docs/PROGRESS.md) records what's been built and the bugs worth remembering.

Debug builds get a **⏭ fast-forward** button that jumps to the end of the current session, counting it as completed — the only sane way to test end-of-session behavior without waiting 25 minutes. It's excluded from release builds, where it would be a one-click way to inflate your own counts.

There is **no test target**. Domain rules have been verified with temporary in-memory harnesses run against `DataStore` and `SessionCoordinator`; a real test target is the obvious next step.

### Troubleshooting the build

If `xcodebuild` reports *"requires Xcode, but active developer directory is a command line tools instance"*, point it at Xcode for that invocation:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project pomodoro-task.xcodeproj -scheme pomodoro-task -configuration Debug build
```

Or fix it permanently (needs your password):

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
```

## Roadmap

- **Phase 1** — menu bar timer, 25/5/15 with the 4-cycle long break, transport controls. ✅
- **Phase 2** — global hotkeys, the floating panel, SwiftData, tasks with notes and progress, the Done pane. ✅
- **Phase 3** — custom tomato animations per state, native notifications, audio chimes.
