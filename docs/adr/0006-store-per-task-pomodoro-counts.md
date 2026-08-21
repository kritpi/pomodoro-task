# Store a Task's completed Pomodoro count on the Task, while daily/lifetime stay derived

[ADR 0001](0001-derive-pomodoro-counts-from-history.md) removed the standalone daily/lifetime counters in favour of deriving both from History, on the principle that two independently-updated records of one fact drift apart. Implementing Task CRUD surfaced a case that principle cannot cover: a Task's own completed-Pomodoro count, the `n` in the `n/m` overrun display.

That count cannot be derived from History. [ADR 0003](0003-history-snapshots-task-title.md) deliberately stores only a *title snapshot* on each entry, with no relationship back to the Task — so the only available query is "count entries whose snapshot equals this Task's current title." Renaming a Task would then drop its count to zero, and two Tasks that happen to share a title would pool their counts. Both are worse failures than the drift ADR 0001 was guarding against, and both are direct consequences of the snapshot decision, which we still want for the reasons ADR 0003 gives.

So `TaskItem.completedPomodoros` is stored and incremented at completion, in the same write that appends the History entry.

This does not reopen ADR 0001. Daily and lifetime totals stay derived, because they filter History by date or not at all — never by task identity — and so are unaffected by snapshots. The two rules divide cleanly: **counts that don't depend on task identity are derived from History; counts that do are stored on the Task.**

Consequences:

- Deleting a Task destroys its completed count, while the History entries it earned survive with their snapshots. Lifetime and daily totals therefore stay correct across a Task deletion even though the per-task figure is gone — intended, and the reason History is the journal of record.
- The stored count and History can in principle disagree if a write half-fails. Both happen in one `ModelContext` save, so they commit together or not at all.
- A Task's count is uncapped and is never reconciled against its estimate or its Progress% (CONTEXT.md).

## Extends to Progress and the last note

Using the app showed the same argument applies beyond counts. Progress was stored only on each History entry, so the end-of-session prompt reopened at 0% for every Pomodoro — a Task logged at 50% asked for its Progress again from scratch, which is precisely the re-entry this ADR's reasoning should have prevented.

`CONTEXT.md` defines Progress as "the user's own subjective assessment of how done **a Task** is". That is Task state, which History *samples* at each Pomodoro — not a per-entry fact that happens to repeat. Modelling it per-entry only was the error. `TaskItem.progressPercent` now holds the Task's current Progress and each entry keeps the value as it stood at that Pomodoro, so History still reads as a record of movement (`50% → 70%`) while the prompt opens where the Task actually is.

`TaskItem.lastNote` joins it for the same reason: showing the previous note as context in the next prompt needs a lookup by Task identity, which the title snapshot cannot provide.

The dividing line is unchanged, only its scope: **state that depends on Task identity lives on the Task; state that does not is derived from History.**

Stores written before these properties existed are bridged once at startup by matching entries on the title snapshot — the fragile lookup this ADR exists to avoid, used only because a one-time backfill has no better handle. It is idempotent, and a Task renamed since its entries were written finds no match and is left untouched, which is the same outcome as no backfill rather than a wrong one.
