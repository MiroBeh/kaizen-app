# 1. History is a journal of days

Status: Accepted, 2026-09-27
Issue: [#9](https://github.com/MiroBeh/kaizen-app/issues/9)
Prototype: branch `prototype/history-surfaces` — `make sim PROTOTYPE=1`

## Context

Two surfaces shared one question: how history is browsed, and how "what did I
lift last time" reaches the logging screen. Underneath both sat a question they
could not each answer separately — what the history is *for* — because four
screens answering it four ways is four different apps.

Three whole answers were prototyped and driven on a device rather than argued:

- **A · Journal** — history is a diary of days. No totals. Per-exercise history
  is a side-trip from a Session you are reading. Last time is shown verbatim.
- **B · Ledger** — the axis is the exercise, not the day. Top-set sparklines and
  personal bests up front, Sessions demoted. Past sets tap to copy forward.
- **C · Continuation** — history is fuel for the next Session. Dense rows, and
  the input arrives pre-filled from last time for one-tap confirmation.

A won, with two readouts taken from B.

## Decision

**History is browsed by time.** The list is reverse-chronological under day
headers. A day header is never a row identity: two Sessions on one day sit under
one header, and neither is special.

**A row shows what you did, not how much.** The Routine's name, the time of day,
the exercises in the order performed, the duration and the set count. There is
no volume figure and no total anywhere on a history surface — a journal does not
add things up. A Session with no Routine reads as an ad-hoc Session; one whose
Routine was since deleted still resolves the name from the tombstone and is
marked as deleted.

**Tapping a row opens the full logged detail**, which carries an edit entry point
and a delete action. The edit path is required, not optional: a finished Session
is editable forever, and this is the only screen it can be reached from. The
delete confirmation states that this is the only copy.

**Per-exercise history is reached from an exercise inside a Session detail** —
not from the catalog, and not from the exercise picker. If you want to know
about bench, you go and read your bench days.

**That screen carries two readouts**: the heaviest set ever, and a sparkline of
the top set per Session. They live only there. They never appear on the history
list and never on the logging screen, and neither suggests what to lift next.

**At the moment of entry, last time is shown verbatim, read-only, above an empty
input.** Every set of the previous performance, in order, including both nodes
when the exercise appeared twice that Session. Nothing is pre-filled.

**Last Time means the most recent Session containing this Exercise, whatever
Routine it came from** — see the glossary.

## Consequences

The app never writes a weight the user did not type. That was the sharpest risk
in the ticket, and ruling out the pre-fill removes it outright rather than
mitigating it with a marker. The cost is real: three identical sets are three
acts of typing. Whether a "same again" affordance *within the current Session*
earns its place is left to [#12](https://github.com/MiroBeh/kaizen-app/issues/12),
and is a different thing from copying last week's number forward.

Last Time always has an answer, including inside an ad-hoc Session with no
Routine at all. The per-Routine reading could not give one there, and it also
inherits the Routine's shape: the last Push Day listed bench twice, so under that
reading "last time" was five sets, three heavy and two back-offs. As a read-only
reference that extra shape is merely informative, but the simpler sentence is the
one a user can hold in their head, and it is the one that survives an exercise
moving between Routines.

Nothing here computes volume, so a bodyweight-only Session never has to render a
total of nothing. This constrains history surfaces only; it says nothing about
what `STATS` may show.

Per-exercise queries are by `Exercise` and must tolerate two nodes for it in one
Session — for the history list, for the two readouts, and for Last Time. Those
read patterns are input to
[#10](https://github.com/MiroBeh/kaizen-app/issues/10).

## Rejected

**B · Ledger.** Making the exercise the primary axis is the right model for
someone auditing a lift, and its two readouts were good enough to keep. But as
the *root* it answers a question that is asked occasionally with a screen you
pass through daily, and its tap-to-copy reference grew tall enough to push the
actual input below the fold — the richest reference and the thing you came to do
competing for one screen.

**C · Continuation.** The fastest to log with, and the only one that writes
numbers nobody typed. A marker on the field is a mitigation, not a fix: the flow
it creates is one where confirming is the default act, which is exactly when a
wrong weight goes in unnoticed. Its density also cost the row its content, and
an ad-hoc Session with no Routine name and no exercise list is a grey line with
a date on it.
