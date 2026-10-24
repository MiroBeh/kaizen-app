# 4. The brand is a plate and a logbook

Status: Accepted, 2026-10-24
Prototype: three directions and nine icons —
[`design/branding.html`](../../design/branding.html), opened in a browser
Design: [the look the app already holds to](../../design/README.md)

## Context

The app had no icon. `ASSETCATALOG_COMPILER_APPICON_NAME` has pointed at
`AppIcon` since the project was created, and there was no asset catalog for it
to find — every build so far has shipped the grey placeholder.

The name is not in question: it stays **Kaizen**. What was open is everything
around it — what goes on the home screen, what an App Store page would argue,
and whether the brand is allowed a colour that
[the app itself forbids](../../design/README.md), where no hue carries meaning
anywhere and a weight going down is a `▼` rather than a green number.

Three directions were drawn against each other, each with three icon
candidates, and each rasterised at a true 29 pt and 60 pt before anything was
claimed about it:

| | Direction | The argument it makes |
|---|---|---|
| A | **Instrument** | The app with nothing added. Monochrome out to the store page, sold on refusal — no coach, no streaks, no notifications, no account. |
| B | **Increment** | Trades on what the word means: one small improvement, repeated. Chalk and ink, with one signal colour. |
| C | **Iron** | Sells against the shelf. Everything competing for the download is a programme; this one is a notebook. |

## Decision

**Direction C, with candidate C1 — a plate.** A bumper plate seen head-on: one
white ring, one white hub, on `#0A0A0B`. It ships as a single 1024 × 1024
icon in `Kaizen/Assets.xcassets/AppIcon.appiconset/`, flattened with no alpha
channel, picked up automatically because `Kaizen/` is a
`fileSystemSynchronizedGroup`.

**The store name is "Kaizen — Gym Logbook", not "Barbell Logbook".** The
listing copy:

| Field | Value | Count |
|---|---|---|
| App name | `Kaizen — Gym Logbook` | 20 / 30 |
| Subtitle | `Write the set. Nothing else.` | 28 / 30 |
| Promotional text | `A notebook for the gym, not a program. Routines say how many sets; you type reps and weight. Your weight goes in too. Nothing is added up, nothing says you fell short.` | 167 / 170 |
| Keywords | `gym log,logbook,workout log,lifting,strength,sets,reps,body weight,notebook,offline,barbell` | 91 / 100 |
| Category | Health & Fitness | — |

**The brand gets no colour the app does not have.** `AccentColor` is pure
white, which is `HUD.accent` and nothing new. Direction B would have introduced
a signal orange for the icon and the store page only, never entering the app —
a defensible rule, and one more rule than a two-feature app needs.

**Store screenshots are the real screens.** Not mockups, not a phone in a hand,
and never a rising line: the app totals nothing and scores nothing, so a chart
promising progression would be selling something that isn't in there
([ADR 0002](0002-logging-is-ticking-off-the-sets-you-planned.md),
[ADR 0003](0003-logged-history-is-never-reachable-by-a-delete.md)).

## Why

**A plate is the one object that reads as *gym* without belonging to any one
lift.** That is also why it survived the name widening and the other two Iron
candidates did not: knurling is a barbell and nothing else, and a loaded bar
names one piece of equipment. The plate is two shapes, so it holds at 29 pt —
checked, not assumed — and it is the only candidate here that nobody needs the
wordmark to decode.

**Gym rather than barbell, because the name has to cover both halves.** A
logbook for the bar argues away the `WEIGHT` tab, which is half of what the app
records and the half with the sparkline in it
([ADR 0001](0001-the-mvp-is-body-weight-and-the-lifts.md)). The icon is still
iron and the copy is still a notebook; only the scope of the noun changed.

**Iron beats Instrument on the home screen.** Direction A was the most honest
of the three — the app with nothing added — and its icon was the weakest thing
about it: `#0C0C0D` with a thin white mark holds its *shape* down to 29 pt but
has no presence, and on a dark wallpaper next to four other dark icons it is
the one the eye skips.

**Iron beats Increment on truthfulness.** B was the strongest brand and the
loudest icon, and its tagline — "one more than last time" — promises
progression this app refuses to compute. The copy could have been disciplined
enough to keep the improving on the user's side of the sentence. The icon could
not: a tally is fine, but the staircase candidate reads as a progress chart,
and the app draws no such line.

## The name check

Run 24 October 2026, by search. **Not a clearance** — a solicitor should look
before anything is filed.

**The registers are not the problem.** Nobody holds KAIZEN for fitness
software. The live class-9 marks are for different goods: factory-automation
software (Laplace Robotics, filed 8 October 2025), drones (Kaizen Holdings),
and gambling and betting software (KAIZEN GAMING, EUTM 018274096, registered).
Others sit well outside — kitchen appliances, toys, consulting, wellness. A
dictionary word spread this thin across sectors is weak to own and hard to be
stopped from using descriptively. Risk: low to moderate.

**The App Store shelf is the problem.** At least five live Kaizen apps in
fitness, and one of them is a near-identical twin:

| Listing | What it is |
|---|---|
| **Kaizen: Workout App** | **The collision.** Routines, an exercise database with custom exercises, personal records, rest timers, export/import — and "all data is stored locally on your device with no accounts, no cloud sync, and no data collection". Free with IAP. |
| Kaizen Fitness App | Coach-led programmes, nutrition and habits, message your coach |
| Kaizen: Running & Gym Planner | Personalised plans for mass or a marathon |
| Kaizen Performance | — |
| kaizen \| Adaptive Run Training | Load-based run training, Strava/Garmin/Health |

"Kaizen: Workout App" is not just the same name in the same category, it is
**the same pitch**: local-only, no account, no collection. Someone searching
"kaizen" will not find this app; they will find that one.

**What that changes.** Nothing legal, and nothing about the icon — if anything
it argues for C1. The qualifier in the store name is doing real work, and the
icon is doing more work than planned, because the *name* will not separate
these two apps and a distinctive mark is the only thing that will.

## Consequences

**The placeholder is gone.** Every build from here carries the plate, on the
phone and in the simulator.

**One icon, all appearances.** No dark or tinted variants are declared. iOS
will tint the single icon itself, and the artwork is already near-black with
white, so the result is close to the dark variant that would have been drawn.
A real tinted variant is a follow-up, not a gap.

**The store copy is written but not entered.** The table above is what goes
into App Store Connect; nothing has been submitted, and there is no App Store
Connect record yet.

**The name is now the weakest part of the brand, and it is staying.** That is a
decision, not an oversight: the name was fixed before any of this was drawn. If
discoverability ever starts to matter more than the word does, the thing to
reconsider is the name — not the icon, and not the positioning, both of which
survive a rename intact.

**`design/branding.html` lives in `design/`, beside `current.html`.** This
reverses what this ADR said when it was accepted, which was that the three
directions would stay on `prototype/branding` as a branch, the way the losing
redesigns stayed on theirs
([PR #27](https://github.com/MiroBeh/kaizen-app/pull/27)). The reason for the
change: a branch is the right home for a mockup that *lost*, and the wrong one
for the argument behind something the app now ships. The icon is in the bundle;
the reasoning should be a file away from it, not a branch away.

It comes with the caveat `current.html` does not need — **it does not track the
app**, and nothing will drag it back into line with a later redesign. See
[`design/README.md`](../../design/README.md).

## Rejected

**Direction A, Instrument.** The best argument and the worst icon. Its whole
case — the app with nothing added — is already made by the app, and it needed
the home screen to make it where the home screen is exactly where near-black
with a thin white mark has no presence.

**Direction B, Increment.** The strongest brand of the three, rejected for
promising what the app will not do. Kept in the prototype because if this app
ever did compute a trend to beat, B is the brand it would want, and the
argument should be reopened with that change rather than rebuilt from nothing.

**C2 Knurl and C3 Loaded.** Both survived the 29 pt check — the knurl's coarse
pitch holds as a lattice rather than collapsing into moiré — and both died on
the name. Each names one piece of equipment, which is what the brief stopped
being the moment "barbell" became "gym".

**"Kaizen — Barbell Logbook".** Sharper, better targeted, and it argues away
the `WEIGHT` tab. Widening to "Gym Logbook" buys a milder objection in its
place: broader is blander in search, and it stands against more listings.

**A brand colour that never enters the app.** Direction B's signal orange was
drawn with exactly that rule, and the rule holds. It is still a second palette
to keep honest, maintained for the benefit of an icon and a store page, in an
app whose entire look is one file.

**Dark and tinted icon variants, now.** Three pieces of artwork to maintain
before the first build has a single user, for an icon that is already
near-black on white.
