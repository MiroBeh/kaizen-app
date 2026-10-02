# Where `exercise-catalog.json` came from

Curated 2026-10-02 for the `TRAIN` tab. The research behind the choice is
`docs/research/exercise-catalog.md` (issue
[#3](https://github.com/MiroBeh/kaizen-app/issues/3)); this note is the part
that has to sit beside the file itself, so the decision stays auditable without
going and finding the ticket.

| | |
|---|---|
| **Source dataset** | Free Exercise DB — <https://github.com/yuhonas/free-exercise-db> |
| **Branch** | `main`, dataset state as investigated 2026-09-27 |
| **Licence** | The Unlicense — a public-domain dedication with **no** obligations: no attribution, no notice, no ShareAlike |
| **Fields taken** | `name` and `primaryMuscles`, as raw material only |
| **Fields deliberately excluded** | `instructions` and `images` |

No upstream commit SHA is pinned, because nothing here is a copy: the names were
rewritten to the house convention and the muscle groups collapsed to Kaizen's
six by hand. If this file is ever re-derived from the dataset rather than edited
in place, pin the SHA then — the ids are the join key and they must not move.

## Why instructions and images were left behind

The Unlicense covers what the dataset's own maintainer can dedicate, and that is
the metadata. The `instructions` prose and the `exercises/*/[01].jpg` images
trace back to an upstream repo (`wrkout/exercises.json`) whose maintainer
disclaims the image copyright — identical file hashes confirm they are the same
bytes. So they are unlicensed third-party content wearing a permissive licence.

Nothing from `instructions` or `images` may be copied into the app, a comment, a
test fixture or `SampleData`. Wanting a thumbnail per exercise in the picker is
the one trigger that would switch the source to RepDB, whose images *are*
licensed for in-app use — and that would pull an attribution surface into scope.

## What the file is, and what it is not

- **It is the app's own content, not demo content.** It seeds on a real device
  too, which is the opposite of `SampleData`.
- `catalogVersion` is the only thing that makes a later release's entries
  arrive: `ExerciseCatalog` inserts the ids this store has never seen and never
  rewrites a row it already seeded, because the user may have renamed it.
- **Ids are minted here and permanent.** Correcting a name leaves the id alone.
  An id is never reused and never renamed, so re-seeding can join on it.
- The names follow `[Modifier] [Equipment] Movement`, singular, Title Case, with
  no grip suffixes unless the variant is genuinely separate in training:
  `Barbell Bench Press`, not `Barbell Bench Press - Medium Grip`; `Pec Deck`,
  not `Butterfly`.
- **70 entries**, inside the 60–85 the picker was sized for — roughly a
  scroll-free screen per muscle-group section. `CatalogTests` holds the file to
  that bound, to every key the seeder reads, and to nothing else.
