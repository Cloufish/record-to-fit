# record-to-fit — Design

Date: 2026-11-22
Status: approved by owner (2026-11-22)

## Intent and the why

A personal strength-training app for the owner's own Android phone. The owner
wants a workout log and exercise library **without any subscription** — the
existing apps (Strong, Hevy, JEFIT…) paywall features behind monthly fees. The
app is for the owner only; it will never be published to an app store.

Success: the owner can plan routines, run a workout with a rest timer while
logging sets, browse a pictured exercise library for gym and home, and track
body progress with photos and measurements — all on the phone, free, forever.

## Goals

1. **Exercise library** — weightlifting exercises for gym and home, each with
   pictures, muscles worked and equipment needed. Filterable by muscle,
   equipment (e.g. "body only + dumbbells" for home) and name search.
2. **Routine builder** — build named routines (e.g. "Push Day") from library
   exercises; per exercise: target sets, target reps, target weight
   (optional), rest duration.
3. **Undertraining insight, two views** (owner asked for both):
   - *Planned* — on the routine builder: weekly sets per muscle across all
     routines.
   - *Actual* — on a stats screen: sets per muscle actually logged in the last
     7 days.
4. **Workout mode** — start a routine, step through its exercises/sets, mark a
   set done, a rest timer starts; during the rest the owner records the set
   just finished (weight × reps). Shows what was lifted last time.
5. **Progress photos** — take with camera or pick from gallery; dated; each
   tagged **front / side / back** (owner confirmed); side-by-side comparison
   of two dates, matched by pose.
6. **Body measurements** — body weight plus a default list (waist, chest,
   hips, arms, thighs), editable (add/remove items); chart over time per item.
7. **Backup** — export everything (data + photos) to a single file and import
   it back, so a lost/changed phone does not lose history.

## Non-goals

- Publishing to Google Play / App Store, store listing, privacy policy.
- Accounts, login, cloud sync, servers of any kind.
- Social features, sharing, AI coaching, nutrition tracking.
- iPhone support (Flutter keeps the door open, but not built or tested).
- Cardio/GPS tracking.
- Importing history from other apps (owner has none to bring).
- Supersets / circuits (owner doesn't train that way); workout mode steps
  through exercises one at a time.

## Anti-goals (failure even if it "works")

- Anything that costs money to run or requires a recurring payment/account.
- Logging a set mid-workout taking more than a tap or two when repeating last
  time's numbers.
- Rest timer that silently fails when the screen is locked or the app is in
  the background.
- Progress photos leaking into the phone's public gallery.
- Data loss on app update.

## Constraints

- Android only, installed directly as an APK (sideloaded), no store.
- Target device: **OPPO Reno15 FS 5G, ColorOS 16, Android 16**. ColorOS is
  known for aggressive background killing, so the rest timer must be tested
  on this phone with the screen locked. Target SDK = Android 16; minimum SDK
  is the builder's call (no other device needs supporting).
- Fully offline after install; all data stored on the device.
- Owner's PC (Windows 11) currently has no mobile toolchain; Flutter SDK +
  Android Studio / Android SDK must be installed once.
- Exercise images: owner-only use, so licensing is not a blocker, but the
  chosen source is public domain anyway.

## Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| **Flutter** | Native Android app, reliable background timer notifications, camera, local DB, hot reload; could target iPhone later. ~5–10 GB one-time toolchain. | **Chosen by owner** |
| Kotlin + Jetpack Compose | Most native, smallest APK; same toolchain cost; Android-only; slower UI iteration. | Not chosen |
| React Native + Expo | Only Node locally; builds in Expo's cloud — code uploaded, free account, build queues. | Not chosen |
| Home-screen web app (PWA) | No toolchain, but Android throttles background pages so the locked-screen rest alarm is unreliable, and browser storage can be evicted (photo loss). | Ruled out |

## Decided parts of the how

**Platform:** Flutter (Dart), Android target, built and installed as an APK.

**Exercise data:** [free-exercise-db](https://github.com/yuhonas/free-exercise-db)
(public domain / Unlicense, ~800 exercises). Each entry has name, two images
(start/end position), `primaryMuscles`, `secondaryMuscles`, `equipment`,
`category`, `level`, `instructions`. Bundled into the APK at build time so
the library works offline (~100 MB APK accepted for this).

**Workout screen** (as agreed with owner):

```
Bench Press — set 2 of 4
Last time: 80 kg × 8, 80 × 8, 80 × 7

        REST  1:24  ⏸ +30s

Set 1 done:  [ 80 kg ] × [ 8 ]  ✓
Next: 80 kg × 8
```

- Tapping "set done" starts the exercise's rest timer.
- Weight/reps prefilled (last time's value for that set, else the routine
  target), so usually it is just a confirm.
- Rest end: vibration + notification, including when the screen is locked.

**Routine builder** (as agreed):

```
Push Day                                ✎
Bench Press        4 sets × 8   · rest 2:00
Overhead Press     3 sets × 10  · rest 1:30
Tricep Pushdown    3 sets × 12  · rest 1:00
+ Add exercise

Muscles per week (all routines)
Chest       ████████████  12 sets ✓
Back        ██            2 sets  ⚠ low
Hamstrings  ░             0 sets  ⚠ missing
```

**Undertraining rule:** count sets per muscle per week, using the exercise
data's muscle tags — primary muscle = 1 set, secondary muscle = 0.5 set.
Flag a muscle below a threshold, default **10 sets/week**, editable in
settings. Muscle list = the 17 muscles used by free-exercise-db.
- Planned view: sum over all routines' target sets. Assumption: each routine
  is done once per week, unless the routine has a "times per week" value
  (default 1) — see builder calls below.
- Actual view: sum over completed sets logged in the last 7 days.

**Progress photos:** stored in the app's private storage (not the public
gallery / MediaStore). Fields: date, pose (front/side/back), optional note.
Comparison view picks two dates and shows same-pose photos side by side.

## Calls made by me (owner can override)

- Units: **kg** by default, kg/lb setting in options.
- Workout history list (past sessions, viewable and editable afterwards).
- Per-exercise progress: chart of best set (heaviest weight; also estimated
  1-rep max) over time on the exercise detail screen.
- Owner can add **custom exercises** (name, muscles, equipment, optional own
  photo) for anything missing from the library.
- Routines can be edited at any time; past logged workouts keep what was
  actually done, not the routine's current version.
- During a workout the owner can skip exercises, add an extra set, or add an
  exercise not in the routine.
- An **empty workout** (no routine, pick exercises as you go) is also allowed.
- Routine has an optional "times per week" field (default 1) used by the
  planned-volume view.
- Backup format: one `.zip` containing a JSON export of the database plus the
  photo files; shared via Android's share sheet / saved to Downloads; import
  replaces current data after confirmation.
- UI language: English. Light and dark theme follow the system setting.
- Exercise library shows all free-exercise-db categories, with a default
  filter to strength-type categories (strength, powerlifting, olympic
  weightlifting, strongman, plyometrics); stretching/cardio available via
  filter.

- **Set types** (per exercise, defaulted from the library data, changeable):
  weight × reps; bodyweight reps with optional added weight (e.g. pull-up
  +10 kg); assisted (assistance weight, e.g. assisted pull-up machine); timed
  hold (seconds, e.g. plank). "Last time", prefill and progress charts use the
  fields of that type (best reps for bodyweight, longest hold for timed;
  1-rep max only for weighted types). Built into the data model from day one.
- **Warm-up sets:** a set can be marked warm-up; warm-ups are excluded from
  muscle counts, best-set charts and "last time" working values.
- **Muscle groups in the undertraining views:** the 17 library muscles are
  rolled up into display groups — Chest; Back (lats, middle back, traps, lower
  back); Shoulders; Biceps; Triceps; Forearms; Core (abdominals); Quads;
  Hamstrings; Glutes; Calves; Hips (abductors, adductors); Neck. Threshold is
  per group (default 10 sets/week for the big groups, warnings off by default
  for Forearms, Hips and Neck), editable in settings. Counting per group, per
  set: 1 if any of the exercise's primary muscles is in the group, else 0.5 if
  any secondary muscle is, else 0 (so one set never counts more than once
  toward the same group).
- **Rest timer reliability:** while a workout is running, a foreground
  service with an ongoing notification keeps the timer alive; rest end uses
  an exact alarm with sound + vibration on an alarm-category channel. On
  first workout the app checks notification permission, exact-alarm
  permission and battery-optimisation exemption and walks the owner through
  granting them — on ColorOS this includes the "Allow background activity" /
  auto-launch settings for the app. It does not override Do Not Disturb.

## Left to the builder

- Flutter state management, database library (e.g. drift/sqflite/isar),
  notification and timer packages, chart library.
- Exact screen layouts and navigation beyond the sketches above; a bottom
  navigation with Workout / Routines / Library / Progress / Settings is a
  reasonable starting point.
- Image compression of bundled exercise photos to keep the APK reasonable.
- Toolchain setup steps on Windows and how the APK is installed (USB/adb or
  copying the file to the phone).
- Test strategy.
