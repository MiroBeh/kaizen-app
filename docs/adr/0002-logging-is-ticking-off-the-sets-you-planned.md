# 2. Logging is ticking off the sets you planned

Status: Accepted, 2026-10-02
Issue: [#12](https://github.com/MiroBeh/kaizen-app/issues/12)
Prototype: branch `prototype/logging-input` — `make sim PROTOTYPE=l`
Amends: [ADR 0001](0001-history-is-a-journal-of-days.md), and the **Routine** and
**Routine Exercise** entries in the glossary, which were settled by
[#6](https://github.com/MiroBeh/kaizen-app/issues/6)
Open consequences since settled by [the spec](../workout-tracker-spec.md):
whether the plan survives a cold launch (§7.1), what the typed-or-not flags mean
(§7.2), and how the keyboard is dismissed (§7.4)

## Context

[#2](https://github.com/MiroBeh/kaizen-app/issues/2) settled the model of a
logged set and left the input mechanics open — and made them sharper by
constraining them: a Set Entry cannot exist unfilled, so there are no blank rows
to tick off and each row appears as a set is completed.

Twelve variants were built and driven in four rounds, each round a reaction to
the one before rather than a redesign. The findings are
`docs/prototypes/logging-input.md` on the prototype branch, numbered 1 to 39, and
they are the reasoning behind everything below.

- **Round 1 — A · PAD / B · LEDGER / C · DIALS.** An app-owned keypad, steppers,
  and wheels. *"Everything needs to be simpler. You are doing this during an
  intense workout session."*
- **Round 2 — D · SLATE / E · TAPE / F · DOCK.** A's header, B's one scroll and
  plain text fields, held fixed; only where the fields sit varied. *"Way better
  now, but: greyed values showing last time as a quick fill, and a preplanned
  amount of sets."*
- **Round 3 — G · GRID / H · TICK / I · TARGET.** Both asks, each reversing
  something written down. What varied was where the plan and the ghosted values
  come from — last time, you, or the Routine. **I won.**
- **Round 4 — J · CHECKLIST / K · SLIP / L · STAGE.** Built on I. The bar that
  committed a set was deleted and replaced by a checkmark in the row; add and
  delete became visible functions; and every marker that said a set fell short of
  its target came off. **L won.**

The three things that decided it, in the order they were conceded: typing is the
expensive act and the screen should mostly not require it; the number you are
about to lift was decided when the Routine was written, not between sets; and a
screen that scores you against that number is not a screen anyone wants mid-set.

## Decision

**A Session Exercise is laid out as the rows its Routine asked for**, before any
of them is performed. Bench prescribed `3 × 80 × 8` arrives as three rows. A row
that holds no Set Entry is a **draft**: it has no position, it is not in the set
list, it never reaches history, and discarding it costs nothing — so #2 is intact
and "a Set Entry cannot exist unfilled" still holds.

**The commit is a checkmark in the row.** Ticking it writes the set with the
values present, typed or not. There is no bar, no bottom sheet and nothing that
opens, and the screen never asks for a second confirmation of a set.

**One row on the screen is open, and it is the set you are doing.** It is the
first row the Session still owes — the earliest exercise with a row left, and the
earliest row in it — rendered as two large fields with a full-width tick directly
underneath, so the commit is in the same block as the input and cannot end up
behind the keyboard. Everything else on the screen is a one-line row. Ticking
hands the open row to the next one, and into the next exercise when a plan is
full. Tapping any row takes it there instead.

**An empty field writes the prescription, and the model records that nobody typed
it.** The field is genuinely empty; the number is dim, carries where it came from,
and is overwritten by typing. Three prescribed sets are three taps. This is the
reversal of ADR 0001, and it is bounded: **what is ghosted is the Routine's
prescription, never last time.**

**Bodyweight is declared, not implied.** Once a field can hold a ghost, an
untouched weight field no longer means "no external load" — so a `BW` control
sits beside the fields of the open row whenever the ghost carries a weight, and
is absent when it does not. An exercise with no prescription keeps the old rule:
an empty weight field is a complete Set Entry meaning no load.

**Adding a set is a button at the end of the rows.** The rows equal the plan
exactly, with no spare row waiting, because a row that is always there makes "this
exercise is done" unreadable. A set past the plan costs one tap on `+ SET n`, and
a prescription is a plan rather than a cap.

**Deleting a set is a `−` on its row, visible at all times, with no mode to
enter. Deleting or reordering an exercise is in a `⋯` menu in that exercise's
header.** They are different acts and are deliberately not next to each other: you
delete a set between sets, and an exercise about twice a month.

**Un-ticking a written set deletes it**, renumbering the survivors per #2, and
hands its numbers back to the open row so a mis-tap costs a re-tick rather than a
retype. Correcting a set is tapping its values, which re-opens that row.

**Last time is the only reference block above the input** — verbatim, read-only,
every set, as ADR 0001 requires. The prescription is not summarised above it,
because it is already the number of rows and the ghost inside each of them, and
two reference blocks above one input disagree with each other by nature.

**Nothing on the screen says you fell short.** The count of sets done against sets
planned stays, in one tone, whether you are ahead, level or behind. There is no
deviation marker, no arrow, no second colour and no "behind target" anywhere. The
app records what you did; it does not grade it.

**FINISH stays bracketed in the header and DISCARD behind the header's `⋯`**, with
#8's semantics unchanged: finishing prunes empty exercises, renumbers, and
discards the Session outright if it holds no sets.

## Consequences

**The Routine grows a prescription, so #6 is reopened by this decision and the
glossary is amended with it.** A Routine Exercise now carries a set count, a rep
target and a weight alongside its place in the order — that is what makes the
rows and the ghost possible, and it is the only thing that can plan an exercise
you have never done. Triceps pushdown, prescribed but never performed, is the case
that settled it: a plan derived from history cannot plan anything new. The Routine
editor therefore grows a screen to enter those numbers on, which is a feature and
not a tweak, and the schema is
[#10](https://github.com/MiroBeh/kaizen-app/issues/10)'s.

**An exercise the Routine never mentioned has no plan and no ghost**, and falls
back to one open row with empty fields. That is correct and it is also the cost:
an ad-hoc Session is the whole screen in that mode, and the panel has to say why
it is empty rather than looking broken.

**ADR 0001's pre-filling rule is narrowed, not abandoned.** Its objection was that
the app would write weights nobody chose by copying last week's number forward for
one-tap confirmation. A prescription is a number the user did choose — at a desk,
thinking about training, rather than out of breath — and last time is still never
written into an input. The prototype measured the rest of the objection with an
`UNTYPED n / n` counter, and that counter is the honest way to audit this
decision after a few real Sessions: if nearly every logged number turns out to be
one nobody typed, ADR 0001 was right and this is the thing to revisit first.

**A Set Entry should record whether each number was typed.** Two booleans, written
at the moment of entry, and the only way the question above can ever be asked of
real history. Input to #10, not decided here.

**Whether the plan survives a cold launch decides whether it is model state.** An
in-progress Session is on disk from the moment it starts (#8). If the rows are
still laid out after a relaunch, the plan is stored rather than computed, and #10
has to carry it. The prototype's `RESUMED` state assumes it is — that is the
assumption to confirm, because the alternative is asking for the plan again
mid-workout, which is worse.

**`Kaizen/Design/` grows three things**: a plain monospaced field with the
`SetWeightInput` typing rule, a ghost state for that field, and a row that
commits. It does *not* grow the keyboard accessory bar rounds 2 and 3 said it
would, because this decision deletes it. It also loads meaning onto two colours
that a display-only system has only ever used for emphasis — dim now means "a
number nobody typed", and a filled tick means "written".

**Dismissing the keyboard is an open build problem, not a design one.** `decimalPad`
has no return key and this screen has no bar to put a `✕` on, so a half-typed row
you decide not to log leaves the keyboard up. Ticking clears it, and the scroll
dismisses it interactively; whether that is enough is for the implementation to
answer, and if it is not, the answer is a toolbar and this consequence is where
that was predicted.

## Rejected

**J · CHECKLIST**, which put live fields in every row. It is the literal reading
of the feedback and the densest screen of the twelve — index, target, two fields,
a bodyweight control and a tick inside 325pt — and the bodyweight control only
fits because it is hidden on every row but the one with focus. Its tick also
travels with its row, so the commit for the row you are typing in depends on the
screen having scrolled that row clear of the keyboard, which is behaviour rather
than a guarantee.

**K · SLIP**, where a row is a line of text until you tap it, and no keyboard
opens in the common case. The fastest of the twelve and the strongest argument
against itself: a row reading `80 × 8` in dim, with a tick beside it, is the
screen that most looks like the set is already logged, which is exactly what ADR
0001 was afraid of. Its `EDIT` mode is the better answer to deleting — `−` and `✓`
are never both live — and if the `−` on every row proves to be a hazard in use,
that mode is where to go.

**Deviation markers** (`↓ 2.5 KG`, `↑ 2 REPS`) and a completion signal that
changes colour when you are behind. They were variant I's best argument — the only
way any variant could tell intent from outcome — and they read as the app telling
you off. Removing them is also what re-opened whether the prescription is worth
its model change at all, since a positional ghost derived from last time (G) gets
the same rows and the same dim numbers for free. The answer is the exercise you
have never done, and it is the whole of the margin.

**The keyboard accessory bar** that rounds 2 and 3 both grew, along with the
`LOG`, `DELETE` and `BW` it carried. It solved a real problem — iOS's keyboard
covers the bottom ~45% of the screen — and it solved it by putting the commit
somewhere the layout could not reach. Pinning the commit under the fields solves
the same problem inside the layout.

**Everything from rounds 1 and 2 that this supersedes**: the app-owned keypad, the
`Double` stepper, the hand-rolled wheel, the ±1.25 nudges, the step selector, the
per-row `AGAIN`, and a `FINISH` at the bottom of the scroll. The one capability
lost with them is repeating a set three rows up in a single tap, which no variant
after round 1 could do, and which a drop set is the case for.
