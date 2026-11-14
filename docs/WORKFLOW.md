# Working on Kaizen

Three loops, in the order you reach for them:

| Loop | Command | What it is for |
|---|---|---|
| Simulator | `scripts/sim.sh` | Iterating on a screen. Seeds the 120-day demo history. |
| Tests | `scripts/test.sh` | The maths and the store. Seconds, no phone involved. |
| Phone | `scripts/device.sh install` | Living with it: your weigh-ins and your sessions. |

`scripts/doctor.sh` checks everything the three depend on and says what to do
about anything missing. Run it first when something stops working.

Every script below has a `make` target with the same name — `make sim`,
`make test`, `make install`, `make doctor` — and flags become variables
(`make sim TAB=plan`). This document spells out the scripts, since they are what
the targets run and what the flags belong to.

## One-time setup

1. **The iOS platform.** Xcode's SDK has to have a matching simulator runtime,
   or it rejects every destination — simulators *and* phones — with
   "iOS 26.5 is not installed", even though the project is fine. About 8 GB:

   ```
   xcodebuild -downloadPlatform iOS
   ```

2. **An Apple ID in Xcode, and an accepted agreement.** Add your Apple ID under
   **Xcode ▸ Settings ▸ Accounts**, and make sure
   [developer.apple.com/account](https://developer.apple.com/account) has no
   pending Program License Agreement. Either one missing stops Apple issuing a
   provisioning profile, and the last line of the build failure is always the
   unhelpful `No profiles for 'com.miro.kaizen' were found` — the real reason is
   the line above it.

3. **Your team.** The device build has to be signed by a team. The scripts take
   it from `DEVELOPMENT_TEAM` in `scripts/local.env`, else from Xcode's signed-in
   teams, else from the certificate in the keychain:

   ```
   cp scripts/local.env.example scripts/local.env
   ```

   The team ID is the **OU** of the certificate, not the id in brackets after
   the name — that one is the individual developer, and passing it to xcodebuild
   fails with `No Account for Team`:

   ```
   CN=Apple Development: you@example.com (XQU95N3575), OU=MT23DRL63Z
                                          ^ developer      ^ team
   ```

   `scripts/local.env` is not in git — it is the one file with anything
   machine-specific in it.

4. **The first install.** Do this one from Xcode, with the phone connected:
   select it in the toolbar and press ⌘R. Xcode registers the device and creates
   the provisioning profile, which is interactive the first time and scripted
   every time after. Then approve the developer certificate on the phone under
   **Settings ▸ General ▸ VPN & Device Management**.

## The phone loop

```
scripts/device.sh install          # backup, build, install, launch
scripts/device.sh install --no-backup
scripts/device.sh backup           # just the backup
scripts/device.sh restore backups/20260927T094100
scripts/device.sh logs             # relaunch with the console attached
scripts/device.sh files Library    # list what is in the app's container
```

`install` copies the app's data container into `backups/<timestamp>/` before it
builds. That takes a few seconds and has saved the only copy of your history more
than once — `--no-backup` is there for the first install, when there is nothing
to copy yet.

## Does your data survive an update?

**Yes.** Installing over the app that is already on the phone is an update, not a
fresh install: iOS keeps the app's container, so the SwiftData store — your
weigh-ins and every Session you have logged — is still there. You can rebuild
and reinstall twenty times a day and never lose a weigh-in.

Four things *do* destroy it, and all four are avoidable:

| What | Why | What protects you |
|---|---|---|
| Deleting the app from the home screen | iOS deletes the container with it | Don't. If you must, `scripts/device.sh backup` first. |
| Signing the next build as a different team | iOS refuses the update; the only way forward is to delete the app | `scripts/local.env` pins the team so it cannot drift |
| A model change the store cannot be read with | SwiftData refuses to open the file | Versioned schema + `ModelStore` quarantine (below) |
| `-resetData` in your Xcode scheme | Wipes and re-seeds | On a phone it is ignored unless `-resetDataForce` is also passed |

### The schema

`Kaizen/Models/KaizenSchema.swift` declares the store's version, and
`KaizenMigrationPlan` declares how an older store gets to it.

**Right now the version is V2 (V1 plus `SessionExercise.note`, #57), with no
stages.** 0.3.0 went to TestFlight writing V1, and `scripts/device.sh install`
puts the app on a real iPhone with real data, so V1 stores exist that this build
has to open. A model
change without a new version quarantines it and starts the app empty.
`StoreTests.storedShapeIsPinned` fails on any such change, because the version
number alone cannot see one.

Before changing a `@Model` (and update the pinned shape in the same change):

- **Adding** a model, or a property that is optional or has a default, is
  inferred by SwiftData's automatic lightweight migration. Raise the version
  (rename `KaizenSchemaV2` to the next number) and add a fixture store, below.
  Do not declare a `.lightweight` stage by nesting the old models beside the
  current ones: same-named `@Model` classes in one process make every
  relationship write trap, which is what V2's first attempt hit.
- **Removing** a model is lightweight too — no row that survives has to be
  rewritten.
- **Renaming or retyping** a property, or changing a relationship, needs a
  `.custom` stage that copies values across, and the old shape has to stay
  available for it to read from. That means nesting *every* model in *every*
  version, as Apple's samples do, with top-level typealiases to the newest —
  never a nested old model beside a same-named top-level one (see above).
- **Capture a fixture store** written by the outgoing version while its shape is
  still in the source, and add a test that opens it under the new schema. That
  is the only migration test that proves anything about data a *build* wrote
  rather than data this source tree wrote.

`StoreTests.dataSurvivesReopening` is the test that fails when a change would
have cost you your history: it writes a store, opens it again with the current
schema, and expects the data back. Run `scripts/test.sh` after touching a model.

`StoreTests.migrationIsDeclared` is the cheap guard in the meantime: it asserts
one stage per version step, so the day a second version is added without a stage
to carry it, that fails rather than somebody's phone does.

### When the store cannot be opened anyway

`ModelStore` does not crash. It moves the unreadable file — and its `-wal` and
`-shm` sidecars — into `Application Support/Quarantine/<timestamp>/`, opens a
fresh store, and the app launches with a banner saying so. Nothing is deleted, so:

```
scripts/device.sh backup                 # pulls the quarantine directory too
scripts/device.sh files Library/Application\ Support/Quarantine
```

A crash-on-launch would have left you deleting the app, which is exactly the one
action that loses everything.

### Provisioning expiry

On a free Apple ID the provisioning profile lasts **seven days**: after that the
app refuses to launch until it is reinstalled. Re-running
`scripts/device.sh install` fixes it, and **your data is untouched** — the app
was never deleted. A paid Apple Developer membership makes it a year, and also
opens up TestFlight, which would let you install without a Mac in reach.

## The test pipeline

```
scripts/test.sh                       # everything
scripts/test.sh --filter WeightTrendTests
scripts/test.sh --clean
```

The destination is resolved at run time rather than pinned, so the same command
works on a laptop and on a CI runner with different runtimes installed.

`.github/workflows/ci.yml` runs on every push to `main`, every pull request, and
on demand. Two jobs:

- **Build and test** — `scripts/test.sh`, with the result count in the run
  summary and the `.xcresult` bundle uploaded as an artifact when it fails.
- **Release build** — Release is a genuinely different build: every launch
  switch and the sample-data seeding are compiled out of it, so a mistake inside
  an `#if DEBUG` block is invisible until something builds it.

What the suite covers today:

| Suite | What it pins down |
|---|---|
| `WeightTrendTests` | The 7-day averages, the week/month deltas, boundary days, gaps in the sparkline, the sparkline window |
| `WeightEntryTests` | Typing and deleting a weigh-in, and what deleting does to the trend |
| `StoreTests` | The schema loads, data survives reopening, an unreadable store is quarantined, deletes cascade |
| `SeedingTests` | Demo content seeds once, never overwrites real data, and stays off the phone |
| `SetWeightTests` | How the weight on a set displays, and what a typed weight field accepts |
| `TrainingModelTests` | The delete rules, contiguous positions after a delete or a drag, a bodyweight set storing no weight |
| `SessionLifecycleTests` | Start, resume, finish, discard, and the rule that no finished Session holds zero sets |
| `SetDraftTests` | What a tick writes, that nothing is ever put in a field, and how many rows a plan lays out |
| `TrainingHistoryTests` | Last Time, Personal Best and the sparkline — finished Sessions only, and an exercise twice in one |
| `CatalogTests` | The seeder adds and never reconciles, and the bundled file stays inside its bound |

Tests run against the app target, so they can use SwiftData and UIKit. The
simulator they run in is thrown away between runs; nothing they write reaches
your phone.

## Sample data

The simulator seeds ~120 days of fabricated weigh-ins and a couple of Routines
with some finished Sessions, so the screens have something to show. A build on the phone does not, because fabricated entries would sit in the
same store as your real ones and drag every average with them.

**The exercise catalog is not sample data.** It seeds on the phone too, from
`Kaizen/Resources/exercise-catalog.json`, because it is the app's own content
rather than a demo convenience — and it is keyed on a stored version, not on the
store being empty, so a later build can ship a longer list. See
`docs/workout-tracker-spec.md` §4.3; `-noSampleData` does not turn it off.

| Argument | Effect |
|---|---|
| `-startTab train` | Opens straight to a tab (`weight`, `train`) |
| `-seedSampleData` | Seeds the demo history anywhere, including the phone |
| `-noSampleData` | Starts empty in the simulator, like the phone does |
| `-resetData` | Wipes and re-seeds. On a phone, needs `-resetDataForce` too |
| `-AppleLanguages (de)` | Runs Kaizen in German (or `(en)`) whatever the simulator's language |

`scripts/sim.sh` has flags for the common ones: `--tab`, `--lang`, `--reset`,
`--no-sample-data`, `--console`.

## When something breaks

| Symptom | Cause | Fix |
|---|---|---|
| "iOS X.Y is not installed", destinations listed as ineligible | SDK newer than every installed runtime | `xcodebuild -downloadPlatform iOS` |
| "No eligible iOS destination" right after an Xcode update, but `xcodebuild -showdestinations` does list simulators | The scripts parse `-showdestinations`, and Xcode renames its section headers between releases (26: "Available"/"Ineligible destinations"; 27: "Destinations compatible/incompatible with") | Widen the match in `compatible_destinations` in `scripts/lib.sh` — the download is *not* the fix here |
| `make sim` says "Running" but no simulator window appears | Xcode 27 deleted Simulator.app and replaced it with DeviceHub.app, so `open -a Simulator` fails and the device runs headlessly | Already handled by `open_simulator_ui` in `scripts/lib.sh`; if it warns, run `scripts/doctor.sh` — it checks for the UI app |
| "No connected iPhone" | Locked, untrusted, or asleep | Unlock it, tap Trust, `scripts/device.sh list` |
| `No Account for Team ...` | Wrong team ID, or no Apple ID in Xcode | `scripts/doctor.sh`; the team is the certificate's OU |
| `No profiles for 'com.miro.kaizen' were found` | Apple refused to issue one — the line *above* it says why | Read the preceding error; on its own it usually means no Apple ID in Xcode ▸ Settings ▸ Accounts |
| `PLA Update available` / `don't have access to this membership resource` | Apple changed the Program License Agreement and the account has not accepted it | Sign in at developer.apple.com/account and accept it, then re-run |
| Install fails on the signature | Previous build signed by another team | Compare with `scripts/local.env`; if the app must be deleted, restore from `backups/` afterwards |
| App stops launching after a week | Free-account profile expired | `scripts/device.sh install` |
| A simulator store will not open after a model change | Expected before release: there is no migration stage, by design | `make sim RESET=1` |
