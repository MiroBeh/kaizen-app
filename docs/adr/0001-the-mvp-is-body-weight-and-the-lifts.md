# 1. The MVP is body weight and the lifts

Status: Accepted, 2026-10-23
Design: [`design/current.html`](../../design/current.html)
Archive: branch `archive/full-scope-v1`, at `70762c4` — the four-tab app, with
the code for everything this record removes

## Context

The app was four tabs and five features: planned nutrition targets (`STATS`
showing them, `PLAN` setting them), photo check-ins with a side-by-side compare,
an Apple Health weight import, and the workout tracker. Two of those tabs and
one of those integrations were doing less work than they cost.

## Decision

**The app is two features: body weight, and the lifts.** Two tabs, `WEIGHT` and
`TRAIN`.

**Nutrition targets are gone** — calories, protein, fat, carbs, steps, cardio,
and both tabs that served them.

**Photo check-ins are gone** — the camera, the three fixed poses, the sandbox
photo store, the gallery, the editor and Compare.

**A weigh-in is typed.** There is no Apple Health import, no HealthKit
entitlement, no permission flow and no sync. The app requests no permissions at
all and ships no entitlements file.

**A weigh-in can be deleted by swiping its row, and that is also the only way to
correct one.** There is no edit.

## Why

**The Plan tab was a form feeding a readout of itself.** The targets were set on
`PLAN` and read back on `STATS`, and nothing was ever logged against them — that
was the stated scope, not an oversight. A target with no actual against it
cannot be met, missed or progressed; it can only be re-typed. Two of four tabs
existed to let the user maintain a copy of numbers they had decided elsewhere.

**Check-ins were a second, worse weight history with photographs attached.** A
check-in stored a date and a body weight copied off the nearest weigh-in, so one
measurement lived in two tables and the copy could not be corrected. The
photographs are a real feature and a motivating one; they are also a camera, a
file store, three poses, a gallery, a comparison and an editor — more surface
than the two features being kept have between them.

**The Health import was the only reason the app asked for anything.** It meant
an entitlement, a usage-description string, a permission sheet, an authorisation
state to render, a de-duplication key on every row, and a failure mode that
existed purely because HealthKit does not run in the simulator. What it bought
was saving four taps on a morning that already involves standing on a scale and
reading a number off it.

**It was also the one place the app broke its own rule.** Of Last Time,
[ADR 0002](0002-logging-is-ticking-off-the-sets-you-planned.md) holds that *the
app never writes it into an input, because a number they did not type is not
their claim* — and then the weight tab wrote numbers nobody typed. Now the rule
is the app's throughout rather than the training tab's local habit.

**Deleting is what removing the import made necessary.** Before, a deleted row
came back on the next sync. Now the entry list is the only record of a weigh-in
there is, so a typo is permanent unless it can be removed.

**What is kept is what gets used.** `TRAIN` is the only screen anyone opens with
a barbell waiting; `WEIGHT` is a ten-second visit each morning. Neither needed
anything that was cut, and both were competing with it for the tab bar.

## Consequences

- `AppTab` has two cases. `-startTab` takes `weight` or `train`.
- **No migration was needed, and none exists.** The app has not shipped, so no
  phone holds a Kaizen store and there is no older shape for a stage to read.
  The schema is one `KaizenSchemaV1` at `1.0.0` with no stages. The versioning
  machinery stays because the first release is what makes it load-bearing — see
  `KaizenSchema.swift` and `docs/WORKFLOW.md`, which both say plainly that the
  rules begin at release.
- Six design components went with the screens that used them: `HUDStatCell`,
  `HUDStatPair`, `HUDSegmentedControl`, `HUDMacroBar`, `HUDStepperRow` and
  `BodySilhouette`.
- `WeightTrend` carries a `seriesDays` window: the `WEIGHT` tab draws a quarter
  where the old `STATS` panel drew a month. The three change indicators stay
  fixed at a week, the week before and a month, and a test pins that they do not
  follow the chart.
- `WeightSource` keeps two cases, `manual` and `sample`; the second never
  reaches a device. A store holding the old `appleHealth` string reads back as
  `.manual`, and a test pins that.
- `CONTEXT.md` lost **Plan Targets**, **Check-in** and **Pose**, and gained
  **Trend**. The glossary is the app's vocabulary, and those three words no
  longer name anything in it.

## Rejected

**Dropping the tab bar entirely**, putting both features on one screen, as the
third redesign drew it. Two tabs is where that question is live, and the logging
screen settles it: a Session is a long stay on `TRAIN` and a weigh-in is a
ten-second visit, so the way back has to be visible rather than remembered.

**A gentler cut that kept weight-only check-ins** — the dated note without the
photographs. That is the weigh-in list on the `WEIGHT` tab, so the feature
survives under the name it should always have had.

**Keeping the Health import behind a setting.** A toggle does not remove the
entitlement, the permission sheet, the usage string, the source case or the
de-duplication key; it adds a branch to all of them. The surface is the cost,
not the default.

**An edit sheet for a weigh-in.** Two fields and a save cycle to change a value
that can be deleted and retyped in the time the screen takes to open. Delete and
retype is also honest about what happened: the wrong number was never a
measurement.

**A confirmation dialog on the delete.** This repo confirms a delete that takes
something *else* with it — a Session's every set, a Routine whose name past
Sessions still resolve ([ADR 0003](0003-logged-history-is-never-reachable-by-a-delete.md)).
A weigh-in owns nothing, the swipe is already the deliberate act, and a dialog
would put friction on the only path there is to fixing a typo.

**Swipe-to-delete *and* a visible `−` per row**, as the logging screen has. That
`−` is there because a set sits among four others in a panel you are looking at
mid-lift, and reaching for a swipe with a barbell waiting is worse than a
button. A weight list is ninety rows read at rest; ninety delete buttons is
noise.
