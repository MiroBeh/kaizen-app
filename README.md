# Kaizen – Progression Tracker

## Vision
A personal iOS app that answers two questions at a glance: **what do I weigh,
and what did I lift?** The look is a lean, tactical dark HUD — monochrome black
and grey, monospaced uppercase readouts — without any game mechanics. No XP,
ranks, or achievements; the styling is purely visual.

Two features is the whole scope, and it is a decision rather than a starting
point: see [ADR 0001](docs/adr/0001-the-mvp-is-body-weight-and-the-lifts.md) for
what was cut and why, and `design/` for the three redesigns it was chosen from.

## Platform & Tech Stack
- **Platform:** Native iOS (iPhone)
- **UI:** SwiftUI
- **Persistence:** SwiftData, stored on the device only
- **Backend / sync:** None (iCloud or a backend is a later option)
- **Permissions / entitlements:** none. The app asks for nothing.

## MVP Features

Two tabs: **WEIGHT** and **TRAIN**.

### 1. Weight
Every weigh-in, and the trend read off them. Nothing here is a target, and
everything here was typed —
[ADR 0001](docs/adr/0001-the-mvp-is-body-weight-and-the-lifts.md).

- **The entry list** — every weigh-in, newest first, with what it moved
- **Swipe a row to delete it**, which is also the only way to correct one. The
  list is the only record of a weigh-in there is, so a typo has to be removable
- **Manual entry**, which is the only way in
- **A 7-day average**, which is the headline number
- **Three change indicators** — the last week, the week before, and the last
  month — all computed from 7-day averages rather than single weigh-ins, since
  day-to-day body weight swings by a kilo on water alone
- **A 90-day sparkline**

### 2. Train (Workout Tracker)
Logs **what was actually lifted** — the one place the app records actuals.

- **Routines**: a reusable, ordered list of exercises, each prescribing a set
  count and nothing else — no rep target and no weight, because both are decided
  set by set under the bar
  ([ADR 0002](docs/adr/0002-logging-is-ticking-off-the-sets-you-planned.md))
- **Sessions**: one performed instance, started from a Routine or ad-hoc, logged
  set by set as reps and weight in kilograms
- **History**: a journal of days, with a per-exercise history carrying a
  personal best and a top-set sparkline
- **Last time**: what you lifted on this exercise last time in this Routine (or
  anywhere, the first time in it), shown above the input and filled into it
- A bundled catalog of exercises, plus any the user creates

The build-ready spec is [`docs/workout-tracker-spec.md`](docs/workout-tracker-spec.md):
the domain model, the screen flow, the seed catalog format and the history
surfaces. The decisions behind it are in [`docs/adr/`](docs/adr/) and the
glossary is [`CONTEXT.md`](CONTEXT.md).

## Visual Design: Monochrome Dark HUD
- **Colors:** Black-grey monochrome palette — near-black backgrounds (`#0C0C0D`, `#111113`, `#161618`), dark grey panels (`#1D1E21`, `#26272A`, `#2C2D30`), mid grey for borders and secondary text (`#4A4C51`, `#909297`), light grey / white for primary text (`#E6E6E8`, `#FFFFFF`). No colored accents.
- **Typography:** Monospaced, uppercase labels (e.g. `LAST WEEK  ▼ 0.6`)
- **UI elements:**
  - Stats as HUD-style readouts and panels
  - Weight trend shown with ▲ ▼ arrows and typographic emphasis rather than colour
  - Corner brackets, thin grid lines, subtle scanline texture
- **Motion:** Short "boot-up" animation when a tab loads, tick-up animation on numbers

The design system lives in `Kaizen/Design/` and owns every colour and tracking
value; no screen hard-codes either.

### The brand

The app icon is a **weight plate** — one white ring and one white hub on
`#0A0A0B` — and the App Store name is **Kaizen — Gym Logbook**. The pitch is
that the thing being replaced is a notebook, not a coach. The brand takes no
colour the app does not already have: `AccentColor` is pure white, which is
`HUD.accent`.

It was chosen from three directions and nine icons, drawn in
[`design/branding.html`](design/branding.html). The decision, the
store copy, and the name check behind it are
[ADR 0004](docs/adr/0004-the-brand-is-a-plate-and-a-logbook.md) — including the
part worth knowing before launch day, which is that a near-identical
*Kaizen: Workout App* already exists with the same local-only pitch.

## Out of Scope
- **The Apple Health import.** Removed with the permission flow, the
  entitlement and the de-duplication key it needed. A number the user did not
  type is a claim the app made on their behalf — the same rule the logging
  screen already held to
- **The Plan tab** — calories, macros, steps and cardio targets. Removed: they
  were values the app displayed back without ever logging against them
- **Photo check-ins and Compare** — the camera, the three fixed poses, the
  gallery and the side-by-side. Removed; the code is on `archive/full-scope-v1`
- Logging actual daily intake, steps or cardio. **Lifting is logged** — see
  *Train* above; nothing else is
- Volume, 1RM, progression, rest timers and session duration — the workout
  tracker records what you lifted and does not add it up or grade it
- Game mechanics (XP, ranks, achievements)
- Cloud sync / backend
- Apple Watch app / widgets

## Possible Future Extensions
- Apple Health import, if the four taps a morning ever turn out to matter
- iCloud sync and backup
- Game mechanics: ranks, streaks, achievements
- Home screen widget showing the weight trend
- Photo check-ins, if they come back — with a new argument, from `archive/full-scope-v1`

## Open Questions
- Units: kg only, or kg/lb switchable?

---

# Prototype

The app's design is [`design/current.html`](design/current.html), which tracks
the built screens rather than proposing them. Open `Kaizen.xcodeproj` and run.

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

The simulator seeds ~120 days of sample weights, plus a few Routines with
finished Sessions behind them, so there is something to look at. The weights all
come from one curve in `SampleData.weight(daysAgo:withNoise:)`, so the
sparkline, the trend deltas and the entry list agree with each other. **A build
on your phone starts empty**, so your own weigh-ins are never mixed with
invented ones; `-seedSampleData` asks for them anyway.

The exercise catalog is *not* sample data — it seeds on the phone too, from
`Kaizen/Resources/exercise-catalog.json`, because it is the app's own content
rather than a demo convenience. `-noSampleData` does not turn it off.

Debug launch arguments (`Product ▸ Scheme ▸ Edit Scheme ▸ Arguments`, or the
variables on `make sim` / the flags on `scripts/sim.sh`):

| Argument | Effect |
|---|---|
| `-startTab train` | Opens straight to a tab (`weight`, `train`) |
| `-seedSampleData` | Seeds the sample history anywhere, including on a phone |
| `-noSampleData` | Starts empty in the simulator too |
| `-resetData` | Wipes the store and re-seeds (on a phone, needs `-resetDataForce`) |

## Layout

```
Kaizen/
  App/          KaizenApp, RootView (tab shell + first-launch bootstrap)
  Design/       HUD tokens, panels, readouts, controls, inputs, sparkline, tab bar
  Models/       WeightEntry, Exercise, Routine, Session, catalog seed state,
                the schema version
  Services/     WeightTrend, TrainingHistory, SessionLifecycle
  Features/     Weight, Train
  Resources/    exercise-catalog.json — the bundled seed catalog
  Assets.xcassets/  AppIcon (the plate, 1024) and AccentColor (white)
  Support/      ModelStore, sample data, exercise catalog seeder, launch options
KaizenTests/    Trend maths, store safety, weigh-ins, seeding, set input,
                the training model, its history and the session lifecycle
design/         current.html — the design the app renders;
                branding.html — the icon and store copy it was chosen from
scripts/        doctor, sim, test, device (install / backup / restore / logs)
docs/           WORKFLOW.md, the workout-tracker spec, adr/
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
  week 1, week 1 to week 2, and week 0 to the week 30–36 days back, so
  the month delta spans 30 days between the windows' centres. The
  sparkline is a centred 7-day rolling mean, with gaps carried forward so the
  line stays continuous. The `WEIGHT` tab says so under the deltas.
- **Sparkline window:** 90 days on the `WEIGHT` tab, against the three deltas'
  week / week-before / month. Drawing 30 days above three readouts of the same
  30 days made the chart a redrawing of the numbers beside it.
- **Correcting a weigh-in:** delete it and retype. An edit sheet is two fields
  and a save cycle to avoid retyping one number — see ADR 0001.
- **Reminders:** not built. Nothing in the model blocks it.

## What is real and what is not

Real, end to end: SwiftData persistence, the trend maths, typing and deleting a
weigh-in, and the whole of the training tracker — Routines, Sessions, per-set
logging, history and the per-exercise personal best.

Nothing is stubbed. The silhouette placeholder and the fake JPEGs went with the
check-ins, and the HealthKit path went with ADR 0001.

What the screens may not do — no number ever placed in an input, nothing that
says you fell short, nothing added up — is written up in
[`design/README.md`](design/README.md), with the decisions behind each rule.

## Known gaps

- A weigh-in cannot be edited, only deleted and retyped. That is deliberate;
  see ADR 0001.
- Nothing exports the data from inside the app. Backups go through
  `scripts/device.sh backup`, which needs this Mac and a cable.
- No UI tests. The unit tests cover the trend maths, the store and its
  migrations, the seeding rules, set input and the session lifecycle; the
  screens themselves are only checked by running them.
