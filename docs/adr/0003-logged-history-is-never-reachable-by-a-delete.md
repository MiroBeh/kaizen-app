# 3. Logged history is never reachable by a delete

Status: Accepted, 2026-10-02
Issues: [#4](https://github.com/MiroBeh/kaizen-app/issues/4),
[#6](https://github.com/MiroBeh/kaizen-app/issues/6),
[#9](https://github.com/MiroBeh/kaizen-app/issues/9),
[#10](https://github.com/MiroBeh/kaizen-app/issues/10)
Spec: [the TRAIN tab](../workout-tracker-spec.md) §2.4

## Context

A Set Entry references an Exercise, and a Session may reference a Routine. Both
of those are things the user can remove from the UI. So the obvious SwiftData
shape — a `deleteRule` that tidies up after a removal — would mean that deleting
an exercise from a picker, or a Routine from a list, silently destroys logged
history that mentions it.

This is not a hypothetical. A single `@Relationship` written with `.cascade` on
it — the rule the relationship graph suggests if you draw it without asking what
the rows mean — is enough to turn "I don't do cable flies any more" into "the
four months of cable flies I did are gone". There is no backend and no iCloud:
the store on the phone holds the only copy.

Three tickets each ruled on their own corner of this, and #10 restated all of
them as invariants. They are collected here because they are one decision, and
because an implementation session that breaks one of them cannot tell from the
model that it has.

## Decision

**No delete may ever reach a `SetEntry`.** Nothing cascades from an `Exercise`
into anything that references it — not `RoutineExercise`, not `SessionExercise`,
and so never a `SetEntry`.

**The rule is `.nullify`, written out explicitly**, on `RoutineExercise.exercise`,
`SessionExercise.exercise` and `Session.routine`. It is what SwiftData infers
when nothing is declared, and that is precisely why it is declared: an invariant
this important should be readable in the model rather than resting on a default
nobody checked. What it buys is that a delete nothing expects costs a *name* and
never a *set* — the reference goes nil, the logged set survives, and the screen
renders a placeholder.

**Removing an exercise is always a soft hide** — `Exercise.hiddenAt` — and there
is one path for it, for catalog entries and user-created ones alike. A hide is a
pure flag flip: it edits no Routine and no Session, it removes the exercise from
the picker, and **the surviving row is its own tombstone**, so a later catalog
version cannot reinsert what the user hid. `SHOW HIDDEN` in the picker is the
way back.

**Deleting a Routine writes a tombstone, not a delete** — `Routine.deletedAt`,
invisible and permanent, with no unhide and no `SHOW HIDDEN`. It exists so that
a Session from six months ago still resolves the name `PUSH DAY`. The one hard
delete is a Routine no Session was ever trained under, backed out of empty in
the editor: there is no name to keep. **No delete
rule from `Routine` into `Session`, ever**, and `Routine` carries no `sessions`
array at all, so there is no relationship for a cascade to be inferred on.

**`Routine → RoutineExercise` cascades**, and that is the one cascade that is
safe without argument: a Routine Exercise holds what you intended, never what
you did.

**One delete does destroy logged history, and it is the only one**: deleting a
`Session` cascades to its Session Exercises and its Set Entries. It is reachable
from exactly two places, each with a confirmation that names the consequence —
`DISCARD` on a Session in progress, and `DELETE SESSION` on a finished one,
whose confirmation states that this is the only copy. Deleting a finished
Session's **last** Set Entry removes the Session too, and that confirmation says
so before it happens rather than after.

**A nil reference is therefore a state the screens must render**, not one they
may assume away: a placeholder name, never a dropped row, so that a bug stays
visible instead of silently hiding a logged set.

## Consequences

**The catalog accumulates rows that no longer appear anywhere.** A hidden
exercise is a permanent row, and nothing ever reclaims it. That is the price,
and at a catalog of 60–85 entries plus however many the user creates it is not a
price worth engineering against.

**Renaming is how a mistake gets fixed, not deleting.** Any exercise can be
renamed and its muscle group changed, and history shows the new name because the
name is read live and nothing is snapshotted. So a typo in a custom exercise
costs an edit, never a delete-and-recreate that would split its history in two.

**A hidden exercise still trains.** It stays in its Routine, dimmed, and still
becomes a Session Exercise when that Routine is started — because a hide that
could silently change what a Routine trains would be a worse surprise than a
dimmed row.

**Uniformity was chosen over necessity for catalog entries.** A catalog exercise
*could* have been undeletable, since it will be reinserted by the seeder anyway.
Hiding it by the same mechanism means one code path and one mental model, and at
roughly a dozen rows per picker section there was never a pressing need to let
the user prune it at all.

**The two soft-removal flags look identical and are not the same mechanism.**
`hiddenAt` is user-visible state with a documented way back; `deletedAt` is
invisible and permanent. The names differ deliberately, and nothing should
factor them into a shared protocol.

**This is the invariant most likely to be broken by accident**, because breaking
it looks like tidying up — and because `.cascade` is a shorter word than the rule
that is correct. The guard is in `StoreTests`: deleting a Session
leaves its `Exercise` rows and its `Routine` standing, and hiding an `Exercise`
changes no Routine and no Session.

## Rejected

**A cascade from `Exercise` into `SetEntry`**, which is what the relationship
graph suggests if you draw it without asking what the rows mean. It would make
the catalog the owner of the log, when the log is the only thing in the app that
cannot be reconstructed.

**`.deny` on the references into `Exercise`**, which would have SwiftData refuse
to delete a referenced exercise outright. It is the strictest reading of "never",
and it is tempting precisely because it makes the store enforce the invariant
rather than the code remember it. It loses on one practical point: it turns
`SampleData.reset`'s bulk delete into an ordering puzzle enforced at runtime,
failing the reset instead of the mistake, and the app has no other code path that
deletes an exercise at all. `.nullify` plus a documented child-to-parent reset
order holds the same line without that trap.

**`.noAction`**, which was the first answer here and is the wrong one. It sounds
like "do nothing", and the appeal is that it refuses to touch history even to nil
a pointer — but what it leaves behind is a reference to a row that is gone, which
faults on read rather than reading as absent. That trades a placeholder the user
can see for a crash they cannot, in a store that is the only copy of the data,
and it contradicts the one thing this record is for: a stray delete should
degrade, not detonate.

**Hard-deleting an unused exercise** — one the user has never logged against, so
nothing would be orphaned. It is defensible and it was ruled out on uniformity:
it means two removal paths, a query to decide which one applies, and a rule the
user has to learn ("you can delete this one but not that one") in exchange for
reclaiming a row that costs nothing.

**Snapshotting the Routine's name onto the Session** instead of the tombstone,
which would have let a Routine be hard-deleted. #6 ruled it out because #9
needs a real Routine identity to answer "last time you did this Routine", and a
snapshotted string is not an identity. #9 then chose the other reading of Last
Time, but the tombstone stays: it is also what lets a deleted Routine's Sessions
be *marked* as deleted rather than merely unnamed.
