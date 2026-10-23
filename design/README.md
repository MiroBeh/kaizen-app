# Design

Where the app's look is decided before it is built. HTML mockups, opened in a
browser — nothing here is compiled, imported or read by the app.

> **Option A is the one that shipped.** The app on this branch is built to
> `option-a-hud-lite.html`. B and C are kept as the alternatives it was chosen
> over, because the argument for A only reads with them next to it. Where the
> built app and Option A disagree, see *Where the build departs from the
> mockup* at the bottom of this file — the mockup is a drawing, and two of its
> details lost to the domain model.

```
design/
├── current/Design.html          the design the SwiftUI prototype was built to
├── option-a-hud-lite.html       Option A — HUD, dialled down
├── option-b-ledger.html         Option B — The Ledger
└── option-c-one-screen.html     Option C — One Screen Deep
```

Open any file directly; each is self-contained and lays its screens out side by
side at 390 × 844.

---

## The cut these three options are drawn to

All three draw the **same app**: the MVP reduced to two features.

**In**

- **Body weight** — the trend, the days behind it, and logging one by hand.
  Typing is the only way in; the HealthKit import these mockups still assume
  was removed afterwards by
  [ADR 0006](../docs/adr/0006-weight-is-typed-not-imported.md), so the sync
  glyph drawn in each option's header is not in the built app.
- **The lifts** — Routines, a Session logged set by set, Last Time at the moment
  of entry, and a history journal. This is
  [`docs/workout-tracker-spec.md`](../docs/workout-tracker-spec.md) unchanged;
  none of the three options argues with it.

**Out**

- **Check-ins and photos**, and **Compare** with them. The camera, the three
  fixed poses, the sandbox photo store, the side-by-side.
- **The Plan tab** — calories, protein, fat, carbs, steps, cardio. These were
  values the app only ever *displayed back*: nothing was logged against them, so
  the whole tab was a form that fed a readout of itself.
- Four tabs. A two-feature app does not need four, and Option C argues it does
  not need any.

The spec's own "out, and not graduating" list stands: no volume, no 1RM, no
progression, no rest timers, no Session duration, kg only, device-local.

---

## The three options

|   | Option A | Option B | Option C |
|---|---|---|---|
| **Name** | HUD, dialled down | The Ledger | One Screen Deep |
| **Look** | The dark tactical HUD you have, stripped of brackets, scanlines and the boot animation | Warm paper, black ink, hairline rules, one serif for every number | Near-black, oversized type, one accent colour marking the one thing to tap |
| **Navigation** | Two tabs: `WEIGHT` · `TRAIN` | Two words in the header | **None.** One home screen; everything else is a sheet |
| **Type** | Space Grotesk + IBM Plex Sans/Mono *(unchanged)* | Newsreader + Inter | Archivo + Archivo Narrow |
| **Cost to build** | Lowest — `Kaizen/Design/` already renders it | Highest — the design system is rewritten, not adjusted | Medium — new tokens, but far fewer screens to build |
| **The bet** | Keep the identity, lose the clutter | The app's job is reading numbers you logged, and paper is the best surface for that | Two tabs is a tab bar that never earns its 68pt |

Each file carries four screens: the weight surface, the training root, **the
logging screen**, and history. The logging screen is the one to judge them on —
it is the only screen used with a barbell waiting, and it is where
[ADR 0002](../docs/adr/0002-logging-is-ticking-off-the-sets-you-planned.md)'s
mechanics have to survive contact with a new look: one open row on the whole
screen, the ghost inside its empty fields, the tick as the commit, and nothing
anywhere saying you fell short.

---

## Where the build departs from the mockup

Two places, both because the drawing was made before its author had read
[ADR 0004](../docs/adr/0004-a-routine-prescribes-sets-and-nothing-else.md).

- **The logging screen's open row has no ghost numbers.** Screen 03 draws `10`
  and `26` sitting dim inside the two fields, to be written if nothing is typed
  over them. That was the old domain model. A Prescription now holds **a number
  of sets and nothing else** — no rep target, no weight — so there is no number
  to ghost, and the only reference on the screen is Last Time, shown read-only
  above the fields. The fields start empty and stay empty until typed into.
  ADR 0004 has the argument; the mockup is simply out of date, and the built
  screen is right.
- **A routine row's caption is counts, not a plan.** Screen 02 reads
  `5 EXERCISES · 18 SETS`, which survived; what could not is any suggestion that
  the row knows what weight you will use.

One deliberate addition, which the mockup under-draws: the sparkline spans
**90 days** against the three delta cells' week, week-before and month. Drawing
30 days above three readouts of the same 30 days made the chart a redrawing of
the numbers beside it.

## Settled since

- **A weigh-in is deleted by swiping its row**, and that is also the only way to
  correct one. Both follow from removing the Apple Health import, which made the
  entry list the only record of a weigh-in there is —
  [ADR 0006](../docs/adr/0006-weight-is-typed-not-imported.md).
- **There are no orphaned check-in photos.** That worry assumed an installed app
  with a store full of them. The app has not shipped, so there is nothing on any
  phone to orphan, and the migration the question was really about no longer
  exists either.
- **The entries list is a `List`, not a panel.** Option A draws it inside a
  bracketed `HUDPanel`; swipe-to-delete needs a real `List`, so it reads as a
  titled section with a hairline rule, the way `ROUTINES` does on `TRAIN`.

## Still to settle

- **Units.** kg only. A `lb` toggle would touch every readout.
