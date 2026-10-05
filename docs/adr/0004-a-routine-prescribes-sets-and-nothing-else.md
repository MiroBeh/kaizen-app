# 4. A Routine prescribes sets, and nothing else

Status: Accepted, 2026-10-05
Amends: [ADR 0002](0002-logging-is-ticking-off-the-sets-you-planned.md) — the
Ghost, the `BW` control and the typed-or-not flags are withdrawn; everything
else in it stands. Restores [ADR 0001](0001-history-is-a-journal-of-days.md)'s
pre-filling rule in full. Amends the **Prescription**, **Last Time** and
**Session Exercise** entries in the glossary and **deletes the Ghost**, and
withdraws rulings 1, 3, 6, 7 and 8 of
[the spec](../workout-tracker-spec.md) §10

## Context

ADR 0002 gave a Routine Exercise a Prescription of `3 × 80 × 8` — a set count, a
weight and a rep target — and the logging screen three things from it: that many
rows, those numbers ghosted dim into the empty fields, and a `BW` control to
escape a prescribed load. Three prescribed sets were three taps.

The weight and the rep target are wrong, and wrong in a way that shows on the
second row: **nobody trains 3 × 80 × 10.** The weight moves, the reps fall off as
the sets get hard, a back-off set is lighter on purpose. One pair of numbers
standing in for every set of an exercise is not a plan anybody follows — it is a
number that happens to be right for the first set and is then overtyped, which
is the opposite of the cheapness it was bought for.

What follows from that is the rest of this decision. If the pair is wrong, then
ghosting it into a field is the app putting a wrong number where the user's own
belongs, and ADR 0001's objection — *"the app never writes last time into an
input"* — was never really about where the number came from. ADR 0002 predicted
this would be measured with the `UNTYPED n / n` counter after a few real
Sessions and named it *"the thing to revisit first"*. It did not need the
counter; the shape of a set says it.

What the Prescription was *for* survives intact. ADR 0002's whole margin was the
exercise you have never performed, which a plan derived from history cannot
reach — triceps pushdown, prescribed but never done. A set count plans that
exercise perfectly. The weight and the reps never needed planning ahead,
because the field asking for them is in your hand at the moment you know.

## Decision

**A Routine Exercise prescribes a count of sets.** `prescribedSets: Int?` on
`RoutineExercise`, copied onto `SessionExercise` at start as before. There is no
prescribed weight and no rep target anywhere in the model, and the
`Prescription` value type is gone with them: a plain `Int?` expresses "no plan"
as a nil with no sentinel zero, and is the entire shape of what a Routine can
say ahead of time.

**The Routine editor asks for one number.** `SETS`, empty on open, nothing
defaulted — ruling 8 of the spec, narrowed to the one field that is left.

**The Ghost is deleted, and leaves the glossary.** No number is ever placed in
an input, by the plan or by anything else. A field is empty until the user types
in it, and a number in a field is always one somebody chose. The logging
screen's unwritten rows show no numbers at all: a row you owe, not a set
half-filled.

**`BW` goes with it.** It existed only because a prescribed load sat behind an
empty weight field. With nothing behind the field, #7's original rule stands
unamended: **an empty weight field is a complete Set Entry meaning no external
load**, and so is a typed `0`.

**`repsFromPrescription` and `weightFromPrescription` are deleted.** They
recorded which numbers came from the Ghost. With no Ghost they are structurally
always false, and a stored boolean that cannot vary is worse than no record at
all. The audit they existed for — *"how many of these numbers did nobody
choose"* — is answered by the design instead: none of them, ever.

**Everything else in ADR 0002 stands**, unchanged and now carrying more weight:
the rows are the plan, the commit is a tick in the row, exactly one row is open
and it is derived, `+ SET n` past the plan, un-ticking deletes and hands the
numbers back, `−` on every written row, Last Time verbatim and read-only above
the input, nothing anywhere saying you fell short, `FINISH` bracketed with
`DISCARD` behind the `⋯`.

## Consequences

**Three prescribed sets are now three typed rows, not three taps.** This is the
cost and it is the whole cost: typing is the expensive act, ADR 0002 was right
about that, and this decision adds typing back. It is paid against a number that
was wrong — a tap that enters the wrong weight is not cheaper than typing the
right one, it is just quieter.

**Last Time is the only reference on the screen, and it matters more than it
did.** It was already the only block above the input; it is now the only place a
number you lifted before appears at all. ADR 0001's rule that it is shown whole,
verbatim and never written into a field is unamended and is now the only rule
there is.

**The design system loses the ghost state.** `HUDNumberField` keeps the
keyboard and the typing rule and nothing else, `HUDFactChip` survives only for
the exercise picker's muscle groups, and `HUD.dim` gives back the second meaning
the spec's §9 loaded onto it: it means "not yours yet" — an empty field's `—`, a
row with no set in it — and never "a number nobody typed", because there are
none.

**The schema changed in place, with no migration stage.** `KaizenSchemaV2` had
never shipped: `main` carries no training model, and the store on the phone —
checked, in `backups/`, not assumed — holds no `ZROUTINE` table. So
`Prescription` and the two flags were removed from V2 rather than carried into a
V3 with a custom stage to drop them. This was the last moment that was free, and
it is why this decision was cheap to take now and would not have been in a
fortnight.

**The set count is still a plan and never a cap.** `max(prescribedSets ?? 0,
sets.count)` is unchanged, `+ SET 4` on a plan of three is unchanged, and
nothing records that you did a fourth.

## Rejected

**Keeping the weight and the rep target as optional fields**, for the exercises
where they are genuinely stable — `5 × 5` at a fixed weight is a real way to
train. Two fields that are right for one programme and wrong for every other
way of training are two fields that have to be explained, defaulted and skipped,
and the editor then asks three questions to get at the one that is always
answerable. If a programme like that is ever wanted, it is a Routine-level
decision with its own shape, not three loose optionals.

**A rep range** — `8–12` — which is how a prescription is usually written down.
It is honest about the variation and still wrong about the weight, it needs two
more fields to express, and nothing on the logging screen could do anything with
it except show it, which is a target in front of someone mid-set. ADR 0002 took
the deviation markers off the screen for the same reason.

**Ghosting the matching set from Last Time instead** — row 2's field holding
what row 2 held last time. It was variant `G` in ADR 0002's third round and it
lost there; it is also precisely what ADR 0001 refused, and it cannot plan the
exercise you have never done, which is the one thing a prescription is for.

**Dropping the set count too**, leaving a Routine as a bare ordered list and the
logging screen as one growing row per exercise. The count is what lays out the
rows, and the rows are what make "this exercise is done" readable at a glance
without the app grading anything — ADR 0002's strongest finding, and the part
that was never in question.
