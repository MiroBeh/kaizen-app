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
prescribes exercises and their order only — never a set count, a rep range or a
weight.
_Avoid_: Workout, plan, program, template, split

**Routine Exercise**:
One exercise as it appears within a Routine, holding its place in the order and
nothing else. The counterpart to a Session Exercise: a Routine Exercise is
intended, a Session Exercise is performed. The same exercise may appear twice in
one Routine.
_Avoid_: Slot, target, prescription, planned exercise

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
it. Exists from the moment the exercise comes up, so an exercise reached but not
yet started is a real state rather than a gap.
_Avoid_: Exercise log, slot, block

**Set Entry**:
One logged set within a Session Exercise: the reps performed and the weight used.
Always a working set — warm-ups are not logged. A Set Entry only exists once
performed; there is no blank set waiting to be filled in. The weight is
kilograms, and its *meaning* belongs to the user: whether it counts the bar, and
whether a dumbbell figure is one hand or the pair, is their own convention held
consistently. The app asserts none and validates none, which is why showing the
weight entered last time on the same exercise is what has to hold the convention
steady. No weight at all means no external load, never zero.
_Avoid_: Set (bare, ambiguous with the collection), rep, log line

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
