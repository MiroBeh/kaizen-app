# Kaizen – Progression Tracker

## Vision
A personal iOS app that shows my fitness plan and body progress at a glance. The look is a lean, tactical dark HUD — monochrome black and grey, monospaced uppercase readouts — without any game mechanics. No XP, ranks, or achievements in the MVP; the styling is purely visual.

## Platform & Tech Stack
- **Platform:** Native iOS (iPhone)
- **UI:** SwiftUI
- **Health data:** HealthKit (read-only access to body weight)
- **Persistence:** SwiftData, stored on the device only
- **Photos:** Stored in the app's own sandbox, not in the system photo library
- **Backend / sync:** None in the MVP (iCloud or a backend is a later option)

## MVP Features

### 1. Stats (Overview)
Shows my **planned values for a normal week**. These are targets I set manually, not logged actuals.

| Stat | Type | Unit |
|---|---|---|
| Calories | daily target | kcal |
| Protein | daily target | g |
| Fat | daily target | g |
| Carbs | daily target | g |
| Steps | daily target | steps |
| Cardio | weekly plan | minutes / sessions |

**Body weight trend**, shown as three change indicators:
- Change over the **last week**
- Change over the **week before**
- Change over the **last month**

> Proposal: calculate changes from 7-day average weights rather than single weigh-ins, since daily weight fluctuates a lot.

### 2. Plan (Edit Targets)
- Form for changing all planned values (kcal, macros, steps, cardio)
- Changes take effect right away on the Stats overview
- Optional: keep a history of plan changes (e.g. "cut phase started on …")

### 3. Apple Health Weight Import
- Ask for HealthKit permission for `bodyMass` (read only)
- Import historical weight entries on first launch
- Sync new entries when the app opens
- Fallback: add weight entries manually

### 4. Progress (Photo Check-ins & Compare)
- Add a check-in: take a photo with the camera or pick one from the library
- Each check-in stores the date, one or more photos (e.g. front / side / back), and optionally the weight at that time (taken from Health data)
- Timeline / gallery of all check-ins
- **Compare:** side-by-side view of two check-ins you pick (e.g. today vs. 3 months ago), showing both dates and the weight difference

## Visual Design: Monochrome Dark HUD
- **Colors:** Black-grey monochrome palette — near-black backgrounds (`#0C0C0D`, `#111113`, `#161618`), dark grey panels (`#1D1E21`, `#26272A`, `#2C2D30`), mid grey for borders and secondary text (`#4A4C51`, `#909297`), light grey / white for primary text (`#E6E6E8`, `#FFFFFF`). No colored accents.
- **Typography:** Monospaced, uppercase labels (e.g. `PROTEIN // 180G`)
- **UI elements:**
  - Stats as HUD-style bars and counter readouts
  - Weight trend shown with ▲ ▼ arrows and typographic emphasis rather than color
  - Corner brackets, thin grid lines, subtle scanline texture
- **Motion:** Short "boot-up" animation when Stats loads, tick-up animation on numbers

## Screen Structure
The app uses a three-tab bottom navigation:
1. **Stats** (overview): planned stats and weight trend
2. **Plan** (edit): change planned values
3. **Progress** (photos): check-in gallery and side-by-side compare

## Out of Scope (MVP)
- Logging actual daily intake, steps or cardio against the plan
- Game mechanics (XP, ranks, achievements)
- Cloud sync / backend
- Apple Watch app / widgets

## Possible Future Extensions
- Log actual values against targets (plan vs. actual completion percentage)
- Read steps and workouts from HealthKit automatically
- iCloud sync and backup for data and photos
- Swipe slider or ghost overlay for photo comparison
- Game mechanics: ranks, streaks, achievements
- Home screen widget showing the weight trend

## Open Questions
- Units: kg only, or kg/lb switchable?
- Weight trend: 7-day averages or raw values (see proposal above)?
- Photo check-ins: fixed poses (front/side/back) or free-form?
- Reminder notification for regular check-ins (e.g. weekly)?
