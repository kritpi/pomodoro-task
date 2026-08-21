# Derive daily/lifetime Pomodoro counts from History instead of storing counters

Phase 1 persisted `dailyCompletedCount`/`lifetimeCompletedCount` as their own incrementing counters in `UserDefaults`. Phase 2 introduces a SwiftData-backed History log that records every completed Pomodoro individually. Rather than maintaining both, we derive daily/lifetime counts from History at read time (`History.filter(isToday).count`, `History.count`) and drop the standalone counters entirely.

We chose this to keep a single source of truth — two independently-updated counters for the same fact (completed Pomodoro count) risk drifting apart if one write succeeds and the other fails. The query cost is a non-issue at personal-use data volumes (thousands of rows, not millions).

Consequence: if a user ever deletes old History entries (a feature not yet planned), lifetime/daily counts will drop accordingly rather than persisting independently of History — this is intentional, not an oversight.
