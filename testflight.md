# TestFlight

Copy-paste inputs for App Store Connect. Each code block is one field.

## Build

| Field | Value |
|---|---|
| Version (`MARKETING_VERSION`) | `0.3.0` |
| Build (`CURRENT_PROJECT_VERSION`) | `1` (may restart at 1 for a new version; raise by 1 for every upload within it) |
| Bundle ID | `com.miro.kaizen` (widget: `com.miro.kaizen.widgets`) |
| Minimum iOS | 18.0 |

## App record (App Store Connect → My Apps → +)

Name (must be unique on the App Store, max 30 chars; "Kaizen" is taken). The home-screen name stays "Kaizen" (`CFBundleDisplayName`).
```
Kaizen – Progression Tracker
```
Fallbacks if taken: `Kaizen Lift Log` · `Kaizen: Weight & Lifts` · `Kaizen Training Log`

Subtitle
```
Gym progression tracker
```

Primary language: English (U.S.) · Category: Health & Fitness · SKU:
```
kaizen-ios
```

## Test Information (TestFlight → Test Information)

Beta App Description
```
Kaizen is a minimal tracker for two things: your body weight and the weights you lift.

WEIGHT – log weigh-ins by hand and see a 7-day average, weekly and monthly change, and a 90-day trend.
TRAIN – build routines or add ready-made ones, log each set as reps and kilograms, and see what you lifted last time, your personal bests and your history per exercise.

Available in English and German.

All data stays on your device. No account, no sign-in, no permissions.
```

Feedback Email
```
miro.behninger@gmail.com
```

Privacy Policy URL (required for external testing; public gist of the text below):
```
https://gist.github.com/MiroBeh/7438308587bd84b9887688840b74cd96
```

Marketing URL: leave empty.

## What to Test (per build)

```
Kaizen 0.3.0 – A better Session, and easier to read.

New in this build:
• Rest clock: after you tick a set, the open row and the lock screen count up quietly from that tick. No countdown, no alarm.
• Skip a set: SKIP next to the tick, or the − on the last planned row, drops a set for this Session only. Your routine keeps its number. A short UNDO bar covers a mis-tap.
• Personal Bests: a set that beats your best gets a ▲ PB mark as you tick it, with a haptic.
• Easier to read: text follows your iPhone's text size, greys have more contrast, buttons are bigger, and swipe back works on every screen.

Please test:
• A full Session: tick sets, watch the rest clock in the app and on the lock screen, skip a set, then undo it
• Beat a previous weight and check the ▲ PB appears on the right set
• Set a larger text size (Settings → Display & Brightness → Text Size, or Accessibility → Larger Text) and report anything cut off or overlapping
• If you used 0.2.0: update over it and check that all your weigh-ins, routines and sessions are still there

Missing something? Send it as feedback (take a screenshot in the TestFlight app, or reply by email).

Note: your data is stored only on this device. Deleting the app deletes your data.
```

## Beta App Review Information

Sign-in required: **No**

Notes
```
No account or login. All data is stored locally on the device. Open the app, add a weigh-in on the WEIGHT tab, or start a session on the TRAIN tab.
```

Contact: Miro Behninger · miro.behninger@gmail.com · phone: _fill in_

## Export compliance (asked on every build)

"Does your app use encryption?" → **None of the algorithms mentioned above** (the app uses no encryption).

To stop being asked, add `ITSAppUsesNonExemptEncryption = NO` to the app's Info.plist settings.

## App Privacy (App Store Connect → App → App Privacy)

Data collection → **No, we do not collect data from this app.** Publish it.

## Privacy policy (host this text, use its URL above)

```
Kaizen – Privacy Policy

Kaizen does not collect, store or share any personal data.

Everything you enter (weigh-ins, routines, workouts) is stored only on your device. The app has no account, no servers, no analytics and no tracking, and it does not send data anywhere.

Deleting the app deletes all of its data.

Questions: miro.behninger@gmail.com
```

## External testing via public link

1. TestFlight → **External Testing → +** → group name:
   ```
   Friends
   ```
2. Fill in **Test Information** (above) and **Beta App Review Information**, including the phone number.
3. In the group → **Builds → +** → choose the build → paste **What to Test** → **Submit for Review**.
   The first build of a version goes through Beta App Review (usually under a day). Later builds of the same version are often approved straight away.
4. Once approved: group → **Public Link → Enable Public Link**. Optionally set a tester limit (for example 20).
5. Send the link to friends with this message:

```
Hey! I built a small iPhone app for tracking body weight and gym progress – Kaizen. It is an early MVP, so it only covers the basics and I mainly want to know if the tracking works for you.

1. Install "TestFlight" from the App Store
2. Open this link on your iPhone: <PUBLIC LINK>
3. Tap Install

Your data stays on your phone. If something breaks or you are missing a feature, take a screenshot in the app and send it as feedback through TestFlight, or just message me.
```

Notes:
- A build expires after 90 days; upload a new one before then.
- Every new upload needs a higher build number; a new version (like 0.3.0) goes through Beta App Review again.
