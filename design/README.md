# Design

```
design/
├── current.html     the app's design — four screens at 390 × 844
└── README.md
```

Open `current.html` in a browser. Nothing here is compiled, imported or read by
the app.

## What this file is for

**It tracks the built app rather than proposing one.** `current.html` is what
the SwiftUI in `Kaizen/` renders; when one changes, the other changes with it. A
mockup that has drifted from the screen it describes is worse than no mockup,
because it gets believed.

It was chosen from three full redesigns drawn against the old four-tab app — a
light paper *Ledger*, and a *One Screen Deep* with no tab bar at all. Both lost
and both were deleted; they are in this folder's history and in
[PR #27](https://github.com/MiroBeh/kaizen-app/pull/27) if the argument is ever
worth reopening.

## The brand is not in here

The icon and the App Store copy were drawn the same way, in a `branding.html`
that is **not on `main`** — three directions and nine icons, on the
[`prototype/branding`](https://github.com/MiroBeh/kaizen-app/tree/prototype/branding)
branch. *Iron* won: a weight plate, and the name **Kaizen — Gym Logbook**. What
landed here instead is the icon itself, in
`Kaizen/Assets.xcassets/AppIcon.appiconset/`, and the argument in
[ADR 0004](../docs/adr/0004-the-brand-is-a-plate-and-a-logbook.md).

The brand holds to this file's rules rather than bending them: `AccentColor` is
pure white because `HUD.accent` is, and the one direction that wanted a brand
colour of its own lost partly for wanting it.

## The four screens

| | Screen | What it has to get right |
|---|---|---|
| 01 | **Weight** | One number readable at arm's length, and every weigh-in behind it. Typed in; swipe a row to delete. |
| 02 | **Train** | Routines as a list. Tapping one starts a Session. |
| 03 | **Logging** | The only screen used with a barbell waiting. Judge the design here. |
| 04 | **History** | A journal of days. Nothing is added up. |

## Rules the look holds to

- **Monochrome.** Near-black canvas, grey panels, white for primary values. No
  colour carries meaning anywhere — a weight going down is a `▼`, not a green
  number — so nothing depends on being able to tell two hues apart.
- **Monospaced, uppercase labels**, with tracking from `Kaizen/Design/HUDTheme.swift`.
  Digits are monospaced so a ticking number does not jitter.
- **Corner brackets and a scanline texture**, at an opacity meant to read as
  screen grain rather than stripes.
- **Every colour and tracking value comes from `HUD`.** No screen hard-codes
  either, which is why a palette change is one file.

## What the screens may not do

These are design rules with decisions behind them, not preferences:

- **No number is ever placed in an input.** A field is empty until the user
  types in it. Screen 03's open row has two empty fields — not ghosted ones —
  because a Routine prescribes a count of sets and nothing else, and Last Time
  is shown above the input, read-only, never written into it.
  [ADR 0002](../docs/adr/0002-logging-is-ticking-off-the-sets-you-planned.md)
- **Nothing says you fell short.** `1 / 3 SETS` stays in one tone whether you
  are ahead, level or behind. No deviation marker, no arrow, no second colour.
- **Nothing is added up.** No volume, no totals, no session duration on any
  history surface.
- **A Personal Best appears only on an exercise's own history** — never on the
  history list, and never in front of someone mid-set.

## Deliberate departures from the screens as drawn

- **The sparkline spans 90 days**, against the three delta cells' week,
  week-before and month. Drawing 30 days above three readouts of the same 30
  days made the chart a redrawing of the numbers beside it.
- **The entries list is a titled section with a hairline rule, not a bracketed
  panel.** Swipe-to-delete needs a real `List`, so it reads the way `ROUTINES`
  does on screen 02.

## Still to settle

- **Units.** kg only. A `lb` toggle would touch every readout, so it is worth
  doing deliberately rather than as a flag.
- **Reminders.** Not built. Nothing in the model blocks it.
