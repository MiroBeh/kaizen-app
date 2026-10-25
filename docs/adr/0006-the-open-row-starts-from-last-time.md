# 6. The open row starts from last time

Status: Accepted, 2026-10-25
Supersedes: [ADR 0002](0002-logging-is-ticking-off-the-sets-you-planned.md) on
what goes into an input and what Last Time reads, and
[ADR 0005](0005-the-lock-screen-logs-from-a-suggestion.md)'s "the logging screen
is unchanged"

## Context

ADR 0002 kept every field empty until typed and ruled out pre-filling from Last
Time. In use, three prescribed sets are three typed rows of numbers that are
usually the same as last time, and the lock screen (ADR 0005) already starts
from them. Last Time also read across Routines, so preacher curls on arm day
showed the lighter curls done as a finisher on pull day.

## Decision

**The open row's fields start filled**, with the same start the lock screen
uses: the Last Time set the row lines up with (set 2 starts from last time's
set 2), else — for a row past the end of last time — the set just done on this
exercise in this Session, else Last Time's final set. An exercise never done starts
empty. The tick logs what is in the fields.

**Last Time reads within the Session's Routine first**, and falls back to the
most recent Session containing the exercise anywhere when this Routine has never
performed it — or when the Session has no Routine.

## Consequences

The app's logging screen now writes numbers the user did not type but did
choose to log, as the lock screen already did. The risk ADR 0002 named — that
confirming becomes the default act and a wrong weight goes in unnoticed — is
accepted. Last Time is still shown verbatim above the fields, so the source of
the numbers stays visible.

A bodyweight set after a loaded one needs the weight field cleared.
