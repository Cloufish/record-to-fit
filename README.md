# record-to-fit

A personal, offline-first Android workout tracker. It has an exercise library
(free-exercise-db), routines, a workout logger with a rest-timer alarm, muscle
balance, body measurements, progress photos, a workout calendar with streaks,
and motivational reminders. All data stays on the phone.

## Build the APK

```
flutter build apk --release
```

The result is `build/app/outputs/flutter-apk/app-release.apk` (about 110 MB).

## Install on the phone

Option A, copy the file:
1. Copy `app-release.apk` to the phone (USB cable, cloud drive, etc.).
2. Open it from the Files app. When asked, allow "Install unknown apps" for
   that app, then tap Install.

Option B, over USB:
1. On the phone enable Developer options and USB debugging.
2. Connect the cable and run `adb install -r build/app/outputs/flutter-apk/app-release.apk`.

Installing a newer build over the old one (`-r`, or just opening the new APK)
keeps your data, as long as it is signed with the same key (see below).

## Back up the signing key (important)

Releases are signed with `android/app/upload-keystore.jks`, configured by
`android/key.properties`. Both files are git-ignored. **Copy them somewhere
safe outside this repo (cloud drive, USB stick, password manager).** If they
are lost, you can no longer build updates that install over the existing app;
you would have to uninstall it first, which **deletes all your data**.
(Use the in-app backup export before any such step.)

## First-run setup on the phone

The first time you start a workout, the app shows a permissions checklist:
- Allow notifications.
- Allow exact alarms (needed for the rest alarm and reminders).
- Set battery usage to "Unrestricted".

On OPPO / ColorOS also go to Settings -> Apps -> Record to Fit -> Battery and
allow background activity / auto-launch, otherwise reminders may not arrive.

To see the big rest/workout timer on the lock screen, set Settings -> Notifications
-> Lock screen notifications to show the full content (on ColorOS also check
Settings -> Apps -> Record to Fit -> Notifications -> Lock screen).

The rest-end alarm is scheduled as an alarm clock so it fires on time even in
Doze; an alarm-clock icon shows in the status bar while a rest is running.
Whenever the phone is unlocked, including with the app in the background (for
example in YouTube), the rest end also vibrates and plays
a short alarm sound. Do not tap the alarm-clock icon or the "next alarm" chip
during a rest: that shows "Rest over" early (a plugin limitation).

## Update the exercise library

```
dart run tool/fetch_exercises.dart
```

This re-downloads the exercise data and rewrites `exercises.json`. Images that
are already in `assets/exercises/img` are kept, not re-downloaded; delete
`assets/exercises/img` first if you want fresh images. Check the printed
`failed:` count at the end: anything above 0 means some images did not download
and you should re-run. If the output adds new asset folders, make sure they are
listed under `flutter: assets:` in `pubspec.yaml`, then rebuild the APK.

## Acceptance testing

See `docs/device-acceptance-checklist.md` for the on-device checklist.

## Developer notes: SQLite / database

The database uses `drift` with `NativeDatabase`. The `sqlite3` package (3.x)
loads native SQLite through build hooks, so no extra library is needed;
`sqlite3_flutter_libs` is intentionally not a dependency. In-memory tests
(`AppDatabase.forTesting()`) run with plain `flutter test`. After editing tables
in `lib/data/db.dart`, run
`dart run build_runner build --delete-conflicting-outputs` (`db.g.dart` is committed).
