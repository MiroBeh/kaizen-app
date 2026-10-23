# ADR 0005 — The MVP is body weight and the lifts, and nothing else

**Status:** accepted, 2026-10-23 — **amended 2026-10-23**, see *Amendment* below
**Supersedes:** the five-feature MVP in `README.md`
**Design:** [`design/option-a-hud-lite.html`](../../design/option-a-hud-lite.html)
**Archive:** branch `archive/full-scope-v1`, at `70762c4`

## Amendment — the migration was never needed

Written on the assumption that this change meets a store that already exists.
It does not: **the app has not shipped, and no phone holds a Kaizen store.**

Two sections below are therefore historical rather than current. *What this cost,
and who pays it* argues about orphaned photographs and a tested migration path;
both described a cost nobody was ever going to pay. What actually happened:

- `KaizenSchemaV3`, the two lightweight stages, the nested V1 shapes, both
  checked-in fixture stores and the two migration tests are **gone**. The schema
  collapsed to a single `KaizenSchemaV1` at `1.0.0` with no stages, which is
  what a pre-release app should have had throughout.
- There are **no orphaned photographs**, because there are no photographs. No
  install exists to have taken any.
- The versioning machinery stays — `VersionedSchema`, `SchemaMigrationPlan`, and
  `migrationIsDeclared` asserting one stage per version step. The first release
  is what makes it load-bearing, and a schema is far harder to add a version to
  after the fact than before.

The reasoning for *the cut itself* — everything above and below this section — is
unaffected. Only the cost of carrying it out was overstated.

See also [ADR 0006](0006-weight-is-typed-not-imported.md), which removes the
Apple Health import this ADR left in place.

## The decision

The app keeps **two** features: body weight, and the lifts. Four tabs become
two — `WEIGHT` and `TRAIN`. Photo check-ins, Compare, and the whole Plan tab are
removed from the code, the store and the written record.

Three models leave the schema: `PlanTargets`, `CheckIn` and `ProgressPhoto`.
`KaizenSchemaV3` is the version that no longer has them.

## Why

**The Plan tab was a form feeding a readout of itself.** Calories, protein, fat,
carbs, steps and cardio were values the user set on `PLAN` and then read back on
`STATS`. Nothing was ever logged against any of them — that was the MVP's own
stated scope, and `README.md` listed it under *Out of Scope* in the same breath
as it listed the tab under *MVP Features*. A target with no actual against it
cannot be met, missed, or progressed; it can only be re-typed. Two of four tabs
and roughly 340 lines of view code existed to let the user maintain a copy of
numbers they had decided elsewhere.

**Check-ins were a second, worse weight history with photographs attached.** A
`CheckIn` stored a date and a body weight copied off the nearest `WeightEntry` —
so the same measurement lived in two tables, and the one in `CheckIn` was a
snapshot that could not be corrected. The photographs are a real feature and a
genuinely motivating one; they are also a camera, a sandbox file store, three
fixed poses, a gallery, a side-by-side comparison and an editor, which is more
surface than the two features being kept have between them.

**What is kept is what gets used mid-set.** `TRAIN` is the only screen anyone
opens with a barbell waiting, and `WEIGHT` is a ten-second visit each morning.
Neither needed anything that was cut, and both were competing with it for the
tab bar.

## What this cost, and who pays it

**Photographs already taken are not deleted, and are no longer reachable.** The
migration drops the rows that named the files; the JPEGs stay in
`Application Support/Photos/`. A schema change that deleted a user's
photographs would have no way back, so the conservative half of a one-way cut is
to orphan the bytes rather than destroy them. They can be pulled off with
`scripts/device.sh backup`. This is the one place the cut leaves a mess on
purpose — see *Still to settle* in `design/README.md`.

**Plan targets are gone for good.** They were seven integers with no history
behind them, and nothing read them but the screen that set them.

**The weigh-ins and the Sessions survive, and that is tested rather than
asserted.** `StoreTests.theShippedV2StoreMigrates` opens
`KaizenTests/Fixtures/v2.store` — a store written by the four-tab build, with
check-ins and plan targets in it — under `KaizenSchemaV3` and reads the
weigh-ins and the logged Session back. Removing the V2→V3 stage makes it fail
with seven assertion failures rather than pass quietly, which was checked.

## What was rejected

**Keeping the three models in the schema and only removing their screens.** It
is the smaller change and it is worse: the store would carry tables nothing can
reach, `SampleData` would keep seeding into them, and every future schema
version would have to go on declaring shapes the app has no concept of. The
nested-in-`KaizenSchemaV1` shapes already pay that cost, and they pay it in the
one place where it buys something — the migration.

**Dropping the tab bar entirely**, as `design/option-c-one-screen.html` draws
it. Two tabs is where that question is live, and the logging screen settles it:
a Session is a long stay on `TRAIN`, so the way back to the other feature has to
be visible rather than remembered. `HUDTabBar` carries the argument.

**A gentler cut that kept weight-only check-ins** — the dated note without the
photographs. That is the `WeightEntry` list on the `WEIGHT` tab, which this
change adds, so the feature survives under the name it should always have had.

## Consequences

- `AppTab` has two cases. `-startTab` takes `weight` or `train`;
  `-openCompare` and `-openEditor` are gone, as are `--compare` and `--editor`
  on `scripts/sim.sh`.
- `HUDStatCell`, `HUDStatPair`, `HUDSegmentedControl`, `HUDMacroBar`,
  `HUDStepperRow` and `BodySilhouette` are deleted. All six were display
  components for the two screens that went, and nothing else referenced them.
- `WeightTrend` gains a `seriesDays` window, because the `WEIGHT` tab draws a
  quarter where the old `STATS` panel drew a month. The three deltas are still
  fixed at a week, the week before and a month, and a test pins that they do not
  follow the chart.
- `CONTEXT.md` loses **Plan Targets**, **Check-in** and **Pose**. The glossary
  is the app's vocabulary, and those three words no longer name anything in it.
- The four-tab app is on `archive/full-scope-v1`, which is where to read the
  check-in editor, Compare, or the Plan screen if any of them is wanted back.
