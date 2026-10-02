# Kaizen – Progression Tracker

## Vision
A personal iOS app that shows my fitness plan, my body progress and the lifts I
log, at a glance. The look is a lean, tactical dark HUD — monochrome black and grey, monospaced uppercase readouts — without any game mechanics. No XP, ranks, or achievements in the MVP; the styling is purely visual.

## Platform & Tech Stack
- **Platform:** Native iOS (iPhone)
- **UI:** SwiftUI
- **Health data:** HealthKit (read-only access to body weight)
- **Persistence:** SwiftData, stored on the device only
- **Photos:** Stored in the app's own sandbox, not in the system photo library
- **Backend / sync:** None in the MVP (iCloud or a backend is a later option)

## MVP Features

### 1. Stats (Overview)
Shows my **planned values for a normal week**. These are targets I set manually, not logged actuals.

| Stat | Type | Unit |
|---|---|---|
| Calories | daily target | kcal |
| Protein | daily target | g |
| Fat | daily target | g |
| Carbs | daily target | g |
| Steps | daily target | steps |
| Cardio | weekly plan | minutes / sessions |

**Body weight trend**, shown as three change indicators:
- Change over the **last week**
- Change over the **week before**
- Change over the **last month**

> Proposal: calculate changes from 7-day average weights rather than single weigh-ins, since daily weight fluctuates a lot.

### 2. Plan (Edit Targets)
- Form for changing all planned values (kcal, macros, steps, cardio)
- Changes take effect right away on the Stats overview
- Optional: keep a history of plan changes (e.g. "cut phase started on …")

### 3. Apple Health Weight Import
- Ask for HealthKit permission for `bodyMass` (read only)
- Import historical weight entries on first launch
- Sync new entries when the app opens
- Fallback: add weight entries manually

### 4. Progress (Photo Check-ins & Compare)
- Add a check-in: take a photo with the camera or pick one from the library
- Each check-in stores the date, one or more photos (e.g. front / side / back), and optionally the weight at that time (taken from Health data)
- Timeline / gallery of all check-ins
- **Compare:** side-by-side view of two check-ins you pick (e.g. today vs. 3 months ago), showing both dates and the weight difference

### 5. Train (Workout Tracker)
Logs **what was actually lifted** — the one place the app records actuals rather
than targets.

- **Routines**: a reusable, ordered list of exercises, each prescribing a set
  count, a rep target and a weight
- **Sessions**: one performed instance, started from a Routine or ad-hoc, logged
  set by set as reps and weight in kilograms
- **History**: a journal of days, with a per-exercise history carrying a
  personal best and a top-set sparkline
- **Last time**: what you lifted on this exercise last time, shown read-only at
  the moment of entry
- A bundled catalog of ~70 exercises, plus any the user creates

The build-ready spec is [`docs/workout-tracker-spec.md`](docs/workout-tracker-spec.md):
the domain model, `KaizenSchemaV2`, the screen flow, the seed catalog format and
the history surfaces. The decisions behind it are in
[`docs/adr/`](docs/adr/) and the glossary is [`CONTEXT.md`](CONTEXT.md).

## Visual Design: Monochrome Dark HUD
- **Colors:** Black-grey monochrome palette — near-black backgrounds (`#0C0C0D`, `#111113`, `#161618`), dark grey panels (`#1D1E21`, `#26272A`, `#2C2D30`), mid grey for borders and secondary text (`#4A4C51`, `#909297`), light grey / white for primary text (`#E6E6E8`, `#FFFFFF`). No colored accents.
- **Typography:** Monospaced, uppercase labels (e.g. `PROTEIN // 180G`)
- **UI elements:**
  - Stats as HUD-style bars and counter readouts
  - Weight trend shown with ▲ ▼ arrows and typographic emphasis rather than color
  - Corner brackets, thin grid lines, subtle scanline texture
- **Motion:** Short "boot-up" animation when Stats loads, tick-up animation on numbers

## Screen Structure
The app uses a four-tab bottom navigation:
1. **Stats** (overview): planned stats and weight trend
2. **Plan** (edit): change planned values
3. **Progress** (photos): check-in gallery and side-by-side compare
4. **Train** (workout tracker): routines, logging a session, lifting history

`Train` is appended last rather than slotted in, for muscle memory and because
putting `Progress` at the right edge would leave its label inside the app's own
20pt gutter.

## Out of Scope (MVP)
- Logging actual daily intake, steps or cardio against the plan. **Lifting is
  logged** — see *Train* above; nothing else is, and nothing is ever logged
  against the planned values, which stay targets-only
- Volume, 1RM, progression, rest timers and session duration — the workout
  tracker records what you lifted and does not add it up or grade it
- Game mechanics (XP, ranks, achievements)
- Cloud sync / backend
- Apple Watch app / widgets

## Possible Future Extensions
- Log actual *intake* against targets (plan vs. actual completion percentage)
- Read steps and workouts from HealthKit automatically
- iCloud sync and backup for data and photos
- Swipe slider or ghost overlay for photo comparison
- Game mechanics: ranks, streaks, achievements
- Home screen widget showing the weight trend

## Open Questions
- Units: kg only, or kg/lb switchable?
- Weight trend: 7-day averages or raw values (see proposal above)?
- Photo check-ins: fixed poses (front/side/back) or free-form?
- Reminder notification for regular check-ins (e.g. weekly)?

---

# Prototype

A SwiftUI prototype of all three tabs, built to the design in `Design.html`. Open
`Kaizen.xcodeproj` and run.

## Running it

```
make doctor                        # checks the toolchain, signing, your phone
make sim                           # build and run in a simulator
make test                          # run the unit tests
make install                       # back up, build, and install on your iPhone
```

`make` on its own lists every target, `backup`, `restore`, `logs`, `files`,
`devices` and `clean` among them. Each is one line that calls the matching
script in `scripts/`, which is still the source of truth and still works called
directly. Flags go in as variables:

```
make sim TAB=plan RESET=1
make test FILTER=WeightTrendTests
make restore BACKUP=backups/20260927T094100
```

`docs/WORKFLOW.md` is the full account: first-time setup, what keeps your data
across updates, how to change a `@Model` without losing it, and what CI runs.

The simulator seeds ~120 days of sample weights and four check-ins so there is
something to look at. All of it comes from one curve in
`SampleData.weight(daysAgo:withNoise:)`, so the sparkline, the trend deltas and
the weights next to each photo agree with each other. **A build on your phone
starts empty**, so your own weigh-ins are never mixed with invented ones;
`-seedSampleData` asks for them anyway.

Debug launch arguments (`Product ▸ Scheme ▸ Edit Scheme ▸ Arguments`, or the
variables on `make sim` / the flags on `scripts/sim.sh`):

| Argument | Effect |
|---|---|
| `-startTab plan` | Opens straight to a tab (`stats`, `plan`, `progress`, `train`) |
| `-openCompare` | Opens Compare on the oldest and newest check-ins |
| `-openEditor` | Opens the new-check-in sheet |
| `-seedSampleData` | Seeds the sample history anywhere, including on a phone |
| `-noSampleData` | Starts empty in the simulator too |
| `-resetData` | Wipes the store and re-seeds (on a phone, needs `-resetDataForce`) |

## Layout

```
Kaizen/
  App/          KaizenApp, RootView (tab shell + first-launch bootstrap)
  Design/       HUD tokens, panels, readouts, controls, sparkline, tab bar
  Models/       PlanTargets, WeightEntry, CheckIn, ProgressPhoto,
                Exercise, Routine, Session, catalog seed state, schema version
  Services/     WeightTrend, TrainingHistory, HealthKitService, PhotoStore
  Features/     Stats, Plan, Progress, Train
  Resources/    exercise-catalog.json — the bundled seed catalog
  Support/      ModelStore, sample data, exercise catalog seeder,
                placeholder photos, launch options
KaizenTests/    Trend maths, store and migration safety, plan arithmetic,
                seeding, set-weight input, the training model and its history
scripts/        doctor, sim, test, device (install / backup / restore / logs)
docs/           WORKFLOW.md
Makefile        shorthand for the scripts — `make` lists the targets
```

The design system lives entirely in `Design/`. `HUD` holds the palette and
metrics, and the `Text` extensions in `HUDTheme.swift` carry the tracking values
from the spec, so a screen never hard-codes a colour or a letter-spacing.

## Decisions taken on the open questions

These were open in the spec; the prototype picks one so it can be built, and each
is easy to revisit.

- **Units:** kg only. A `lb` toggle would touch every readout, so it is worth
  doing deliberately rather than as a prototype flag.
- **Weight trend:** 7-day averages, as proposed. `WeightTrend` compares week 0 to
  week 1, week 1 to week 2, and week 0 to a window 23–30 days back. The
  sparkline is a centred 7-day rolling mean, with gaps carried forward so the
  line stays continuous. The Stats screen says so under the deltas.
- **Poses:** fixed — front, side, back. Compare switches both sides at once, so
  a comparison is always like-for-like. A check-in may have any subset; Compare
  says which side is missing a pose rather than silently showing a placeholder.
- **Reminders:** not built. Nothing in the model blocks it.

## What is real and what is not

Real: SwiftData persistence, the trend maths, photo capture and sandbox storage,
plan editing with a draft/save cycle, and the HealthKit import path.

Stubbed: seeded check-ins use a rendered silhouette instead of a photograph.
They are written through `PhotoStore` as ordinary JPEGs, so they exercise the
same code path a real capture does.

Two deliberate departures from the mock, both easy to undo:

- Corner brackets on a gallery card mark **selection**. The mock draws them on
  every card; on a grid of four that reads as noise and leaves nothing to
  distinguish the two cards picked for Compare.
- The Stats header shows the real Health status (`NOT LINKED`, `SYNCING…`,
  `HEALTH SYNC 07:42`) where the mock always shows a sync time.

## Known gaps

- Plan-change history ("cut phase started on …") is not implemented; it was
  listed as optional. `PlanTargets.updatedAt` is the hook for it.
- The camera path cannot be exercised in the simulator; the library picker can.
- Nothing exports the data from inside the app. Backups go through
  `scripts/device.sh backup`, which needs this Mac and a cable.
- No UI tests. The 27 unit tests cover the trend maths, the store and the
  seeding rules; the screens themselves are only checked by running them.
