# Kaizen

A personal iOS progression tracker: the fitness plan you set, the body changes you
photograph, and the lifts you log. Everything lives on the device.

## Language

### Planning

**Plan Targets**:
The planned values for a normal week — calories, macros, steps, cardio. There is
exactly one set of them, and they are values the user *sets*, never measured.
_Avoid_: Goals, budget, macros (as a noun for the whole set)

**Routine**:
A reusable, named, ordered list of exercises the user builds once and trains from
repeatedly — "Push Day". A template; nothing about it records what happened. It
prescribes the exercises, their order, and what to do on each of them — see
Prescription. It never records what was done; that is a Session.
_Avoid_: Workout, plan, program, template, split

**Routine Exercise**:
One exercise as it appears within a Routine, holding its place in the order and
its Prescription. The counterpart to a Session Exercise: a Routine Exercise is
intended, a Session Exercise is performed. The same exercise may appear twice in
one Routine.
_Avoid_: Slot, target, planned exercise

**Prescription**:
What a Routine Exercise asks for: a number of sets, a rep target and a weight.
Written at a desk, once, and read by the logging screen, which lays out that many
rows and shows those numbers in them. A plan, never a cap — doing a fourth set of
three is ordinary, and nothing records that you did. It is the only thing that
can plan an exercise never performed before, which is why it exists; a plan
derived from history has nothing to say there. A Session Exercise *copies* the
one that applied to it when it came up, so editing a Routine can no more change
a Session in progress than it can change a finished one.
_Avoid_: Goal, target (bare), programming, prescribed weight (as a thing on its
own)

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
never prescribed anything, which is what leaves its fields empty and unghosted.
_Avoid_: Exercise log, slot, block

**Set Entry**:
One logged set within a Session Exercise: the reps performed and the weight used.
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
user's own convention and a number they did not type is not their claim. What a
field may arrive holding is the Prescription, as a Ghost, and never this. An
Exercise appearing twice in one Session has two nodes, and Last Time is both.
_Avoid_: Previous, last set, suggested weight, prefill

**Ghost**:
A Prescription's number shown dim inside an empty field on the logging screen,
which is what gets written if nothing is typed over it. The field is genuinely
empty and the number is dim rather than entered, so that typing replaces it
rather than editing it, and so that a set nobody typed looks different from one
they did. A Ghost is only ever the Prescription — never Last Time.
_Avoid_: Default, placeholder, suggestion, prefill

**Open Row**:
The one row on the logging screen that is open for input: the set you are doing.
It is the first row the Session still owes — the earliest exercise with a row
left, and the earliest row in it — and it walks down the screen on its own as
rows are ticked. Exactly one exists anywhere on the screen, and a Session whose
every planned row is written has none at all. Derived from what is written, never
stored, so a cold launch lands on the right row.
_Avoid_: Cursor, active row, current set, focus

**Personal Best**:
The heaviest Set Entry ever recorded against an Exercise, ties broken by reps.
A readout of what happened, never a suggestion of what to do next — the moment
it recommends, it has become the progression this app does not do. It belongs on
that Exercise's own history, never on the history list and never in front of
someone mid-set.
_Avoid_: PR, record, target, goal

### Body progress

**Weight Entry**:
A single body-weight measurement, imported from Apple Health or entered by hand.
Distinct from the weight on a Set Entry, which is a load lifted, not a body mass.
_Avoid_: Weigh-in, measurement

**Check-in**:
A dated record of body progress: photos in fixed poses, and the body weight at
that time.
_Avoid_: Progress entry, snapshot, update

**Pose**:
One of the three fixed camera angles a Check-in photo can occupy — front, side,
back. Fixed so two Check-ins are always comparable like-for-like.
_Avoid_: Angle, view, shot
