# Kaizen

A personal iOS progression tracker: what you weigh, and what you lift. Two
features and nothing else — see
[ADR 0001](docs/adr/0001-the-mvp-is-body-weight-and-the-lifts.md). Everything
lives on the device.

## Language

### Planning

**Routine**:
A reusable, named, ordered list of exercises the user builds once and trains from
repeatedly — "Push Day". A template; nothing about it records what happened. It
prescribes the exercises, their order, and how many sets of each — see
Prescription. It never records what was done; that is a Session.
_Avoid_: Workout, plan, program, template, split

**Routine Exercise**:
One exercise as it appears within a Routine, holding its place in the order and
its Prescription — a count of sets. The counterpart to a Session Exercise: a
Routine Exercise is intended, a Session Exercise is performed. The same exercise
may appear twice in one Routine.
_Avoid_: Slot, target, planned exercise

**Prescription**:
What a Routine Exercise asks for: **a number of sets, and nothing else**.
Written at a desk, once, and read by the logging screen, which lays out that many
rows. A plan, never a cap — doing a fourth set of three is ordinary, and nothing
records that you did. It is the only thing that can plan an exercise never
performed before, which is why it exists; a plan derived from history has nothing
to say there. A Session Exercise *copies* the one that applied to it when it came
up, so editing a Routine can no more change a Session in progress than it can
change a finished one.

There is deliberately **no prescribed weight and no rep target**: both are
decided set by set, under the bar, and one pair of numbers standing for every set
of an exercise is a plan that is wrong by the second row — nobody trains
`3 × 80 × 10`. What a Routine can settle in advance is how many times you are
going to do it. See [ADR 0002](docs/adr/0002-logging-is-ticking-off-the-sets-you-planned.md).
_Avoid_: Goal, target (bare), programming, prescribed weight or prescribed reps
(neither exists)

### Training

**Session**:
One performed instance of training, on a date, holding what was actually lifted.
The counterpart to a Routine: a Routine is what you intend, a Session is what you
did. A Session need not come from a Routine — an ad-hoc Session has none. A
Session is in progress from the moment it starts until it is explicitly
finished, and only one is ever in progress at a time. Finishing is what turns it
into history; a Session holding no sets is never kept.
_Avoid_: Workout, log, entry, activity

**Exercise**:
A named movement that can be trained — "Barbell Bench Press". Either seeded from
the bundled catalog or created by the user.
_Avoid_: Movement, lift, activity

**Muscle Group**:
One of six fixed groups every Exercise belongs to — chest, back, shoulders, arms,
legs, core. Calves count as legs. Exactly one per Exercise, including ones the
user creates. It exists to give the exercise picker its sections; it is not a
description of the movement, and nothing else reads it.
_Avoid_: Body part, category, target, primary muscle

**Session Exercise**:
One exercise as it appears within a Session, holding the sets performed against
it and the Prescription that was asked of it. Exists from the moment the exercise
comes up, so an exercise reached but not yet started is a real state rather than
a gap. Its Prescription is a copy taken then, not a live reading, and it may have
none at all — an exercise in an ad-hoc Session, or one added mid-Session, was
never prescribed anything, which leaves it with one row instead of a plan's
worth.
_Avoid_: Exercise log, slot, block

**Set Entry**:
One logged set within a Session Exercise: the reps performed and the weight used,
both typed by the user — nothing else can write a set, except the lock screen's
tick, which logs a stepped suggestion (see
[ADR 0005](docs/adr/0005-the-lock-screen-logs-from-a-suggestion.md)).
Always a working set — warm-ups are not logged. A Set Entry only exists once
performed; there is no blank set waiting to be filled in. The rows the logging
screen lays out ahead of you are drafts, not Set Entries: they hold no position,
they are not in the set list, and nothing is written until one is ticked. The weight is
kilograms, and its *meaning* belongs to the user: whether it counts the bar, and
whether a dumbbell figure is one hand or the pair, is their own convention held
consistently. The app asserts none and validates none, which is why showing the
weight entered last time on the same exercise is what has to hold the convention
steady. No weight at all means no external load, never zero.
_Avoid_: Set (bare, ambiguous with the collection), rep, log line

**Last Time**:
The most recent Session containing an Exercise, and every set performed against
it there — the reference shown when that Exercise comes up again. Read across
Routines, not within one: the last time you benched is the last time you
benched, whatever Routine that Session came from, which is also the only reading
that still answers inside an ad-hoc Session. Shown whole, verbatim and read
only; **the app never writes it into an input**, because a weight's meaning is the
user's own convention and a number they did not type is not their claim. Nothing
else is written into an input either — a Prescription holds no weight and no rep
count to put there — so this is the only reference on the logging screen, and
every number in a field was typed into it. An Exercise appearing twice in one
Session has two nodes, and Last Time is both.
_Avoid_: Previous, last set, suggested weight, prefill

**Open Row**:
The one row on the logging screen that is open for input: the set you are doing.
It is the first row the Session still owes — the earliest exercise with a row
left, and the earliest row in it — and it walks down the screen on its own as
rows are ticked. Exactly one exists anywhere on the screen, and a Session whose
every planned row is written has none at all. Derived from what is written, never
stored, so a cold launch lands on the right row.
_Avoid_: Cursor, active row, current set, focus

**Used Before**:
Every Exercise this store has actually trained, most recent first — what the
exercise picker puts above the catalog, because at 70 entries a person's own
catalog is about fifteen. Read across every finished Session, the way Last Time
is: whatever Routine it came from, and never the Session in progress. The
ranking is **recency and never a count** — how often you have done something is
a tally, and nothing in this app is added up, so a frequency ranking would make
the picker a scoreboard of your own training. An Exercise performed twice in one
Session is one entry. It is empty until the first Session is finished, which the
picker draws rather than hides.
_Avoid_: Favourites, frequent, most used, popular, recommended, suggested

**Personal Best**:
The heaviest Set Entry ever recorded against an Exercise, ties broken by reps.
A readout of what happened, never a suggestion of what to do next — the moment
it recommends, it has become the progression this app does not do. It belongs on
that Exercise's own history, never on the history list and never in front of
someone mid-set.
_Avoid_: PR, record, target, goal

### Body weight

**Weight Entry**:
A single body-weight measurement, **typed by the user** — there is no import,
and nothing else can write one. Distinct from the weight on a Set Entry, which
is a load lifted, not a body mass. The `WEIGHT` tab is a list of these and the
trend read off them, and it is the whole of what the app knows about a body.

Because nothing else writes one, the list is the only record of a weigh-in there
is, which is what makes deleting one both possible and the only way to correct
it — there is no edit. A number the user did not type is not their claim, the
same rule Last Time holds to on the logging screen. See
[ADR 0001](docs/adr/0001-the-mvp-is-body-weight-and-the-lifts.md).
_Avoid_: Weigh-in, measurement, check-in, import, sync

**Trend**:
What `WeightTrend` derives from Weight Entries: a 7-day average, three changes
(the last week, the week before, the last month) and a smoothed daily series for
the sparkline. Every figure comes from 7-day averages, never from single
weigh-ins, because day-to-day body weight swings by a kilo on water alone.
A reading, never a target — nothing in the app states a weight to reach.
_Avoid_: Goal weight, target, progress

> **Gone, and deliberately not vocabulary any more:** *Plan Targets* (calories,
> macros, steps, cardio), *Check-in*, *Pose*, and anything naming the Apple
> Health import — *sync*, *imported*, *source* as a thing a user sees. The app
> had all of them until the MVP cut and ADR 0001; their definitions are in this
> file's history and the removed code is on `archive/full-scope-v1`. If one of
> them comes back, it comes back with a new argument, not by reviving the word.
