# Kaizen

A personal iOS progression tracker: what you weigh, and what you lift. Two
features and nothing else. Everything
lives on the device.

## Language

Each term carries its one German name (`_German_`), used everywhere in
`Localizable.xcstrings` so a term is never called two things.

### Planning

**Routine**:
A reusable, named, ordered list of exercises the user builds once and trains from
repeatedly — "Push Day". A template; nothing about it records what happened. It
prescribes the exercises, their order, and how many sets of each — see
Prescription. It never records what was done; that is a Session.
_Avoid_: Workout, plan, program, template, split
_German_: Routine, plural Routinen

**Ready-made Routine**:
A Routine the app ships, offered in a named group behind `+ NEW ROUTINE` and
copied into the store as an ordinary Routine. Once copied, nothing records where
it came from: the group is bundled content and is never stored.
Group and Routine names are names, not words: like catalog exercise names they
stay as written in every language.
_Avoid_: Program, template, preset
_German_: fertige Routine, plural fertige Routinen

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
going to do it.
_Avoid_: Goal, target (bare), programming, prescribed weight or prescribed reps
(neither exists)
_German_: `3 SÄTZE`

### Training

**Session**:
One performed instance of training, on a date, holding what was actually lifted.
The counterpart to a Routine: a Routine is what you intend, a Session is what you
did. A Session need not come from a Routine — an ad-hoc Session has none. A
Session is in progress from the moment it starts until it is explicitly
finished, and only one is ever in progress at a time. Finishing is what turns it
into history; a Session holding no sets is never kept.
_Avoid_: Workout, log, entry, activity
_German_: Training, plural Trainings; an ad-hoc Session is a Freies Training

**Exercise**:
A named movement that can be trained — "Barbell Bench Press". Either seeded from
the bundled catalog or created by the user.
_Avoid_: Movement, lift, activity
_German_: Übung. A catalog exercise carries its German name where German gyms
call it something else (Pec Deck is Butterfly-Maschine), else under its English one

**Muscle Group**:
One of six fixed groups every Exercise belongs to — chest, back, shoulders, arms,
legs, core. Calves count as legs. Exactly one per Exercise, including ones the
user creates. It exists to give the exercise picker its sections; it is not a
description of the movement, and nothing else reads it.
_Avoid_: Body part, category, target, primary muscle
_German_: Muskelgruppe

**Session Exercise**:
One exercise as it appears within a Session, holding the sets performed against
it and the Prescription that was asked of it. Exists from the moment the exercise
comes up, so an exercise reached but not yet started is a real state rather than
a gap. Its Prescription is a copy taken then, not a live reading, and it may have
none at all — an exercise in an ad-hoc Session, or one added mid-Session, was
never prescribed anything, which leaves it with one row instead of a plan's
worth. It may carry one Note.
_Avoid_: Exercise log, slot, block

**Note**:
Words about what happened to one Session Exercise on its day — "seat height 4",
"left shoulder sore". One short line, optional, typed on the logging screen and
read back with the sets it belongs to, and under Last Time the next time the
Exercise comes up. Never parsed, never a target, and nothing is derived from it.
It belongs to the day, not the Exercise: there is no note that sticks to an
Exercise until changed. A Session Exercise holding a note but no sets is not
kept, and the note goes with it.
_Avoid_: Comment, memo, cue
_German_: Notiz, plural Notizen

**Set Entry**:
One logged set within a Session Exercise: the reps performed and the weight used,
either typed by the user or started from Last Time and ticked as shown.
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
_German_: Satz, plural Sätze; reps are Wdh. on a label, written out as Wiederholungen in sentences and VoiceOver; no external load (`BW`) is `KG`, for Körpergewicht

**Last Time**:
The most recent Session containing an Exercise, and every set performed against
it there — the reference shown when that Exercise comes up again. Read within
the Session's Routine first, so arm-day curls are not pull-day curls; when this
Routine has never performed it, or the Session has no Routine, it is the last
time the Exercise was done anywhere. Shown whole and verbatim above the open
row, whose fields start from the set the row lines up with. An Exercise
appearing twice in one Session has two nodes, and Last Time is both, each with
its Note.
_Avoid_: Previous, last set, suggested weight
_German_: Letztes Mal

**Open Row**:
The one row on the logging screen that is open for input: the set you are doing.
It is the first row the Session still owes — the earliest exercise with a row
left, and the earliest row in it — and it walks down the screen on its own as
rows are ticked. Exactly one exists anywhere on the screen, and a Session whose
every planned row is written has none at all. Derived from what is written, never
stored, so a cold launch lands on the right row.
_Avoid_: Cursor, active row, current set, focus

**Rest**:
The time since the latest set of the Session in progress was ticked, on the
logging screen or the lock screen. It counts up and never down: a reading, with
no target, no alert and one tone at any length. Shown quietly on the open row
and in the corner of the lock screen. Held in memory and in the Live Activity,
never in the store, so no history surface can show it or add it up. Deleting a
set stops it until the next tick.
_Avoid_: Rest timer, countdown, rest target
_German_: Pause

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
_German_: Zuletzt verwendet

**Personal Best**:
The heaviest Set Entry ever recorded against an Exercise, ties broken by reps.
A readout of what happened, never a suggestion of what to do next — the moment
it recommends, it has become the progression this app does not do. It belongs on
that Exercise's own history, never on the history list. Mid-Session it is shown
only after the set that beat it, as the chevron `PB` mark on that row — never
before a set, so it is never a target. In a finished Session's detail the mark
is a badge: tapping it shares that one best as an image card through the system
share sheet. Nothing is posted by the app, and no best is ever counted.
_Avoid_: PR, record, target, goal
_German_: Bestleistung

### Body weight

**Weight Entry**:
A single body-weight measurement, **typed by the user** — there is no import,
and nothing else can write one. Distinct from the weight on a Set Entry, which
is a load lifted, not a body mass. The `WEIGHT` tab is a list of these and the
trend read off them, and it is the whole of what the app knows about a body.

Because nothing else writes one, the list is the only record of a weigh-in there
is, which is what makes deleting one both possible and the only way to correct
it — there is no edit. A number the user did not type is not their claim, the
same rule Last Time holds to on the logging screen.
_Avoid_: Weigh-in, measurement, check-in, import, sync
_German_: Gewicht; a single weigh-in is a Check-in, counted `1 CHECK-IN` / `3 CHECK-INS`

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
> had all of them until the MVP cut; their definitions are in this
> file's history and the removed code is on `archive/full-scope-v1`. If one of
> them comes back, it comes back with a new argument, not by reviving the word.
