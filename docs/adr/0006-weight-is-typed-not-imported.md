# ADR 0006 — A weigh-in is typed, and the only way to fix one is to delete it

**Status:** accepted, 2026-10-23
**Follows:** [ADR 0005](0005-the-mvp-is-body-weight-and-the-lifts.md), which cut
the app to two features and left this one half-finished

## The decision

**The Apple Health import is removed.** Every weigh-in is typed by hand. There
is no `HealthKitService`, no permission flow, no sync glyph, no HealthKit
entitlement and no `NSHealthShareUsageDescription`.

**A weigh-in can be deleted**, by swiping its row on the `WEIGHT` tab. That is
also how one gets corrected: there is no edit.

## Why remove the import

**It was the only reason the app asked for anything.** HealthKit meant an
entitlement, a usage-description string, a permission sheet, an authorisation
state to render (`NOT LINKED` / `SYNCING…` / a sync time), a de-duplication key
on every row, and a failure mode — `HEALTH · UNAVAILABLE` — that exists purely
because HealthKit does not run in the simulator and which cost two rows in
`docs/WORKFLOW.md`'s troubleshooting table. The app now asks for no permissions
at all and has no entitlements file.

**It was half the model for a tenth of the value.** `WeightEntry` carried a
`sourceRaw` whose interesting case was `appleHealth`, and a
`healthKitIdentifier` that existed solely so a re-sync would not write the same
sample twice. Both are gone. What it bought was saving four taps on a morning
that already involves standing on a scale and reading a number off it.

**A number the user did not type is a claim the app made on their behalf.**
This is the same argument `CONTEXT.md` already makes about **Last Time** and the
logging screen — *the app never writes it into an input, because a number they
did not type is not their claim*. The weight tab was the one place the app did
not hold to it. Now it does, and the rule is the app's throughout rather than
the training tab's local habit.

## Why deleting, and why deleting is the whole of editing

Removing the import makes the entry list **the only record of a weigh-in there
is.** Before, a deleted row would come back on the next sync; now a typo is
permanent unless it can be removed. So the delete is not a convenience that
arrived alongside the cut — it is what the cut made necessary.

There is **no edit**, and that is deliberate. A weigh-in is a date and one
number. Editing it means a screen with two fields, a draft state and a save, to
change a value that can be deleted and retyped in the time the screen takes to
open. Delete-and-retype is also honest about what happened: the wrong number was
never a measurement.

**No confirmation dialog.** The repo confirms a delete that takes something
*else* with it — a Session's every set, a Routine whose name past Sessions still
resolve. A weigh-in owns nothing. The swipe is already the deliberate act, and a
dialog on top of it would put friction on the only path there is to fixing a
typo.

## What was rejected

**Keeping the import behind a setting.** A toggle does not remove the
entitlement, the permission sheet, the usage string, the `sourceRaw` case or the
de-duplication key; it adds a branch to all of them. The surface is the cost,
not the default.

**An edit sheet instead of a delete.** See above: two fields and a save cycle to
avoid retyping one number, and it would leave the list with no way to remove a
row that should not exist at all.

**Swipe-to-delete *and* a visible `−` per row**, as the logging screen has. That
`−` is right there because a set sits among four others in a panel you are
looking at mid-lift, and reaching for a swipe with a barbell waiting is worse
than a button. A weight list is ninety rows read at rest; ninety delete buttons
is noise.

## Consequences

- `Kaizen/Services/HealthKitService.swift` and `Kaizen/Kaizen.entitlements` are
  deleted, as are `INFOPLIST_KEY_NSHealthShareUsageDescription` and the
  `CODE_SIGN_ENTITLEMENTS` build setting. The camera and photo-library usage
  strings go with them — they were left behind by ADR 0005 and described
  features that no longer exist.
- `WeightSource` keeps two cases, `manual` and `sample`. The second never
  reaches a device; it is how the simulator's fabricated history is told apart
  from a number somebody stood on a scale for. A store holding the old
  `appleHealth` string reads back as `.manual`, and a test pins that.
- `RootView.bootstrap()` is no longer `async`. Seeding the catalog was the only
  work left in it once the import went.
- The `WEIGHT` tab is a `List` rather than a `ScrollView`, because `onDelete` is
  what swipe-to-delete is, and it is not worth hand-rolling.
- The app requests no permissions and ships no entitlements. On a phone that
  means one less thing that can expire, be refused, or silently stop working.
