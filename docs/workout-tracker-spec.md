# The TRAIN tab — workout tracker spec

Build-ready, 2026-10-02. Map: [#1](https://github.com/MiroBeh/kaizen-app/issues/1).
Assembled by [#11](https://github.com/MiroBeh/kaizen-app/issues/11).

> **Built, and read as a record from here on.** This spec was delivered; the
> `TRAIN` tab in `Kaizen/Features/Train/` is what it produced. It is kept
> because its *reasoning* is still the reasoning the code runs on, and it is not
> being rewritten to match later changes — where it and the code disagree about
> the app around the tab, the code is right.
>
> Three things have moved under it since, from
> [ADR 0001](adr/0001-the-mvp-is-body-weight-and-the-lifts.md):
>
> - **There are two tabs, not four.** §6.1 argues `TRAIN` into a
>   `STATS · PLAN · PROGRESS · TRAIN` bar on gutter and muscle-memory grounds.
>   `PLAN` and `PROGRESS` are gone; the bar is `WEIGHT · TRAIN` and `TRAIN` is
>   still last, which is the half of that argument that survived.
> - **`PlanTargets`, `CheckIn` and `ProgressPhoto` are no longer stored**, and
>   neither is a weigh-in's Apple Health identifier. §2 and §3 describe the four
>   untouched V1 models the training schema was designed not to disturb — which
>   it did not, and that is why they could be dropped without touching a
>   training row. Read every mention of them here as "the models that were there
>   at the time". The `Pose` pattern §2.1 and §4.3 cite as precedent for
>   `muscleGroupRaw` and `CatalogSeedState.current(in:)` is still the pattern; it
>   just no longer has a live example to point at.
> - **The schema is one version with no stages.** §3 specifies
>   `KaizenSchemaV2` and a lightweight stage to reach it. That shipped, then
>   collapsed: the app has not been released, so there is no store in the world
>   an older version wrote. §3's *reasoning* about what makes a stage
>   lightweight is what will apply at the first release.

This is the destination of the workout-tracker map: the domain model,
`KaizenSchemaV2` and its migration stage, the screen flow for a fourth `TRAIN`
tab, the bundled seed catalog, and the history surfaces — settled to the point
where one implementation session can build it without further decisions.

**What it assembles.** Issues
[#2](https://github.com/MiroBeh/kaizen-app/issues/2) (logged-set shape),
[#3](https://github.com/MiroBeh/kaizen-app/issues/3) (seed catalog),
[#4](https://github.com/MiroBeh/kaizen-app/issues/4) (custom exercises),
[#5](https://github.com/MiroBeh/kaizen-app/issues/5) (four-tab bar),
[#6](https://github.com/MiroBeh/kaizen-app/issues/6) (what a Routine
prescribes), [#7](https://github.com/MiroBeh/kaizen-app/issues/7) (exercise
attributes and weight semantics),
[#8](https://github.com/MiroBeh/kaizen-app/issues/8) (Session lifecycle),
[#9](https://github.com/MiroBeh/kaizen-app/issues/9) (history surfaces),
[#10](https://github.com/MiroBeh/kaizen-app/issues/10) (schema),
[#12](https://github.com/MiroBeh/kaizen-app/issues/12) (input mechanics), and
[ADR 0002](adr/0002-logging-is-ticking-off-the-sets-you-planned.md) and
[ADR 0003](adr/0003-logged-history-is-never-reachable-by-a-delete.md).

**Amended by [ADR 0002](adr/0002-logging-is-ticking-off-the-sets-you-planned.md),
2026-10-05.** A Prescription is now a count of sets and nothing else: no
prescribed weight, no rep target, no Ghost, no `BW` control, and no
typed-or-not flags. That withdraws rulings 1, 3, 6, 7 and 8 of §10 and rewrites
the passages below that depended on them; the reasoning is in the ADR, not here.
Everything else in this document stands.

**How to read it.** Vocabulary is [`CONTEXT.md`](../CONTEXT.md) and is not
repeated here. Most of this document ratifies a decision taken elsewhere and
says where; the reasoning lives in the ticket or the ADR, not here, so that
there is exactly one copy of the *reasoning*. Rules are restated where the
build needs them; the argument for them is not. §10 is the index of the twelve
places this document decides something new, because those are the ones with no
ticket behind them. Where this document and a ticket disagree, this wins. Where
it and an ADR disagree, the ADR carries an amendment saying so — there is one,
in §7.3.

It lives here rather than as a new `README.md` section because the README is
already carrying both the MVP spec and the prototype's readme, and this is
longer than the two of them together; the README points at it.

---

## 1. Scope

Fixed at **"how much did I lift this time"**: building Routines, starting one,
logging sets, reps and weight, seeing history, and seeing what you lifted last
time on the same exercise.

**In.** Routines with a Prescription — a set count — per exercise. Ad-hoc
Sessions. Per-set logging. A bundled exercise catalog plus user-created exercises. A history
journal, a per-exercise history with a Personal Best and a sparkline, and Last
Time at the moment of entry.

**Out, and not graduating.** Volume, 1RM, progression, time under tension,
rest timers, Session duration, supersets, drop-set structure, folders or
programmes over Routines, plan-versus-actual against Plan Targets, `lb`, cloud
sync, and anything cardio- or time-shaped. Plan Targets stay targets-only.

**Standing constraints from the map.** kg only. The HUD design system in
`Kaizen/Design/` owns every colour and tracking value; no screen hard-codes
either. Schema changes are declared in `KaizenSchema.swift`, never discovered at
launch. Device-local: no backend, no iCloud, so the store on the phone holds
the only copy.

---

## 2. The domain model

Seven new models, plus one stored value type. Four existing models
(`PlanTargets`, `WeightEntry`, `CheckIn`, `ProgressPhoto`) are untouched — nothing here links a Session to a `CheckIn` or
a `WeightEntry`, which is what keeps the migration additive (§3.2).

### 2.1 Shapes

```swift
@Model final class Exercise {
    var name: String
    var muscleGroupRaw: String      // MuscleGroup, the ProgressPhoto.poseRaw pattern
    var catalogID: String?          // minted slug when seeded, nil when user-created
    var hiddenAt: Date?             // soft hide, with an unhide path
}

enum MuscleGroup: String, CaseIterable, Hashable, Identifiable {
    case chest, back, shoulders, arms, legs, core

    var id: String { rawValue }     // the Pose pattern
}

@Model final class Routine {
    var name: String
    var position: Int               // contiguous, manual order, set only by drag
    var deletedAt: Date?            // tombstone: invisible, permanent, no unhide
    @Relationship(deleteRule: .cascade, inverse: \RoutineExercise.routine)
    var exercises: [RoutineExercise]
}

@Model final class RoutineExercise {
    var position: Int
    @Relationship(deleteRule: .nullify) var exercise: Exercise?
    var routine: Routine?
    var prescribedSets: Int?            // the whole plan; nil only on a half-built Routine
}

@Model final class Session {
    var date: Date                  // full Date; normalized at read
    var isFinished: Bool
    @Relationship(deleteRule: .nullify) var routine: Routine?    // nil = ad-hoc
    @Relationship(deleteRule: .cascade, inverse: \SessionExercise.session)
    var exercises: [SessionExercise]
}

@Model final class SessionExercise {
    var position: Int
    @Relationship(deleteRule: .nullify) var exercise: Exercise?
    var session: Session?
    // The set count as it stood when this exercise came up; nil = none asked.
    var prescribedSets: Int?
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.sessionExercise)
    var sets: [SetEntry]
}

@Model final class SetEntry {
    var position: Int
    var reps: Int                   // non-optional: a Set Entry cannot exist unfilled
    var weightKilograms: Double?    // nil = no external load, never 0
    var sessionExercise: SessionExercise?
}

@Model final class CatalogSeedState {
    var seededCatalogVersion: Int
}
```

Suggested files, following the repo's habit of one file per cluster
(`CheckIn.swift` already holds `CheckIn`, `Pose` and `ProgressPhoto`):
`Kaizen/Models/Exercise.swift` (with `MuscleGroup`),
`Kaizen/Models/Routine.swift` (with `RoutineExercise`),
`Kaizen/Models/Session.swift` (with `SessionExercise` and `SetEntry`),
`Kaizen/Models/CatalogSeedState.swift`.

### 2.2 Why each field is what it is

Ratified, not re-decided. The reasoning is in the ticket named.

- **`position: Int`, contiguous, renumbered on delete**, at all four levels
  (Routine, Routine Exercise, Session Exercise, Set Entry) — #2, and #6's third
  use of the same pattern. The only way a `Routine.position` or a
  `RoutineExercise.position` is ever set is drag-to-reorder.
- **`reps` non-optional, `weightKilograms: Double?`** where nil means no
  external load and never a stored `0` — #2 and #7. Nothing validates the
  weight, because **the app takes no position on what it means**: bar included
  or not, per-hand or pair, is the user's own consistent convention.
- **No exercise kind** on `Exercise`, which is why the weight is optional on
  every exercise — #7. `equipment` was dropped: its only defensible job was
  deriving a weight convention, and there is no convention to derive.
- **Six muscle groups, calves folded into legs** — #7, against #3's seven. It
  exists solely to give the picker its sections; nothing else reads it.
- **`catalogID: String?` with no `@Attribute(.unique)`** — #4. Many nulls
  collide, so the seeder enforces uniqueness instead (§4.3).
- **Custom-ness is derived, never stored** — #4. `catalogID == nil`.
- **`hiddenAt` and `deletedAt` are not the same mechanism**, despite the
  identical shape — #6, #10. `Exercise.hiddenAt` is user-visible state with an
  unhide path; `Routine.deletedAt` is invisible and permanent and exists only so
  old Sessions still resolve a name.
- **`isFinished: Bool`, not a `finishedAt`** — #8. The brief rules out
  timestamps beyond the Session's date, and a Bool is what stops a tempting
  half-duration from existing to be reached for.
- **`Session.routine` optional** — #6. An ad-hoc Session is a real entry point,
  and forcing a Routine would breed a junk "Misc" one.
- **`prescribedSets: Int?` on `RoutineExercise`** — ADR 0002 reversing #6, as
  narrowed by ADR 0002. A count of sets, and nothing else: a prescribed weight
  and a rep target are wrong by the second row of any exercise, because both are
  decided set by set. What survives is the margin the reversal was bought for —
  a set count is the only thing that can plan an exercise never performed
  before. A plain `Int?` rather than a value type, because one number needs no
  wrapper to make absence a plain `nil` (§7.1).
- **No cached counts, no cached `lastPerformed`, no `createdAt`** — #10. One
  traversal away, and a cached copy drifts.
- **`note: String?` on `SessionExercise`** — #57, reversing #10's "no note on
  anything". A set says what was lifted and nothing about the conditions it was
  lifted under, and "seat height 4" is gone by the next time the exercise comes
  up. One trimmed line of at most 140 characters, `nil` rather than empty, read
  back through Last Time. It is words: never parsed, never a target, nothing
  derived from it. Still nothing on `Session`, `Exercise` or `SetEntry`. The
  first change to meet a store a shipped build wrote (0.3.0), so it is
  `KaizenSchemaV2`, carried by SwiftData's inferred lightweight migration and
  proven against a store file the 0.3.0 code wrote.

### 2.3 The reference fields are optional, and a nil is the safety net firing

`exercise` on both `RoutineExercise` and `SessionExercise`, and
`Session.routine`, are declared optional — the shape SwiftData wants on the
non-inverse side of a reference, and the shape `ProgressPhoto.checkIn` already
uses. Nothing in the app ever hard-deletes an `Exercise` or a `Routine`
(ADR 0003), so in a store the app wrote they are never nil.

They are optional anyway because `.nullify` (§2.4) needs somewhere to put the
nil. If an `Exercise` ever *is* deleted — a bug, or a future reset path that
gets its ordering wrong — the Set Entries against it survive with a nil
reference, which is the whole point: the set is the thing that cannot be
reconstructed, and the exercise's name is not.

So a nil is a data error, not a state, and the screens render it as a
placeholder name rather than dropping the row — a bug stays visible instead of
silently hiding a logged set, the same instinct as `ModelStore`'s quarantine
banner.

### 2.4 Delete rules

These are invariants, not preferences. ADR 0003 is the record.

| From | To | Rule |
|---|---|---|
| `Routine` | `RoutineExercise` | `.cascade` — holds no history |
| `Session` | `SessionExercise` | `.cascade` |
| `SessionExercise` | `SetEntry` | `.cascade` |
| `RoutineExercise` | `Exercise` | `.nullify` — **never a cascade**, in any form |
| `SessionExercise` | `Exercise` | `.nullify` — **never a cascade**, in any form |
| `Session` | `Routine` | `.nullify` — **never a cascade** |

`Routine` has **no `sessions` array**, and that absence is itself the guarantee:
there is no relationship for SwiftData to infer a cascade on.

**Write every rule out, including the three that match the default.** What the
tickets settled was that no delete may ever reach logged history; `.nullify` is
the rule that honours it, because it costs a *name* and never a *set*. It is
also what SwiftData infers when nothing is declared — so declaring it makes the
invariant readable in the model instead of resting on a default, and §2.3's
placeholder behaviour is exactly what it produces. `.noAction` would leave a
dangling reference instead of a nil, trading a visible placeholder for a fault;
see ADR 0003 for why neither it nor `.deny` won.

Deleting a Session destroys its Session Exercises and its Set Entries and must
not touch the `Exercise` rows they point at — a deleted Session may not take an
Exercise out of the catalog with it.

---

## 3. `KaizenSchemaV2`

### 3.1 The declaration

```swift
enum KaizenSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [
            PlanTargets.self, WeightEntry.self, CheckIn.self, ProgressPhoto.self,
            Exercise.self, Routine.self, RoutineExercise.self,
            Session.self, SessionExercise.self, SetEntry.self,
            CatalogSeedState.self,
        ]
    }
}

typealias CurrentSchema = KaizenSchemaV2

enum KaizenMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [KaizenSchemaV1.self, KaizenSchemaV2.self]
    }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: KaizenSchemaV1.self, toVersion: KaizenSchemaV2.self)]
    }
}
```

`KaizenSchemaV1` stays exactly as it is, listing its four models at 1.0.0.

### 3.2 The stage is `.lightweight`, and that is confirmed rather than assumed

Per the rules in `KaizenSchema.swift` and `docs/WORKFLOW.md`: adding a model is
additive, and additive is `.lightweight`. Every model in §2 is new and **not one
of the four existing models changes** — no property added, renamed or retyped,
and no new relationship into them. The thing that would have broken this is a
link from a Session to a `CheckIn` or a `WeightEntry`, and nothing in #9 or #12
asked for one.

`catalogID` and `hiddenAt` are in V2 **from the start**, on a model that is new
in V2. Adding them to an already-shipped model later would not be additive in
the same cheap way, which is why #3 put them here rather than deferring them.

### 3.3 Seeding is not migration

Two separate things happen on the launch after an update, in this order:

1. **The migration.** SwiftData applies the lightweight stage. The store now has
   empty tables for seven models.
2. **The catalog seed** (§4.3), which is launch-time work keyed on
   `CatalogSeedState`, not a migration stage. It runs on a first install and on
   an update alike, and it is idempotent, so a relaunch cannot double-seed.

Putting the seed in a migration stage would mean the catalog could only ever
arrive once, which is exactly what §4.3's version bump exists to avoid.

The catalog is **the app's own content, not demo content**: it seeds on a real
device too. That is the opposite of `SampleData`, which is a simulator
convenience and stays off on the phone (§8).

### 3.4 Test cover

`KaizenTests` uses Swift Testing with `makeInMemoryContext()` and `Fixture` from
`TestSupport.swift`; new suites follow that. What must be asserted:

**Extend `StoreTests`** — it holds `dataSurvivesReopening`, which
`docs/WORKFLOW.md` names as *the* test that fails when a change would have cost
you your history.

- The V2 schema loads and every one of the eleven models can be stored
  (extends `schemaLoads`).
- `KaizenMigrationPlan.stages.count == 1` and
  `CurrentSchema.versionIdentifier == Schema.Version(2, 0, 0)`, so a second
  change cannot quietly ship without a stage.
- A store holding **only** the four V1 models opens under V2 and still reads
  them back.
- Deleting a Session leaves its `Exercise` rows and its `Routine` standing, and
  takes its Session Exercises and Set Entries with it.
- Hiding an `Exercise` changes no Routine and no Session: the row count in both
  is unmoved.

The one assertion none of these makes is that a store written by the *shipped
V1 build* opens under V2, because the V1 shape is no longer in the source to
write with. The only way to prove that is a V1 store checked in as a fixture
(`KaizenTests/Fixtures/v1.store` plus its `-wal`), opened under the current
schema and read back. It is worth the binary: this is the migration that meets
real data on a phone, and every later version gets the same guard for free.

**New `TrainingModelTests`** — the cascades and renumbering of §2.4 and §6.4,
and that `SetEntry.weightKilograms` is nil rather than `0` for a bodyweight set.

**New `CatalogTests`** — §4.4.

**New `TrainingHistoryTests`** — §5.2.

**New `SessionLifecycleTests`** — §6.6, and the typed-flag rule of §7.2.

---

## 4. The seed catalog

Source, licence and coverage are #3; the findings are
`docs/research/exercise-catalog.md` on branch `research/exercise-catalog`.

**Free Exercise DB, metadata only, hand-curated.** Take `name` and
`primaryMuscles` as raw material; take **no** `instructions` and **no**
`images`, whose provenance is third-party and traced to an upstream repo whose
own maintainer disclaims the image copyright. The Unlicense imposes **no
obligations at all** — no attribution, no notice, no ShareAlike — which is the
whole reason it was chosen over better-named alternatives.

Record the provenance beside the seed file anyway, as hygiene: source repo,
commit SHA, date, licence, and the explicit statement that instructions and
images were excluded deliberately. That note is what makes the decision
auditable later. Ship nothing from `exercises/*/[01].jpg`, and copy no
`instructions` string into the app, a comment, a test fixture or `SampleData`.

RepDB is the runner-up with exactly one switch trigger: wanting a thumbnail per
exercise in the picker, since only RepDB's images are licensed for in-app use.
That would also pull an attribution surface into scope, and it would replace only
the curation input.

### 4.1 Format

`Kaizen/Resources/exercise-catalog.json`, bundled.

```json
{
  "catalogVersion": 1,
  "exercises": [
    { "id": "barbell-bench-press", "name": "Barbell Bench Press", "muscleGroup": "chest" },
    { "id": "seated-cable-row",     "name": "Seated Cable Row",     "muscleGroup": "back"  }
  ]
}
```

- **`id`** — a Kaizen-minted slug, stable forever, the join key for re-seeding.
  Never reused, never renamed; correcting a name leaves the id alone. Minting
  our own decouples the app from upstream renames and survives a change of
  source dataset.
- **`name`** — house convention `[Modifier] [Equipment] Movement`, singular,
  Title Case, no grip suffixes unless the variant is genuinely separate in the
  user's training. `Barbell Bench Press`, not
  `Barbell Bench Press - Medium Grip`; `Pec Deck`, not `Butterfly`.
- **`muscleGroup`** — one of the **six** values of `MuscleGroup`.

The file carries nothing else. Every key in it is read by the seeder, so there
is no field to keep in step with a meaning nothing enforces.

**Three corrections to the shape #3 proposed.** Two are forced by #7, which
closed after it: there is **no `equipment` field** (dropped outright), and there
are **six muscle groups, not seven** — calves fold into legs. A seed file
carrying `equipment` or `"muscleGroup": "calves"` is wrong. The third is this
spec's: #3's **`introducedIn`** is dropped, because it described itself as
"diagnostic rather than functional" and nothing reads it — the id check in §4.3
does the real work, and "what did v2 add?" is a `git diff` of the seed file.

### 4.2 Curation

**~70 entries, bounded 60–85.** The ceiling is a UI fact: the picker's only
structure is muscle-group sections, so ~70 over six groups is roughly a
scroll-free screen per section, and search stays an accelerator rather than a
requirement. The floor is the movement patterns — below ~60 something normal
goes missing and the catalog reads as unfinished.

The costs are asymmetric, which is why the small end is the safe end:
under-covering costs one add-custom tap, once; over-covering taxes every picker
interaction forever and makes every entry a dedup hazard against the custom
exercise the user creates because they could not find ours. The version bump in
§4.3 exists so a later release can ship a longer list, so starting lean is
reversible and starting bloated is not.

A reasonable shape, collapsing #3's calves into legs: Chest 9, Back 12,
Shoulders 10, Arms 12, Legs 19, Core 8. Each group covers the barbell, dumbbell,
machine and cable route into its main patterns, and nothing whose name a user
would not recognise on the gym floor.

### 4.3 The seeder

`Kaizen/Support/ExerciseCatalog.swift`, following `SampleData`'s shape, called
from `RootView.bootstrap()`.

On every launch:

1. Decode the bundled file. Read `CatalogSeedState.current(in:)`, creating it
   at version `0` on first access — the `PlanTargets.current(in:)` pattern.
2. If `bundle.catalogVersion <= state.seededCatalogVersion`, stop.
3. Fetch every existing `Exercise` with a non-nil `catalogID`, **including
   hidden rows**. This is the step that makes a hidden row block its own
   reinsertion.
4. Insert only the entries whose `id` is absent from that set.
5. Write `state.seededCatalogVersion = bundle.catalogVersion` and save.

**Never rewrite an already-seeded row's `name` or `muscleGroup`.** The user may
have renamed it (#4 allows renaming any exercise), and a catalog bump adds — it
does not reconcile. If a later version must correct a shipped entry, that is an
explicit migration, not the seeder.

The seeder is also where `catalogID` uniqueness is enforced, since #4 dropped
`@Attribute(.unique)` as unworkable against a column full of nulls. A duplicate
id in the bundled file is a build-time mistake, so a test catches it (§4.4)
rather than the seeder silently picking one.

### 4.4 `CatalogTests`

- Seeding an empty store inserts every entry in the bundled file.
- Seeding twice inserts nothing the second time.
- A bump from 1 to 2 inserts only the entries whose id is absent.
- A hidden row is **not** reinserted by a bump.
- A renamed row keeps the user's name across a bump.
- Every `id` in the bundled file is unique, every `muscleGroup` parses to a
  `MuscleGroup` case, and no entry carries a key the seeder does not read —
  which catches `equipment` and `introducedIn` coming back in from #3's draft.
- The entry count is within 60–85, so curation cannot drift past the bound the
  picker was sized for.

---

## 5. Reading history

### 5.1 Query shape

`Kaizen/Services/TrainingHistory.swift`.

`WeightTrend` is the nearest neighbour but **not** the shape to copy: it is a
`Sendable` struct handed a pre-fetched `[WeightEntry]`, and it never touches a
`ModelContext`. These queries have to fetch — see the traversal note below — so
this is a context-taking service with `WeightTrend`'s *discipline* (no view
state, no caching, every figure derived on demand) rather than its signature.

Four read patterns, all of them **per-`Exercise`**, all of them obliged to
tolerate the same exercise appearing **twice in one Session** — a Routine may
list bench at the start and a back-off set at the end, so no query may assume
one node per exercise per Session or treat the first hit as the whole story.

1. **Last Time** — the most recent finished Session containing the Exercise, and
   every Set Entry against it there, including both nodes if there were two.
   Read across Routines: the last time you benched is the last time you benched,
   whatever Routine that Session came from, which is also the only reading that
   still answers inside an ad-hoc Session. No Routine join.
2. **Personal Best** — the heaviest Set Entry ever against the Exercise, ties
   broken by reps. One row out.
3. **Top set per Session, oldest first** — the sparkline series.
4. **Every finished Session containing the Exercise**, newest first, with its
   sets — the per-exercise history list.

All four read **finished Sessions only** (§10, ruling 6).

#10 flagged the cost: if a Set Entry's Exercise is only reachable by walking
every Session, these get expensive as history grows. With the shape in §2.1 it
is not — **fetch `SessionExercise` filtered by `exercise`, never `Session`**,
then read its `sets` and its `session.date`. One predicated fetch, not a walk.

### 5.2 `TrainingHistoryTests`

- Last Time excludes the Session in progress, and is the one before it.
- Last Time returns **both** nodes when the exercise appeared twice, in order.
- Last Time inside an ad-hoc Session still answers.
- Personal Best breaks a tie on reps.
- The sparkline series is one point per Session, oldest first.
- An exercise with no history reports nothing rather than zero — the
  `WeightTrendTests.emptyHistory` instinct.

---

## 6. Screen flow

### 6.1 The tab bar

`AppTab` gains `case train`, **appended last**: `STATS · PLAN · PROGRESS ·
TRAIN`. Glyph plus full label, unchanged at `Font.hudLabel(10)` with
`.tracking(1.6)`. **Nothing abbreviates** — `PROGRESS` measures 62.3pt against a
93.8pt column at 375pt, the narrowest width iOS 18 supports, and the tap target
is 94×72 against a floor of 44.

`TRAIN` goes last for muscle memory *and* because putting `PROGRESS` last would
leave it 15.7pt from the screen edge, inside the app's own 20pt gutter. Five
tabs is where the type would give.

`TRAIN` gets a barbell glyph — bar, two collars, two plates — in the same
24-unit `Canvas` idiom as the other three, reading at 22pt. Labels-only,
abbreviating and icon-first were all built and rejected; the bar already has
glyphs, so the real question was whether to remove them.

`LaunchOptions.startTab` picks it up for free: `-startTab train`.

### 6.2 `TRAIN` root

Top to bottom:

- **A pinned resume card**, when a Session is in progress: the **Routine's name
  always**, the **date whenever it is not today**, a **`RESUME`** action, and
  `DISCARD` behind the context menu. Not a takeover and not auto-navigation —
  with no expiry, a three-week-old forgotten Session would otherwise capture
  every launch forever, and a takeover would hide history and the Routines
  exactly when you may want them mid-Session.
- **The Routine list**, in `position` order. Tapping a row **starts a Session
  from that Routine**. Flat — no folders, no programmes, no "duplicate
  Routine". Manual order, not recency: recency-ordering is actively wrong on a
  push/pull/legs split. Drag to reorder.
- `+ NEW ROUTINE` → a chooser: **Build one** opens the Routine editor; below it,
  the Ready-made Routines, each group previewed read-only before `ADD N ROUTINES`
  copies it to the end of the list.
- `START AD-HOC SESSION`.
- `HISTORY ›` → the history list (§6.5).

**While a Session is in progress, both start affordances are replaced by
resume.** The illegal action is never presented, because a prompt would have the
app finish a Session the user cannot see. At most one Session is in progress,
enforced as a precondition on start.

A `⋯` on a Routine row offers `EDIT` and `DELETE`. Deleting writes
`deletedAt` — invisible, permanent, no unhide and no `SHOW HIDDEN` — and the
confirmation says that past Sessions keep its name.

### 6.3 The Routine editor

- The Routine's name.
- Its Routine Exercises in `position` order, drag to reorder. Each row shows the
  exercise name and its Prescription (`3 SETS`, or `NO SETS` on a half-built
  row), and taps through to the set-count editor.
- `+ ADD EXERCISE` → the picker (§6.7). The picker **never filters or greys out
  an exercise already in the Routine**, because the same exercise may
  legitimately appear twice and nothing warns.
- A **hidden** exercise stays in its Routine, dimmed, and still becomes a
  Session Exercise — a hide can never silently change what a Routine trains.
- Removing an exercise from the Routine deletes the `RoutineExercise` and
  renumbers. It touches no Session.

**The set-count editor** asks one question: `SETS`, an `Int`, required. There is
no weight field and no rep field — ADR 0002 — because neither is a thing a
Routine can say: `3 × 80 × 10` is a plan that is wrong by the second set, and
both numbers are typed on the logging screen while you train. Adding an exercise
opens this editor immediately, with the field **empty** — nothing is defaulted,
so the Routine never holds a number the user did not choose.

Editing a Routine **cannot touch past Sessions**, and cannot change a Session
already in progress either (§7.1).

### 6.4 The logging screen

`L · STAGE`, from ADR 0002. One screen, used both for an in-progress Session and
for editing a finished one (§6.5).

**Header.** The Routine's name, or `AD-HOC SESSION`. The date. `FINISH`
bracketed in it. A `⋯` carrying `DISCARD`.

**Body.** One scroll of every Session Exercise in `position` order. Each panel:

- The exercise name, a `n / m SETS` count **in one tone**, and a `⋯` offering
  `DELETE EXERCISE` and reorder.
- **The rows** — exactly as many sets as the Prescription asked for, with **no
  spare row waiting**, which is what makes "this exercise is done" readable at a
  glance. They hold no numbers until they are written.
- `+ SET n` at the end of the rows. A prescription is a plan, never a cap:
  a fourth set of three is ordinary and costs one tap.
- **The last-time block**: Last Time verbatim, read-only, every set, above the
  input. Variable height — five rows when the Routine listed that exercise
  twice, one row for a single set, nothing at all for an exercise never
  performed. It is the only reference block on the screen, and since ADR 0002
  the only place a number you lifted before appears at all: the Prescription is
  not summarised above it, because it is already the row count. ADR 0002 has the
  argument.

**A row.** Three states:

| State | Renders as |
|---|---|
| Draft (no Set Entry yet) | One line: the index and a dim `—`. A set you owe, holding no numbers |
| Open (the set you are doing) | Two large **empty** fields and a **full-width tick directly under them**. No `BW` control: nothing sits behind the weight field, so an empty one already says no external load |
| Written (holds a Set Entry) | One line: index, `reps × weight`, a `−`, and a filled tick |

A written row's `−` is **visible at all times, with no mode to enter**. Only a
written row carries one, because only a written row has a set to delete — a
draft row is discarded by not ticking it.

**The commit is the tick.** It writes the Set Entry with the two numbers in the
fields, both of them typed — reps gate the set, and an empty weight field is a
complete answer meaning no external load. There is no bar, no bottom sheet, nothing that opens,
and the screen never asks for a second confirmation of a set. The tick sits
under the fields rather than beside them so the commit is in the same block as
the input and **cannot end up behind the keyboard**.

**The cursor.** Exactly one row on the whole screen is open: **the first row the
Session still owes** — the earliest exercise with an unwritten row, and the
earliest such row in it. Ticking hands it to the next row, and on into the next
exercise when a plan is full. Tapping any row takes it there instead, including
backwards past unfinished exercises. A Session whose every planned row is
written has **no open row at all**, and then `+ SET n` or tapping a row is the
only way to input. The cursor is derived on every render and never stored
(§7.1).

**Un-ticking a written set deletes it**, renumbers the survivors contiguously,
and hands its numbers back to the open row, so a mis-tap costs a re-tick rather
than a retype. For a middle row those numbers travel to the bottom of the panel,
because renumbering shifts every later row up. That is correct, and it is
surprising the first time.

**Correcting a set** is tapping its values, which re-opens that row holding
them.

**`+ ADD EXERCISE`** at the foot of the scroll reaches the same picker, and is
the entry point for the whole of an ad-hoc Session. The Session Exercise it adds
has no Prescription.

**An exercise with no Prescription** (`prescribedSets == nil`) — ad-hoc, or added
mid-Session — has no plan. It falls back to one open row and grows by `+ SET`
from there, which is what every row does anyway now that nothing arrives in a
field. The panel says why it has no plan, rather than looking broken.

**Nothing on the screen says you fell short.** The `n / m SETS` count stays, in
one tone, whether you are ahead, level or behind — no deviation marker, no
arrow, no second colour, no "behind target" anywhere. ADR 0002 has the argument.

**The keyboard** is `decimalPad`, which has no return key, so committing cannot
be a keystroke — that is forced by iOS. See §7.4 for how it is dismissed.

### 6.5 History

**The list.** Reverse-chronological under **day headers**. A day header is never
a row identity: two Sessions on one day sit under one header and neither is
special, because two-a-day training is real and a one-per-day rule would be
enforced against a date the user can freely edit anyway. Every Session in the
list is finished — an in-progress one is the resume card's job, not history's.

**A row shows what you did, not how much**: the Routine's name, the time of day,
the exercises in the order performed, and the set count. A Session with no
Routine reads as an ad-hoc Session; one whose Routine was since deleted still
resolves the name from the tombstone and is marked as deleted. **There is no
volume figure, no total, and no duration on any history surface** — a journal
does not add things up, and a duration is unobtainable by design. ADR 0002 lists
a duration here and has been amended to strike it; see §7.3.

**Session detail.** Every Session Exercise with its Set Entries. It carries two
things:

- **`EDIT`**, which is a requirement rather than a convenience. A finished
  Session is editable forever, including adding an exercise you forgot, and this
  is the only screen that path can be reached from. Editing opens §6.4's screen
  with `FINISH` replaced by `DONE` and no `DISCARD`.
- **`DELETE SESSION`**, with a confirmation that states this is the only copy.
  Distinct in kind from #8's `DISCARD` of a Session in progress.

The editable date is unbounded. Resuming a Session never rewrites it.

Tapping an exercise inside a Session detail opens the per-exercise history.

**Per-exercise history.** Reachable from there and **nowhere else** — not the
catalog, not the picker. If you want to know about bench, you go and read your
bench days. It carries a sparkline of the top set per Session and the **Personal
Best**, and those two readouts live only here: never on the history list and
never on the logging screen, and neither suggests what to lift next. A Personal
Best is a readout of what happened; the moment it recommends, it has become the
progression this app does not do.

### 6.6 Session lifecycle

- **A Session is written on start.** It hits the store the moment it begins,
  paying the debt #2's nested model was chosen for, and so it survives a cold
  launch mid-Session and resumes exactly where it was.
- Starting from a Routine creates one `SessionExercise` per `RoutineExercise`,
  in the Routine's order, each carrying a **copy** of its Prescription (§7.1).
  Routine order seeds the Session's `position` values and is not a constraint
  thereafter. A hidden exercise still becomes a Session Exercise.
- **At most one Session in progress**, a precondition on start (§6.2).
- **No expiry, no timer, no automatic finishing, ever.** Auto-finishing would
  fire the pruning below behind the user's back, and with time tracking out of
  scope the only available signal is a day boundary, which is wrong on its face.
- **`FINISH`** prunes empty Session Exercises, renumbers the survivors, shows
  **no summary** — the numbers a summary would show are volume and duration,
  both out of scope — and **discards the Session outright if it holds zero Set
  Entries**, rather than writing a row that answers "what did I lift" with
  silence.
- **Pruning is an invariant over finished Sessions, not an action of the
  `FINISH` button.** A finished Session is editable forever, so you can add an
  exercise to one and leave it empty: **leaving the edit surface prunes and
  renumbers exactly as finishing does.**
- **`DISCARD`** is a hard delete cascading to Session Exercises and Set Entries,
  behind a confirmation.
- **No finished Session holds zero Set Entries**, which is the invariant behind
  the two rules above. It has **two** paths, not one, and both end the same way:
  **deleting a finished Session's last Set Entry removes the Session**, and so
  does **deleting its last remaining Session Exercise** via the panel's `⋯`.
  Either confirmation says so *before* it happens — the user tapped "delete this
  set" or "delete this exercise", not "delete this session".
- A Session carries nothing else. No note, no `createdAt`, no cached counts. A
  Session *Exercise* may carry a note (§2.2, #57), added from the panel's `⋯`
  and shown under the exercise's name; one holding a note but no sets is pruned
  like any other, and the note goes with it.

### 6.7 The exercise picker and the exercise edit sheet

**The picker**, reached from the Routine editor and from the logging screen —
the same one in both places.

- **Sections by Muscle Group**, six, in `MuscleGroup.allCases` order. That is
  its only structure: `equipment` is gone, so a later "dumbbell only" filter
  would cost a new field and a re-curation pass.
- It **never filters out or greys out** an exercise already added.
- Hidden exercises are absent, and a **`SHOW HIDDEN`** toggle is the only way
  back to one.
- `+ NEW EXERCISE`: a name and a muscle group, and that is all. **Name
  collisions are not the app's business** — nothing is detected and nothing is
  warned at create time, there is no uniqueness on `name`, and a later catalog
  bump lets rows coexist without reconciling names or attributes.
- **Search is optional at this size, and not required for the picker to work.**
  60–85 entries over six sections is about a screen per section, which is what
  #3 meant by "search becomes an accelerator rather than a requirement" — the
  sections, not a search field, are what make a movement findable. Ship without
  it if the sections read well on device; it is the first thing to add if the
  catalog ever grows past the §4.2 bound. Nothing else depends on which way this
  goes, which is why it is the one picker question left open here.

**The exercise edit sheet**, off a long press on a picker row: `name`,
`muscleGroup`, and `HIDE` / `UNHIDE`.

- **Rename is allowed on any exercise**, catalog or custom, and **history shows
  the new name** — the name is read live, nothing is snapshotted. The muscle
  group is equally editable.
- **Removal is always a soft hide**, one path for catalog and custom alike. It
  is a pure flag flip: it never edits a Routine or a Session, and the surviving
  row is its own tombstone, so a catalog bump cannot resurrect it.
- A custom exercise is **first-class and unmarked** in the model. Whether the
  picker should distinguish the two is deliberately unsettled (§11).

---

## 7. What this spec settles that nothing else did

Four things were handed on to #10 or to "the build" and never recorded, and one
is a contradiction between two records. They are settled here because an
implementation session cannot proceed without them.

### 7.1 The plan survives a cold launch, by being copied onto the Session Exercise

A `SessionExercise` carries a `prescribedSets: Int?`, **copied from its
`RoutineExercise` at the moment the Session starts**, not read live.

ADR 0002 left this open and said which way to lean: *"If the rows are still laid
out after a relaunch, the plan is stored rather than computed, and #10 has to
carry it. The prototype's `RESUMED` state assumes it is — that is the assumption
to confirm, because the alternative is asking for the plan again mid-workout,
which is worse."* So it is stored. The question this answers is **how**, and the
copy wins over two alternatives:

- **A stored draft row per planned set** would put an unfilled thing in the
  store, which is the exact shape #2 refused and ADR 0002 preserved ("a row that
  holds no Set Entry is a draft: it has no position, it is not in the set list,
  it never reaches history"). The copy keeps the store free of unfilled rows:
  three numbers, not three rows.
- **A live read of `RoutineExercise`** would let editing a Routine change the
  rows under a Session in progress. #6 settled that editing a Routine cannot
  touch past Sessions; a running Session deserves the same protection, and a
  live read is how it would lose it.

The copy is also the pattern the codebase already uses for exactly this reason —
`CheckIn.weightKilograms` is *"copied from the nearest weight entry when the
check-in is created, so the number shown next to a photo never shifts
afterwards"*.

**On storing one number.** ADR 0002 collapsed the `Prescription` value type into
a plain `Int?`: one number needs no wrapper to express absence as a nil, and it
sheds the composite-attribute caveat the value type carried — a `Codable` struct
must never be reached into from a `#Predicate`, where an `Int?` can be. Every
fetch in §5.1 filters on `exercise` regardless.

Consequences, all of them intended:

- `prescribedSets == nil` is the single marker for "no plan": an ad-hoc Session,
  or an exercise added mid-Session. It is what §6.4's fall-back tests. A nil
  rather than a zero, because a plan of no sets is not a thing anyone writes
  down, and the one thing worse than a magic number is a magic number next to a
  `Double?` that already uses nil honestly.
- The rows a panel renders are `max(prescribedSets ?? 0, sets.count)` — so a
  plan that has been exceeded still shows every set written against it.
- **A `+ SET n` row that was never ticked does not survive a relaunch.** It
  carries nothing — the fields are empty and nothing was ever put in them — so
  losing it costs one tap, and that is cheaper than storing an unfilled row.
- **The cursor is derived, never stored.** It is the first row the Session still
  owes, which is a function of what is written — so a cold launch recomputes it
  and lands on the right row without a field to go stale. A finished plan
  derives *no* open row, which is the state ADR 0002 wants.

### 7.2 A Set Entry records nothing about where its numbers came from

**Withdrawn by [ADR 0002](adr/0002-logging-is-ticking-off-the-sets-you-planned.md).**
This section specified `repsFromPrescription: Bool` and
`weightFromPrescription: Bool` — ADR 0002's "two booleans" — defined as `true`
only when the number came from the Ghost, so that the question *"how many of
these numbers did nobody choose"* could be answered off a backup months later.

Both are deleted, with the Ghost that gave them something to record. Nothing can
write a set but typing into the two fields, so the flags could only ever be
`false`, and a stored boolean that cannot vary is worse than no record at all.
The audit question is answered by the design: **none of them, ever.**

ADR 0002's amendment said to go looking after a few months of real Sessions if
nearly every logged number turned out to be one nobody typed. The instrument is
gone because the thing it was watching is.

### 7.3 There is no duration, anywhere — and ADR 0002 is amended to say so

ADR 0002 says a history row shows *"the Routine's name, the time of day, the
exercises in the order performed, the duration and the set count."* **The
duration cannot exist.** #8 refused a `finishedAt` explicitly, because *"the
brief rules out timestamps beyond the Session's date and a `finishedAt` is a
tempting half-duration"*, and #10 restated it as *"no `finishedAt`, no
`createdAt`, no duration on `Session`"*. A Session has one timestamp. There is
nothing to subtract.

The line came from the #9 prototype's fixture, which carried a `duration: Int`
on its sample Sessions as scenery. No ticket argued for it and #8 had already
ruled it out by the time #9's verdict was written.

So: **no duration on any history surface**, and ADR 0002 carries an amendment
saying the word should not have been there. The **time of day stays** — it is
`Session.date`, which is stored as a full `Date`, so it costs nothing and
answers "was that the morning one".

### 7.4 The keyboard is dismissed by the scroll and by a tap, and no toolbar comes back

ADR 0002 deleted the keyboard accessory bar and handed its one unsolved
consequence to the build: `decimalPad` has no return key, and a half-typed row
you decide *not* to log leaves the keyboard up.

Ship with `.scrollDismissesKeyboard(.interactively)` plus a tap-outside-to-
dismiss background, and **no toolbar**. Ticking already clears focus, so the
common path never needs either. A toolbar would re-create the control ADR 0002
deleted, and finding 30 is the reason not to: the bar's problem was that it
accumulated passengers — the commit, `DELETE` and `BW` — and solved the
keyboard-overlap problem by putting the commit somewhere the layout could not
reach.

If this proves insufficient in use, the escalation is a keyboard toolbar
carrying **nothing but a dismiss**, and ADR 0002's "Dismissing the keyboard"
consequence is where that was predicted.

### 7.5 `seededCatalogVersion` lives in the store, not in `UserDefaults`

As a `CatalogSeedState` model listed in `KaizenSchemaV2`. #3 left it open
between "the settings store, or a small `SeedState` model"; it has to be the
model, and `ModelStore` is why.

When the store cannot be read, `ModelStore` moves it aside into `Quarantine/`
and **opens a fresh, empty one** — moving only the store file and its `-wal`
and `-shm` sidecars, never `Library/Preferences`. With the version in
`UserDefaults`, that fresh store would hold zero Exercises while
`UserDefaults` still claimed the catalog was seeded, so the seeder would never
run: the app would come up with an empty exercise picker and no way to fix it
short of deleting the app, which is the one action that loses everything. The
state has to travel with the store it describes.

It also keeps the schema honest in the way `KaizenSchema.swift` asks for —
*"every model the app stores is listed here exactly once, so the container, the
migration plan and the tests cannot drift apart"* — and it makes §4.4's tests
possible against an in-memory context, with no global state to reset between
them.

---

## 8. Sample data and empty states

**The catalog is not sample data** (§3.3). It seeds everywhere, including on the
phone.

**Whether `SampleData` gains Routines and finished Sessions is still map fog**,
and this spec does not close it: #8 ruled only on the part it could, and nothing
about building the screens above depends on the answer. What follows is
therefore a recommendation for whoever does seed them, not a decision — it keeps
the discipline the #9 fixture had, so that a surface which cannot render a case
the closed tickets pinned down fails visibly:

- Two Routines, `PUSH DAY` and `PULL DAY`, with a set count per exercise.
- Roughly eight finished Sessions across the seeded 120 days, including: **two
  on one day**; one **ad-hoc** Session with no Routine; one from a **deleted
  Routine**, whose name still resolves from the tombstone; one listing an
  exercise **twice**; and one holding only **bodyweight** sets, with no weight
  at all.
**One part of it *is* decided, by #8: `SampleData` seeds no Session in
progress.** That would put every simulator launch into the resume state and hide
the three paths most in need of looking at — the empty tab, the start flow, and
§6.2's replaced start affordance.

`SampleData.reset` must delete the new models **child-to-parent** — Set Entry,
Session Exercise, Session, Routine Exercise, Routine, then Exercise and
`CatalogSeedState`. With `.nullify` (§2.4) the wrong order is not fatal, but it
is silently wasteful: deleting the Exercises first makes SwiftData nil out every
reference on rows that are about to be deleted anyway. Deleting
`CatalogSeedState` last is the part that matters, because it is what makes the
catalog re-seed afterwards.

**The `TRAIN` empty state**, which is what a real device shows on first launch:
no Routines, no history. The Routine list is replaced by a line saying what a
Routine is — a list of exercises you build once and train from repeatedly — with
`+ NEW ROUTINE` under it. **`START AD-HOC SESSION` stays live**, because #6
removed the functional dependency: a Session needs no Routine, so the tab's
primary action works at zero Routines.

---

## 9. What the design system grows

`Kaizen/Design/` is a display system. Exactly one component takes a number *in*
today — `HUDStepperRow`, which is `Int`-only with a fixed 84pt field — so this
screen needs two new things and no more:

1. **A plain monospaced numeric field**, carrying `SetWeightInput`'s typing rule
   for the weight and an `Int` rule for the reps. Plain fields were by far the
   cheapest answer the prototype found: one small component, against a
   hand-rolled keypad, a `Double` stepper or a hand-rolled wheel.
2. **A row that commits**, which is a different component from a row that
   displays. `HUDStepperRow` is the only row the design system has, and it is a
   labelled `Int` stepper for the Plan screen — a row whose tick *writes a
   record* has no precedent here.

Plus the barbell glyph for the tab bar (§6.1). **Not** a keyboard accessory bar
(§7.4).

One colour acquires meaning a display-only system has never asked of it, and it
deserves a note in `HUDTheme.swift` where the token is declared: a filled tick
means "written". `HUD.dim` keeps its single reading — "not yours yet", an empty
field's `—` and a row with no set in it — because after ADR 0002 there is no
such thing as a number nobody typed.

---

## 10. The twelve rulings this document makes

Everything else here is assembled. These are not, and this is the list to argue
with:

1. ~~**The Prescription is its own value type**~~ — **withdrawn by ADR 0002.**
   A Prescription is a count of sets, held as `prescribedSets: Int?` on both
   `RoutineExercise` and `SessionExercise`. There is no prescribed weight and no
   rep target to wrap (§2.1, §7.1).
2. **The plan survives a cold launch as a copy on the Session Exercise**, not as
   stored draft rows and not as a live read of the Routine (§7.1).
3. **`prescribedSets == nil` is the marker for "no plan"** — no sentinel set
   count. ADR 0002 dropped "no ghost" from the wording, there being no ghost
   (§7.1).
4. **The cursor is derived, never stored**, and a `+ SET` row that was never
   ticked does not survive a relaunch (§7.1).
5. **Last Time, Personal Best and both history series read finished Sessions
   only**, excluding the Session in progress — otherwise mid-Session "last time"
   would be the set you just did, and a Personal Best could appear and then
   vanish when a Session is discarded (§5.1).
6. ~~**The typed-or-not flags are named for the Prescription**~~ — **withdrawn
   by ADR 0002.** There are no flags: nothing but typing can write a set (§7.2).
7. ~~**Nothing on screen reads those flags.**~~ — **withdrawn by ADR 0002**,
   with the flags themselves (§7.2).
8. **Adding an exercise to a Routine opens its set-count editor immediately,
   with the field empty.** Nothing is defaulted, so a Routine never holds a
   number the user did not choose — narrowed by ADR 0002 to the one field that
   is left (§6.3).
9. **Every delete rule is written out as `.nullify`**, including the three that
   match SwiftData's default — and `.nullify` rather than `.noAction`, because a
   stray delete should cost a name and never a set (§2.3, §2.4, ADR 0003).
10. **No duration on any history surface**, with ADR 0002 amended (§7.3).
11. **The keyboard is dismissed by scroll and tap, with no toolbar**, and the
    escalation is a dismiss-only toolbar (§7.4).
12. **`seededCatalogVersion` is a model in the store, not `UserDefaults`**
    (§7.5).

Three smaller calls, each with a cost worth seeing: **`introducedIn` is dropped
from #3's seed format** (§4.1), so the bundled file carries only what the seeder
reads; **deleting a finished Session's last Session Exercise deletes the
Session**, which is #8's zero-set invariant applied to a path #8 did not name
(§6.6); and **a V1 store is checked in as a test fixture** (§3.4) — a binary in
the repo, which is a real cost and the only way to prove the migration that
meets real data.

One question is deliberately left open rather than ruled: **whether the picker
ships with search** (§6.7). Nothing depends on it either way.

## 11. Deliberately not in this spec

None of these blocks building what is above. They are the map's remaining fog,
carried forward so it is not mistaken for an oversight.

- **Whether training surfaces on the `STATS` tab at all.** Stats is
  targets-only today and plan-versus-actual is out of scope, but "last session"
  or "sessions this week" as a pure readout is a different question. ADR 0002
  constrains history surfaces only and says nothing about `STATS`.
- **Dynamic Type in the HUD tab bar.** `Font.hudLabel` is `.system(size:)`,
  fixed, so the bar never scales with the user's text size — which is *why*
  §6.1's fit numbers are safe. True of the three-tab bar today, so it is an
  existing accessibility gap rather than a cost of `TRAIN`, and it wants its own
  ticket.
- **Accessibility of the logging screen.** It is the app's first dense grid of
  numeric inputs, and §6.4's cursor and in-row commit are both new things to
  describe to VoiceOver. The screen is settled now, so this is ticketable
  rather than fog.
- **Whether the picker should distinguish a custom exercise from a catalog
  one**, and how a growing custom list stays findable. #4 settled that the model
  marks a custom exercise in no way at all, so nothing in the store forces or
  blocks a distinction. It still carries the thumbnail decision: wanting a
  thumbnail per exercise flips the catalog source to RepDB and pulls an
  attribution surface into scope (§4).
- **Repeating a set three rows up in one tap**, which no variant after round 1
  could do. A drop set is the case for it.
