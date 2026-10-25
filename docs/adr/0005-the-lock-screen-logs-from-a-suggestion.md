# 5. The lock screen logs from a suggestion

Status: Accepted, 2026-10-25
Amends: [ADR 0002](0002-logging-is-ticking-off-the-sets-you-planned.md), on the lock screen only
Extended to the logging screen by [ADR 0006](0006-the-open-row-starts-from-last-time.md)

## Context

A Session in progress is shown as a Live Activity on the lock screen, the
Always-On Display and the Dynamic Island, so a set can be logged between sets
without unlocking the phone. A Live Activity cannot hold a text field: its only
input is buttons. So the numbers there cannot be typed, only stepped, and a
stepper has to start from some number.

ADR 0002 rejected exactly this — pre-filling from Last Time for one-tap
confirmation — because it makes confirming the default act, and that is when a
wrong weight goes in unnoticed.

## Decision

**On the lock screen only, the steppers start from a set already lifted, and
the tick logs them as shown.** The starting set is the Last Time set the row
lines up with, else the one just done in this Session, else Last Time's final
set (order changed by [ADR 0006](0006-the-open-row-starts-from-last-time.md)). With none of those there is no rep count and the tick is off.

Three things keep the cost of that down:

- **An untouched value is drawn dim** (`HUD.secondary`) and turns white once
  stepped, so the screen still says which numbers are a suggestion.
- **`LAST 80 × 8` is shown beside the row**, as on the logging screen.
- **`UNDO` follows every lock-screen log** and hands the numbers back, as
  un-ticking does.

The logging screen in the app is unchanged: its fields start empty, and
nothing is ever written into them.

## Consequences

A Set Entry can now be written from a number the user did not type, but did
choose to log. "Nothing else can write a set" in `CONTEXT.md` holds for the
app's screens and no longer for the lock screen.

The stepper values are a draft held only in the Live Activity's state, never in
the store, which keeps ADR 0002's rule that a draft is discarded by not ticking it.
