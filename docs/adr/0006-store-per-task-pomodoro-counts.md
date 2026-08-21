# Store a Task's completed Pomodoro count on the Task, while daily/lifetime stay derived

[ADR 0001](0001-derive-pomodoro-counts-from-history.md) removed the standalone daily/lifetime counters in favour of deriving both from History, on the principle that two independently-updated records of one fact drift apart. Implementing Task CRUD surfaced a case that principle cannot cover: a Task's own completed-Pomodoro count, the `n` in the `n/m` overrun display.

That count cannot be derived from History. [ADR 0003](0003-history-snapshots-task-title.md) deliberately stores only a *title snapshot* on each entry, with no relationship back to the Task — so the only available query is "count entries whose snapshot equals this Task's current title." Renaming a Task would then drop its count to zero, and two Tasks that happen to share a title would pool their counts. Both are worse failures than the drift ADR 0001 was guarding against, and both are direct consequences of the snapshot decision, which we still want for the reasons ADR 0003 gives.

So `TaskItem.completedPomodoros` is stored and incremented at completion, in the same write that appends the History entry.

This does not reopen ADR 0001. Daily and lifetime totals stay derived, because they filter History by date or not at all — never by task identity — and so are unaffected by snapshots. The two rules divide cleanly: **counts that don't depend on task identity are derived from History; counts that do are stored on the Task.**

Consequences:

- Deleting a Task destroys its completed count, while the History entries it earned survive with their snapshots. Lifetime and daily totals therefore stay correct across a Task deletion even though the per-task figure is gone — intended, and the reason History is the journal of record.
- The stored count and History can in principle disagree if a write half-fails. Both happen in one `ModelContext` save, so they commit together or not at all.
- A Task's count is uncapped and is never reconciled against its estimate or its Progress% (CONTEXT.md).
