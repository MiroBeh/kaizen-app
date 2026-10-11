# `v1.store`

A SwiftData store **written by the shipped V1 build** — the four models
`KaizenSchemaV1` listed, and nothing else. `StoreTests.theShippedV1StoreMigrates`
copies it out of the test bundle, opens it under the current schema and reads
its contents back.

It is the only test that proves the migration which actually meets real data on
a phone. Every other migration test writes its store with code that is in this
source tree, so it can only ever prove that today's shape opens today's shape.
The V1 shape is gone from the source, so the bytes have to be checked in.

**It holds** six weight entries (one manual, five from Apple Health, newest
83.4 kg), one check-in with all three poses and the note `week 4`, and plan
targets at 2310 kcal / 185 g protein.

## How it was made, and how to make the next one

From a worktree at the last commit before `KaizenSchemaV2` existed
(`ea2b3de`), a throwaway test opened a `ModelContainer` on a file URL with
`CurrentSchema` — V1 at that commit — wrote the rows above, and saved. The
resulting `.store` was copied here and the worktree deleted.

There is no `-wal` beside it on purpose: closing the container checkpoints the
write-ahead log, which left it empty, so the `.store` is the whole of the data.
If a future fixture is captured without a clean close, its `-wal` has to come
too or the store will read short.

Do the same at the V2 commit when V3 arrives: every version gets this guard for
free once the binary is here, and the point of the guard is that the file was
written by a build that had never heard of the schema opening it.
