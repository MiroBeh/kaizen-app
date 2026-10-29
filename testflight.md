# TestFlight

Copy-paste inputs for App Store Connect. Each code block is one field.

## Build

| Field | Value |
|---|---|
| Version (`MARKETING_VERSION`) | `0.2.0` |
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
Kaizen 0.2.0 – German, and ready-made routines.

New in this build:
• The app is now available in German and English. It follows your iPhone's language; you can change it per app in Settings → Apps → Kaizen → Language.
• Exercise names from the catalog appear in German too.
• + NEW ROUTINE now offers ready-made routines: Push / Pull / Legs. Preview a group and add its routines with one tap.

Please test:
• Switch the language and check that every screen reads right – report any text that is still in the wrong language, cut off, or sounds odd
• Adding a ready-made group, then editing and training its routines
• If you used 0.1.0: update over it and check that all your weigh-ins, routines and sessions are still there
• Everything from before: weigh-ins, logging sets, "last time", personal bests and the Live Activity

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
- Every new upload needs a higher build number; a new version (like 0.2.0) goes through Beta App Review again.
