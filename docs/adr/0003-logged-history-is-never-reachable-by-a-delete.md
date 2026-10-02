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

This is not a hypothetical. SwiftData **infers** a rule when none is declared,
and the inferred behaviour on a to-one relationship is to nullify. A single
`@Relationship` written without thinking is enough to turn "I don't do cable
flies any more" into "the four months of cable flies I did are gone", and there
is no backend and no iCloud: the store on the phone holds the only copy.

Three tickets each ruled on their own corner of this, and #10 restated all of
them as invariants. They are collected here because they are one decision, and
because an implementation session that breaks one of them cannot tell from the
model that it has.

## Decision

**No delete rule from an `Exercise` into anything that references it, ever.**
Not from `RoutineExercise`, not from `SessionExercise`, and so never into a
`SetEntry`.

**Removing an exercise is always a soft hide** — `Exercise.hiddenAt` — and there
is one path for it, for catalog entries and user-created ones alike. A hide is a
pure flag flip: it edits no Routine and no Session, it removes the exercise from
the picker, and **the surviving row is its own tombstone**, so a later catalog
version cannot reinsert what the user hid. `SHOW HIDDEN` in the picker is the
way back.

**Deleting a Routine writes a tombstone, not a delete** — `Routine.deletedAt`,
invisible and permanent, with no unhide and no `SHOW HIDDEN`. It exists so that
a Session from six months ago still resolves the name `PUSH DAY`. **No delete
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

**Every `.noAction` is declared explicitly** rather than left to the default, so
the invariant is readable in the model instead of implied by an absence.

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
it looks like tidying up. The guard is in `StoreTests`: deleting a Session
leaves its `Exercise` rows and its `Routine` standing, and hiding an `Exercise`
changes no Routine and no Session.

## Rejected

**A cascade from `Exercise` into `SetEntry`**, which is what the relationship
graph suggests if you draw it without asking what the rows mean. It would make
the catalog the owner of the log, when the log is the only thing in the app that
cannot be reconstructed.

**`.deny` on the references into `Exercise`**, which would have SwiftData refuse
to delete a referenced exercise rather than quietly nullifying. It is the
strictest reading and it is tempting, but it turns `SampleData.reset`'s bulk
delete into an ordering puzzle enforced at runtime, and the app has no other
code path that deletes an exercise at all. `.noAction` plus a child-to-parent
reset order says the same thing without the trap.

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
