# Fixture stores

Two binaries, each written by a build that had never heard of the schema that
now opens it. They are the only tests that prove a migration against the data it
actually meets on a phone; every other migration test writes its store with code
that is in this source tree, so it can only prove that today's shape opens
today's shape.

| File | Written by | Proves |
|---|---|---|
| `v1.store` | the three-tab build, before `KaizenSchemaV2` | V1 → V2 → V3 |
| `v2.store` | the four-tab build, before `KaizenSchemaV3` | V2 → V3, the MVP cut |

---

## `v1.store`

A SwiftData store **written by the shipped V1 build** — the four models
`KaizenSchemaV1` listed, and nothing else. `StoreTests.theShippedV1StoreMigrates`
copies it out of the test bundle, opens it under the current schema and reads
its weigh-ins back.

**It holds** six weight entries (one manual, five from Apple Health, newest
83.4 kg), one check-in with all three poses and the note `week 4`, and plan
targets at 2310 kcal / 185 g protein. Only the weight entries are readable
afterwards: V3 drops the other three models, and this store running through two
lightweight stages without losing the weigh-ins beside them is the point.

---

## `v2.store`

A SwiftData store **written by the shipped V2 build** — the four-tab app, so all
eleven models `KaizenSchemaV2` listed. `StoreTests.theShippedV2StoreMigrates`
reads it under the current schema.

This is the migration that meets the phone the MVP cut actually ships to.
`v1.store` proves a three-year-old install still opens; `v2.store` proves the
install somebody is using *today* does not lose its history when three models
are dropped out from under it.

**It holds** six weight entries (one manual at 83.4 kg, five from Apple Health),
one check-in with all three poses and the note `week 4`, plan targets at
2310 kcal / 185 g protein, one `Exercise` (Barbell Bench Press), one `Routine`
("Push Day") prescribing three sets of it, and one finished `Session` against
that Routine holding `80 × 8`, `80 × 8`, `80 × 6`.

Afterwards the weights, the Exercise, the Routine and the Session are all still
there and the first three models are gone. The Session is the part that matters:
a weigh-in can be re-imported from Health, and a logged set cannot be recovered
from anywhere.

Captured at `70762c4` — the V2 tip — by a throwaway test that opened a container
on a file URL with `CurrentSchema`, wrote the rows above and saved. Its `-wal`
came out empty, as the V1 note describes, so the `.store` is the whole of the
data.

---

## How it was made, and how to make the next one

Both the same way, and the recipe is the same for the next one. From a tree at
the last commit where the version you want to capture is still `CurrentSchema`
(`ea2b3de` for V1, `70762c4` for V2), a throwaway test opens a `ModelContainer`
on a file URL with `CurrentSchema`, writes representative rows, and saves. The
resulting `.store` is copied in here and the test deleted.

What makes a row worth writing: something only that version could produce, and
something the *next* version must not lose. `v2.store` has a finished Session
for the second reason and a check-in for the first.

There is no `-wal` beside either on purpose: closing the container checkpoints
the write-ahead log, which leaves it empty, so the `.store` is the whole of the
data. If a future fixture is captured without a clean close, its `-wal` has to
come too or the store will read short.

Do the same at each version while its shape is still live: every version gets
this guard for free once the binary is here, and the point of the guard is that
the file was written by a build that had never heard of the schema opening it.
