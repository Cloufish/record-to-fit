<img src="docs/images/banner.png" alt="Record to Fit: a strength log that stays on your phone" width="100%">

[![CI](https://github.com/Cloufish/record-to-fit/actions/workflows/ci.yml/badge.svg)](https://github.com/Cloufish/record-to-fit/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/Cloufish/record-to-fit?color=00443E)](https://github.com/Cloufish/record-to-fit/releases/latest)
![Android 8.0 or newer](https://img.shields.io/badge/Android-8.0%2B-00443E)

Record to Fit is an Android app for planning, logging and reviewing strength
training. It has no account, no ads and no server: workouts, measurements and
photos live in a database on your phone, and logging works in airplane mode.

**[Download the APK](https://github.com/Cloufish/record-to-fit/releases/latest)**,
follow [Install](#install), and see the **[guide](docs/guide/README.md)** for every
feature and setting.

<p align="center">
  <img src="docs/images/screen-today.png" width="24%" alt="Workout tab: today's Pull day with a Start button, a 40-workout streak and a colour-coded training calendar">
  <img src="docs/images/screen-workout.png" width="24%" alt="Logging a barbell row: 80 kg for 8 reps, plates per side, effort rating and a large Done button">
  <img src="docs/images/screen-rest.png" width="24%" alt="Rest timer in dark mode counting down from two minutes, with pause, plus 30 seconds and skip">
  <img src="docs/images/screen-overview.png" width="24%" alt="Overview: a consistency heatmap and weekly training volume">
</p>

## What it does

### In the gym

- **One tap per set.** Weight and reps are filled in from last time. If you hit
  your target, the app suggests a small step up.
- **Plates worked out for you.** It shows what to load per side, using the bars
  and plates you own.
- **A rest timer you can trust.** The alarm goes off on time with the screen
  off, and the countdown shows on the lock screen. Each exercise can have its
  own rest.
- **Timed sets run themselves.** Planks and stretches count down, get saved and
  start their rest without a tap.
- **Hands busy?** Log sets from a small Bluetooth gamepad, or pin the phone to
  the app so nothing else opens mid-set.
- **Nothing gets lost.** Every set is saved as you log it. If the app closes, it
  offers to resume the workout.

### Between workouts

- **Routines and a weekly plan,** with reminders on planned days. A missed
  workout can move itself to the next free day.
- **Streaks that respect rest days.** They count planned workouts, not
  calendar days.
- **Recovery.** See which muscles are still tired, and get a warning when
  today's routine hits them.
- **Exercise library.** Search 876 exercises by muscle and equipment, each with a
  moving drawing, or add your own.

### Over the months

- **Records and charts** for every exercise: heaviest weight, estimated one-rep
  max, best set and more.
- **Volume per muscle,** to spot what you undertrain.
- **Body measurements and progress photos,** with side-by-side comparison. The
  photos stay out of your gallery.

<p align="center">
  <img src="docs/images/screen-exercise.png" width="24%" alt="Barbell squat: heaviest weight rising from 100 to 122.5 kg over three months, with the list of records">
  <img src="docs/images/screen-muscles.png" width="24%" alt="Training volume and sets for each muscle over the last four weeks, in dark mode">
  <img src="docs/images/screen-progress.png" width="24%" alt="Progress tab: this week compared with last week, and recent records">
</p>

<p align="center"><sub>Screenshots use made-up data.</sub></p>

## Your data

Everything stays on the phone unless you send it somewhere:

- **Backup:** export a zip of all data and photos, or let the app save one every
  week to a folder you choose, such as a synced cloud folder.
- **Claude:** export your training as YAML to have it analysed, and import the
  routines Claude writes. The app copies the instructions Claude needs. See an
  [example routine file](docs/examples/claude-routines-home-gym.yaml).
- **Webhook:** send each finished workout as JSON to n8n or any URL, and show
  the reply in the app. It is off by default. See [the webhook guide](docs/webhook.md).

## Install

You need Android 8.0 or newer.

1. Open the [latest release](https://github.com/Cloufish/record-to-fit/releases/latest)
   on your phone and download the `.apk` file.
2. Open the file. If Android asks, allow installing unknown apps, then tap
   **Install**.
3. Start a workout and grant the permissions on the checklist. The rest alarm
   needs them to ring on time.

To update, install the newer APK over the old one; your data is kept. If alarms
arrive late, or you use an OPPO phone, see [phone setup](docs/phone-setup.md).

## Build it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 and the
Android SDK.

```sh
git clone https://github.com/Cloufish/record-to-fit.git
cd record-to-fit
flutter pub get
flutter test
```

Building an APK also needs a signing key, which is not in the repository. The
[development guide](docs/development.md) shows how to create one.

The app is written in Flutter, with [Riverpod](https://riverpod.dev) for state
and [drift](https://drift.simonbinder.eu) (SQLite) for storage.

| Folder | Contents |
|---|---|
| `lib/domain` | Training logic in plain Dart: records, volume, recovery, streaks, plates |
| `lib/data` | Database, repositories, backup, import and export |
| `lib/ui` | Screens, one folder per tab |
| `lib/platform` | Alarms, notifications and the workout lock |
| `test` | Unit and widget tests, laid out like `lib` |

More docs: [user guide](docs/guide/README.md), [development](docs/development.md), [CI and releases](docs/ci.md),
[phone setup](docs/phone-setup.md), [webhook](docs/webhook.md),
[privacy policy](docs/privacy-policy.md) and the
[device test checklist](docs/device-acceptance-checklist.md).

## Credits

- Exercise data: [free-exercise-db](https://github.com/yuhonas/free-exercise-db)
- Exercise drawings: [Everkinetic](https://github.com/everkinetic/data) and
  [Workout Guide](https://github.com/bryllim/workout-guide) by Bryl Lim, both
  under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) and
  changed for this app. The rest were drawn for this app.
  [Details](assets/exercises/drawings/LICENSE.md)
- Typeface: [Archivo](https://github.com/Omnibus-Type/Archivo), under the
  [SIL Open Font License](assets/fonts/OFL-Archivo.txt)
