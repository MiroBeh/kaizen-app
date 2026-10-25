# 2. Logging is ticking off the sets you planned

Status: Accepted, 2026-10-05; partly superseded by [ADR 0006](0006-the-open-row-starts-from-last-time.md)
Spec: [the TRAIN tab](../workout-tracker-spec.md)
Issues: [#2](https://github.com/MiroBeh/kaizen-app/issues/2),
[#6](https://github.com/MiroBeh/kaizen-app/issues/6),
[#9](https://github.com/MiroBeh/kaizen-app/issues/9),
[#12](https://github.com/MiroBeh/kaizen-app/issues/12)

## Context

Two surfaces share one question: how a Session is logged, and how history is
read back. Underneath both sits a question they cannot answer separately — what
the history is *for* — because four screens answering it four ways is four
different apps.

Both halves were settled by building rather than arguing. Three whole readings
of history were prototyped and driven on a device (a **journal** of days; a
**ledger** keyed on the exercise; a **continuation** that feeds the next
Session). Twelve variants of the logging screen were built over four rounds,
each round a reaction to the last. The findings run to 39 numbered observations
on the prototype branches.

Three things decided the logging screen, in the order they were conceded:
typing is the expensive act and the screen should mostly not require it; the
number you are about to lift is not decided between sets; and a screen that
scores you against a target is not a screen anyone wants mid-set.

## Decision

### What a Routine can say ahead of time

**A Routine Exercise prescribes a count of sets, and nothing else.**
`prescribedSets: Int?`, copied onto the Session Exercise when it comes up.
There is no prescribed weight and no rep target anywhere in the model.

**Nobody trains `3 × 80 × 10`.** The weight moves, the reps fall off as the sets
get hard, a back-off set is lighter on purpose. One pair of numbers standing in
for every set of an exercise is not a plan anybody follows — it is a number
that is right for the first set and overtyped thereafter. What a Routine *can*
settle in advance is how many times you are going to do it.

**A set count is still what plans an exercise you have never performed.** That
is the whole reason a prescription exists: a plan derived from history cannot
reach triceps pushdown, prescribed but never done. The count reaches it; the
weight and the reps never needed planning, because the field asking for them is
in your hand at the moment you know.

**The Routine editor asks for one number.** `SETS`, empty on open, nothing
defaulted — the Routine never holds a number the user did not choose.

### Logging

**A Session Exercise is laid out as the rows its Routine asked for**, before any
of them is performed, with **no spare row waiting** — that is what makes "this
exercise is done" readable at a glance. A row holding no Set Entry is a
**draft**: no position, not in the set list, never reaching history, and
discarded by not ticking it.

**No number is ever placed in an input.** A field is empty until the user types
in it, and a number in a field is always one somebody chose. An unwritten row
shows no numbers at all: a row you owe, not a set half-filled.

**An empty weight field is a complete Set Entry meaning no external load**, and
so is a typed `0`. Nothing sits behind the field for it to be mistaken for.

**The commit is a checkmark in the row.** Ticking writes the set with the values
present. There is no bar, no bottom sheet, nothing that opens, and the screen
never asks for a second confirmation of a set.

**Exactly one row on the screen is open, and it is the set you are doing.** It
is the first row the Session still owes — the earliest exercise with a row left,
and the earliest row in it — rendered as two large fields with a full-width tick
**directly underneath**, so the commit is in the same block as the input and
cannot end up behind the keyboard. Everything else is a one-line row. Ticking
hands the open row to the next, and on into the next exercise when a plan is
full. Tapping any row takes it there instead. It is derived on every render and
never stored, so a cold launch lands on the right row.

**Adding a set is `+ SET n` at the end of the rows.** A prescription is a plan
and never a cap; a fourth set of three is ordinary and nothing records that you
did it.

**Deleting a set is a `−` on its row, visible at all times, with no mode to
enter. Deleting or reordering an exercise is in a `⋯` menu in that exercise's
header.** They are deliberately not next to each other: you delete a set between
sets, and an exercise about twice a month.

**Un-ticking a written set deletes it**, renumbers the survivors, and hands its
numbers back to the open row, so a mis-tap costs a re-tick rather than a retype.
Correcting a set is tapping its values, which re-opens that row holding them.

**Nothing on the screen says you fell short.** The count of sets done against
sets planned stays in one tone whether you are ahead, level or behind. No
deviation marker, no arrow, no second colour, no "behind target" anywhere. The
app records what you did; it does not grade it.

**`FINISH` is bracketed in the header, `DISCARD` behind the header's `⋯`.**
Finishing prunes empty exercises, renumbers, and discards the Session outright
if it holds no sets.

### Reading it back

**History is browsed by time.** Reverse-chronological under day headers. A day
header is never a row identity: two Sessions on one day sit under one header and
neither is special.

**A row shows what you did, not how much.** The Routine's name, the time of day,
the exercises in the order performed, and the set count. **There is no volume
figure, no total and no duration on any history surface** — a journal does not
add things up, and a duration is unobtainable by design: a Session has one
timestamp, and there is nothing to subtract.

**Tapping a row opens the full logged detail**, which carries an edit entry
point and a delete. The edit path is a requirement, not a convenience: a
finished Session is editable forever, including adding an exercise you forgot,
and this is the only screen it can be reached from.

**Per-exercise history is reached from an exercise inside a Session detail** —
not from the catalog, and not from the picker. If you want to know about bench,
you go and read your bench days.

**That screen carries two readouts**: the Personal Best, and a sparkline of the
top set per Session. They live only there. They never appear on the history list
and never on the logging screen, and neither suggests what to lift next — the
moment a Personal Best recommends, it has become the progression this app does
not do.

**At the moment of entry, Last Time is shown verbatim, read-only, above an empty
input.** Every set of the previous performance, in order, including both nodes
when the exercise appeared twice. **Last Time is never written into an input.**
It is the only reference block on the screen: the set count is already the
number of rows, and two reference blocks above one input disagree with each
other by nature.

**Last Time means the most recent Session containing this Exercise, whatever
Routine it came from.** That reading always has an answer, including inside an
ad-hoc Session with no Routine at all.

## Consequences

**The app never writes a number the user did not type.** That was the sharpest
risk in the original ticket, and it is now ruled out outright rather than
mitigated with a marker. The cost is real and it is the whole cost: three
prescribed sets are three typed rows, not three taps. It is paid against numbers
that would have been wrong — a tap that enters the wrong weight is not cheaper
than typing the right one, it is just quieter.

**Last Time is the only place a number you lifted before appears at all**, which
makes its rules load-bearing rather than decorative.

**An exercise the Routine never mentioned has no plan**, and falls back to one
open row with empty fields that grows by `+ SET`. That is the whole of an ad-hoc
Session, and the panel says why it has no plan rather than looking broken.

**`HUD.dim` means "not yours yet"** — an empty field's `—`, a row with no set in
it — and never "a number nobody typed", because there are none.

**Nothing computes volume**, so a bodyweight-only Session never has to render a
total of nothing.

**Per-exercise queries are by `Exercise` and must tolerate two nodes for it in
one Session** — for the history list, for the two readouts, and for Last Time.

**A nil exercise reference is a state the screens must render**, not one they
may assume away: a placeholder name, never a dropped row, so a bug stays visible
instead of silently hiding a logged set. See
[ADR 0003](0003-logged-history-is-never-reachable-by-a-delete.md).

## Rejected

**A prescribed weight and rep target**, which an earlier version of this
decision had, along with ghosting them dim into the empty fields and a `BW`
control to escape a prescribed load. Three prescribed sets were three taps. The
pair is wrong by the second row, and ghosting a wrong number into a field is the
app putting its guess where the user's own belongs. Two stored booleans recording
which numbers came from the ghost went with it: with no ghost they cannot vary,
and the audit they existed for — *how many of these numbers did nobody choose* —
is answered by the design instead.

**Keeping the weight and reps as optional fields**, for the exercises where they
are stable — `5 × 5` at a fixed weight is a real way to train. Two fields that
are right for one programme and wrong for every other are two fields that have
to be explained, defaulted and skipped, and the editor then asks three questions
to reach the one that is always answerable.

**A rep range** — `8–12`. Honest about the variation, still wrong about the
weight, and nothing on the logging screen could do anything with it except show
it, which is a target in front of someone mid-set.

**Ghosting the matching set from Last Time** — row 2's field holding what row 2
held last time. It cannot plan the exercise you have never done, which is the
one thing a prescription is for.

**Pre-filling the input from last time for one-tap confirmation**, which was the
fastest logging variant built and the only one that writes numbers nobody typed.
A marker on the field is a mitigation, not a fix: it creates a flow where
confirming is the default act, which is exactly when a wrong weight goes in
unnoticed.

**Deviation markers** (`↓ 2.5 KG`, `↑ 2 REPS`) and a completion signal that
changes colour when you are behind. They were the only way any variant could
tell intent from outcome, and they read as the app telling you off.

**The keyboard accessory bar** that two rounds grew, carrying `LOG`, `DELETE`
and `BW`. It solved a real problem — iOS's keyboard covers the bottom ~45% of
the screen — by putting the commit somewhere the layout could not reach. Pinning
the commit under the fields solves the same problem inside the layout.

**Live fields in every row.** The densest screen built: index, target, two
fields, a bodyweight control and a tick inside 325pt, where the control only
fits because it is hidden on every row but the focused one. Its tick travels
with its row, so the commit depends on the screen having scrolled that row clear
of the keyboard — behaviour rather than a guarantee.

**The exercise as history's primary axis**, with sparklines and personal bests
up front and Sessions demoted. The right model for someone auditing a lift, and
its two readouts were good enough to keep — but as the *root* it answers an
occasional question with a screen you pass through daily.

**Dropping the set count too**, leaving a Routine as a bare ordered list and the
logging screen as one growing row per exercise. The count is what lays out the
rows, and the rows are what make "this exercise is done" readable without the
app grading anything.
