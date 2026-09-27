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
repeatedly — "Push Day". A template; nothing about it records what happened.
_Avoid_: Workout, plan, program, template, split

### Training

**Session**:
One performed instance of training, on a date, holding what was actually lifted.
The counterpart to a Routine: a Routine is what you intend, a Session is what you
did.
_Avoid_: Workout, log, entry, activity

**Exercise**:
A named movement that can be trained — "Barbell Bench Press". Either seeded from
the bundled catalog or created by the user.
_Avoid_: Movement, lift, activity

**Session Exercise**:
One exercise as it appears within a Session, holding the sets performed against
it. Exists from the moment the exercise comes up, so an exercise reached but not
yet started is a real state rather than a gap.
_Avoid_: Exercise log, slot, block

**Set Entry**:
One logged set within a Session Exercise: the reps performed and the weight used.
Always a working set — warm-ups are not logged. A Set Entry only exists once
performed; there is no blank set waiting to be filled in.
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
