# Design

```
design/
├── current.html       the app's design — four screens at 390 × 844
├── branding.html      three branding directions and nine app icons
├── weight-entry.html  three ways to replace the weigh-in slider — tappable
├── exercise-picker.html  six ways to pick an exercise, drawn against the one we have
├── ready-made-routines.html  ready-made Routines to add in one tap — tappable
├── rest-timer.html  four places for a rest clock — tappable; D is built
├── remove-set.html  four ways to drop a planned set mid-Session — tappable; D is built
├── hig-review.html  an HIG review: ten fixes to accept or skip, the logging screen before and after
├── set-input.html  the open row: steppers vs confirm-or-change vs own keypad — tappable, with tap counts
├── new-best.html  three ways to mark a new Personal Best as the set is ticked — tappable; A is built
├── badges.html  the PB mark as a badge you share as a card, in eight tactical styles — tappable; Chevron is built
├── weight-chart.html  three ways to pick the weight chart's timeframe: chips, a detail screen, detail + weigh-ins — tappable; B is built
└── README.md
```

Open any of them in a browser. Nothing here is compiled, imported or read by the app.

## What `current.html` is for

**It tracks the built app rather than proposing one.** `current.html` is what
the SwiftUI in `Kaizen/` renders; when one changes, the other changes with it. A
mockup that has drifted from the screen it describes is worse than no mockup,
because it gets believed.

It was chosen from three full redesigns drawn against the old four-tab app — a
light paper *Ledger*, and a *One Screen Deep* with no tab bar at all. Both lost
and both were deleted; they are in this folder's history and in
[PR #27](https://github.com/MiroBeh/kaizen-app/pull/27) if the argument is ever
worth reopening.

## What `weight-entry.html` is for

**It proposes, and it is tappable.** Three replacements for the manual weigh-in
sheet, drawn against each other and wired up enough to use: *A — Keypad* (own
the keyboard, four taps), *B — Deltas* (say what changed from yesterday, two
taps) and *C — Two taps* (the kilo, then the tenth, and the tenth saves). A tap
counter sits under each phone, because taps-before-coffee is the thing being
compared.

None of them is a slider. The built sheet's slider asks for 0.1 kg out of a
30–250 kg track and arrives already holding yesterday's weight, which breaks
the rule below about numbers in inputs. **Nothing is decided yet** — the file
carries a recommendation (build C, keep A as its escape hatch) and the case
against B, and it stops tracking the app the moment one is built.

## The brand

`branding.html` is the other half: three directions and nine app icons, drawn
against each other to settle what goes on the home screen and what an App Store
page would argue, given that the name stays *Kaizen*. Arrow keys or the bar at
the bottom switch directions; `?variant=A|B|C` is shareable.

**Direction C — *Iron* — won**, with the icon settled as **C1 Plate** and the
store name as **Kaizen — Gym Logbook**. That icon is now real, in
`Kaizen/Assets.xcassets/AppIcon.appiconset/`, and the argument behind it — with
the store name — is in the root `README.md`.

**Unlike `current.html`, this file does not track the app.** It is a record of a
decision, dated by the commit
that made it: *Instrument* and *Increment* are kept in it as what was weighed
against C, and the two retired Iron candidates are marked as retired rather
than removed. Nothing in it will be brought back into line with a later
redesign — if the branding is reopened, it gets a new file and a new argument.

The brand holds to this folder's rules rather than bending them: `AccentColor`
is pure white because `HUD.accent` is, and the one direction that wanted a brand
colour of its own lost partly for wanting it.

## Picking an exercise

`exercise-picker.html` is the argument behind the picker. The old one was a flat
scroll of 70 entries in six Muscle Group sections with no search, and building a
six-exercise Routine meant walking it six times. The file draws six options at
device size — a search field, a *used before* block, a Muscle Group grid, a
multi-select tray, equipment and pattern chips, and duplicating a Routine so the
list never opens — and costs each one honestly.

**B + A + D won and are built**: a `USED BEFORE` block ranked by recency, a
search field matching on word starts, and a tray that stages several exercises
and adds them in one go. The tray is the Routine editor only — mid-Session the
picker still takes one exercise and closes, because that is the screen used with
a barbell waiting. *Used Before* is in `CONTEXT.md`, with the rule that keeps it
a reading rather than a recommendation.

Like `branding.html` and unlike `current.html`, **the file does not track the
app**: C, E and F are kept in it as what the three that shipped were weighed
against. The picker is not one of the four screens in `current.html`, so nothing
there had to move.

## What `ready-made-routines.html` is for

**It proposes, and it is tappable.** `+ NEW ROUTINE` opens a screen with
*Build one* on top and a list of named groups of **ready-made Routines** below it,
that ship in the bundle, read the way the exercise catalog is. A group opens
read-only, shows every Routine and its exercises, and one `ADD` copies them to
the end of Train as ordinary Routines. Nothing records where they came from.

It began as a settings screen with a routine-code field and was cut twice.
There is **no settings screen** — language needs no UI (iOS offers it per app
once a second localization ships) and units and version changed nothing; when a
real setting arrives, its gear goes on the Weight header. And there are **no
codes**: a code in front of shipped Routines protects nothing and hides them. A
code earns its place only for Routines the app doesn't ship, and would sit
beside this list.

## The rest clock

`rest-timer.html` is the argument behind **Rest** (see `CONTEXT.md`): a clock that
counts up from the latest tick and never tells you when to go. It draws A, a
header clock; B, a line in the open row; C, a strip docked above the tab bar;
and D, the combination that was built: B's place made as quiet as Last Time's
date, and A's lock screen, where the `REST` readout already was. Like
`exercise-picker.html`, **the file does not track the app**: A to C are kept as
what D was weighed against.

## The weight chart

`weight-chart.html` is the argument for letting you pick the trend's timeframe
(1M · 3M · 6M · 1Y · ALL). It draws A, chips under the existing sparkline; B, a
pushed **Weight Trend** screen you open by tapping the sparkline, with a tall
chart, a scale and a drag-to-read scrub; and C, B plus raw weigh-ins as dots.
In every variant the line stays the smoothed series and the three deltas stay
fixed. **B won and is built** as `WeightTrendView`: the 90-day sparkline on
the Weight tab is unchanged except that tapping it opens the trend. Like
`rest-timer.html`, the file does not track the app; A and C are kept as what B
was weighed against.

## The four screens (`current.html`)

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
  Digits are monospaced so a ticking number does not jitter. A label is three
  words or fewer with no full stop; anything that reads as a sentence is
  sentence case in the system font, and system menus are title case.
- **Text follows Dynamic Type, never below 11pt.** Each design size picks its
  nearest text style; readouts past 34pt use `@ScaledMetric`. The tab bar and
  the Live Activity stay at the default size.
- **Text is 4.5:1 or better.** `primary`, `secondary` and `tertiary` are the
  text greys; `placeholder` is never words. Increase Contrast lifts `tertiary`
  and `border`.
- **Corner brackets mean "you are here"** — the open row and the Session in
  progress — and nothing else. No scanlines.
  ([`hig-review.html`](hig-review.html) has the argument.)
- **44pt to hit**, whatever the size drawn.
- **Every colour and tracking value comes from `HUD`.** No screen hard-codes
  either, which is why a palette change is one file.

## What the screens may not do

These are design rules with decisions behind them, not preferences:

- **No number is ever placed in an input.** A field is empty until the user
  types in it. Screen 03's open row has two empty fields — not ghosted ones —
  because a Routine prescribes a count of sets and nothing else, and Last Time
  is shown above the input, read-only, never written into it.
- **Nothing says you fell short.** `1 / 3 SETS` stays in one tone whether you
  are ahead, level or behind. No deviation marker, no arrow, no second colour.
- **Nothing is added up.** No volume, no totals, no session duration on any
  history surface.
- **A Personal Best appears on an exercise's own history**, never on the history
  list — and mid-Session only *after* the set that beat it, as the chevron `PB`
  mark on that row, never before a set. ([`new-best.html`](new-best.html), A is
  built; [`badges.html`](badges.html), Chevron is built and the mark shares as a
  card from Session detail.)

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
