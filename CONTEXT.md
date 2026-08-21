# pomodoro-task

A minimalist macOS menu bar Pomodoro timer with lightweight task tracking, built for developers. Single bounded context — timer engine, task tracking, and the Pomodoro log all live in one app.

## Language

**Session**:
One timer interval of a specific `SessionType` (Focus, Short Break, or Long Break) running from Start to either natural completion or Skip/Reset. A Session is *untracked* by default — it does not require an active Task.
_Avoid_: Pomodoro (ambiguous — see below), interval, cycle

**Pomodoro**:
A completed Focus Session specifically — i.e. a Focus Session that counted down to zero naturally (not skipped or reset). This is the unit counted by the daily/lifetime counters and by a Task's estimated/completed counts.
_Avoid_: Focus session (use when talking about the timer mechanics; use "Pomodoro" when talking about the completed, countable unit)

**Menu Bar Item**:
The `NSStatusItem` in the macOS menu bar. Purely a read-only status indicator (current SessionType + countdown) — as of Phase 2 it carries no dropdown or menu of its own. Clicking it toggles the Floating Panel.
_Avoid_: Status item (fine as a synonym, but prefer "Menu Bar Item" for consistency), dropdown (no longer applicable — the dropdown was removed in favor of the Floating Panel)

**Floating Panel**:
The single centered, borderless `NSPanel` (Spotlight/Raycast-style) that houses all interactive UI — timer controls, the Task roster (Active and Done), and a Task's detail view. Toggled by a global hotkey or by clicking the Menu Bar Item; not anchored to the Menu Bar Item's position.
_Avoid_: Popover, panel (alone, ambiguous), dropdown

**Task**:
A unit of work the user is tracking, with an estimated Pomodoro count and **one living note** that is edited over time rather than rewritten per Session. The Task is the record — the Pomodoro Log exists to count, not to describe. Optional — a Session can run with no active Task ("untracked"). Only defined starting Phase 2; does not exist in the Phase 1 codebase.
_In code_: the type is named `TaskItem`, not `Task` — a bare `Task` would shadow Swift concurrency's `Task` in every file that touches it. "Task" remains the domain term in prose, UI, and commits.

**Active Task**:
The Task currently selected as the target for the in-progress (or about-to-start) Focus Session. At most one Task is active at a time. A Session with no Active Task is untracked.

**Pomodoro Log**:
The append-only record of every naturally-completed Focus Session, holding a timestamp, the Task's identity and title snapshot, and Progress% as it stood. Breaks, skipped Sessions, and reset Sessions are never recorded. **Never shown as a list** — it exists to count (daily/lifetime totals) and to date a Task's work (ADR 0007). Its stored type is still named `HistoryEntry`; treat that name as legacy.
_Avoid_: History (the term is retired — the pane that bore the name is now **Done**), session log, activity log

**Done**:
The pane listing completed Tasks, ordered by when they were finished. This is where finished work lives — a Task is completed, not deleted, when it's finished.
_Avoid_: History, archive

**Progress**:
The user's own subjective assessment (0–100%) of how done a Task is, set via the slider in the Task's detail view. Independent of — and not reconciled with — the Task's completed/estimated Pomodoro count, which is a separate, objective figure.
_Avoid_: Completion (ambiguous with the completed-Pomodoro count; use "Progress" only for the slider value)

## Decisions

- A Focus Session does **not** require an Active Task. Untracked sessions still count toward daily/lifetime Pomodoro totals but aren't attributed to any Task.
- Finishing a Focus Session with an Active Task opens that **Task's detail view** — there is no separate end-of-session prompt screen. The same view is reachable any time by clicking a Task, so a note can be fixed whenever, not only in the seconds after a timer ends.
- If the Active Task changes mid-Session (before natural completion), the Task active *at the moment the Session completes* gets the Pomodoro credit — not the Task active at start, and not a split. Pomodoro counts stay integers; any context-switching detail belongs in the Task's note, not in the count.
- A Task's Progress% and completed/estimated Pomodoro count are shown independently and never unified into one progress bar or reconciled with each other.
- Progress belongs to the **Task**, not to a single Pomodoro. The slider always opens at the Task's current Progress, so a later Pomodoro nudges it forward instead of re-entering it from zero. Each log row still records the value as it stood at that Pomodoro, so a Task's advancement stays reconstructable.
- A Task has **one living note**, edited over time. What matters is the current state of the work — blockers, next steps — not a series of stale per-Session snapshots. The cost is accepted deliberately: there is no record of what was written on a particular day.
- Task completion (the strikeout) is a manual, explicit user action (e.g. checkbox) only. It is never auto-triggered by Progress reaching 100% or completed Pomodoros reaching the estimate.
- Deleting the Active Task while a Session is running does not block or reset the Session — it just clears the Active Task, and the running Session becomes untracked (same as if no Task had ever been selected).
- Completed Tasks move to the **Done** pane rather than being hidden inline. Making a completed Task active again reopens it (clearing the completed flag and its finish date) — there is no separate "reopen" action.
- **Completing is how a Task ends, not deleting.** Deleting stays available as a separate deliberate act, confirmed when the Task has earned Pomodoros, and it never changes the daily/lifetime totals — the log rows survive. Clearing your roster is not disowning work you did.
- Clicking a Task row opens its detail view; a **▶** control makes it the Active Task. Activation is an explicit button rather than an invisible click.
- The Floating Panel dismisses on Escape and on click-outside, appears centered on whichever screen currently has the mouse cursor, and steals focus/becomes key window on open (so keyboard input works immediately).
- When a Focus Session with an Active Task completes naturally, the Floating Panel auto-opens on that Task's detail view. This is expected to be softened once Phase 3 native notifications exist (e.g. notify instead of force-opening).
- A Task's completed Pomodoro count can exceed its estimate (shown as an overrun, e.g. "6/4"), and is never capped. The estimate is never silently auto-adjusted to match actuals — it stays the user's original guess.
- A note is plain-text input (raw markdown syntax, no live/WYSIWYG conversion while typing), rendered read-only as formatted markdown — headings, bullet and numbered lists, bold, italic, code, links. Inline WYSIWYG editing is still deferred (see ADR 0004).
- A completed **Break** Session does not open the Floating Panel at all — it silently advances to the next Focus Session and the Menu Bar Item flips to 🍅. There is no Progress or note to capture for a Break, so stealing focus would interrupt for nothing. Surfacing Break completion is left to Phase 3 notifications. (The auto-open rule above applies to Focus Sessions only.)
- A completed Pomodoro's log row is written the **moment the Session completes**, unconditionally. A finished Pomodoro is earned, and it must count whether or not the Task's detail view is ever opened, let alone saved.
- An **untracked** Pomodoro counts toward the daily and lifetime totals and appears in no list — the roster shows Tasks, and it has none.
- Global hotkeys are hardcoded and permission-free: `⌥⇧P` start/pause, `⌥⇧S` skip, `⌥⇧R` reset, `⌥⇧Space` toggle the Floating Panel. No user-remapping UI in Phase 2 (see ADR 0005).
- An in-progress Session does **not** survive app relaunch — `targetEndTime` and the Active Task are in-memory only, so a relaunch mid-Session starts fresh at 25:00 and untracked. Accepted deliberately: for a long-running menu bar utility a relaunch mid-Session is rare, and crash-safe Session persistence isn't worth the complexity yet. Do not "fix" this unprompted.
