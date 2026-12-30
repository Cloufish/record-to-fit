# Development

## Signing key

Every build, debug included, is signed with the key described in
`android/key.properties`. That file and the keystore are git-ignored, so a fresh
clone needs its own:

```sh
keytool -genkeypair -v -keystore android/app/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties`:

```properties
storeFile=upload-keystore.jks
storePassword=<the password you chose>
keyPassword=<the password you chose>
keyAlias=upload
```

**Keep a copy of both files outside the repository.** Android only installs an
update signed with the same key. If the key is lost, the app has to be
uninstalled first, which deletes all its data, so export a backup before that.

## Build and install

```sh
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

`-r` installs over the existing app and keeps its data. Local builds have
version code 1, so Android refuses to install them over an APK from GitHub.
[CI and releases](ci.md) explains the version codes.

## Tests

```sh
flutter analyze
flutter test
```

The [device acceptance checklist](device-acceptance-checklist.md) covers what
only a real phone can show, such as alarms with the screen off.

## Database

The database uses `drift` with `NativeDatabase`. The `sqlite3` package (3.x)
loads native SQLite through build hooks, so `sqlite3_flutter_libs` is
intentionally not a dependency, and in-memory tests (`AppDatabase.forTesting()`)
run with plain `flutter test`.

After editing tables in `lib/data/db.dart`, regenerate `db.g.dart`, which is
committed:

```sh
dart run build_runner build --delete-conflicting-outputs
```

## Exercise library

```sh
dart run tool/fetch_exercises.dart
```

This downloads the exercise data again and rewrites `exercises.json`.

The dataset also has photos, but do not add them. Their
[original collector](https://github.com/wrkout/exercises.json/blob/master/CONTRIBUTING.md)
says they were scraped off the internet and advises against commercial use.

## Exercise drawings

The app shows line drawings from `assets/exercises/drawings`, up to three frames
per exercise, and plays them back and forth. `tool/drawings.txt` says which
exercise uses which drawing. Every exercise in the library has one, and a test
checks that.

The list ends with a few names that are not in the library. People's own
exercises find their drawing by name (`lib/ui/common/exercise_picture.dart`), so
add a line there for a common exercise the library lacks. Own exercises without
a photo or a drawing get muscle figures.

There are three sources. Their credits and licences are in
[LICENSE.md](../assets/exercises/drawings/LICENSE.md), and in the app under
**Settings → About → Exercise drawings**.

| In `drawings.txt` | Source | Made by |
|---|---|---|
| `ek:0042` | [Everkinetic](https://github.com/everkinetic/data) | `tool/import_drawings.dart` |
| `wg:squat` | [Workout Guide](https://github.com/bryllim/workout-guide) | `tool/import_drawings.dart` |
| `own:sit-up` | Drawn here, in the style of the Workout Guide | `tool/draw_exercises.dart` |

To import again, clone both repositories anywhere and pass their folders:

```sh
dart run tool/import_drawings.dart path/to/everkinetic path/to/workout-guide
```

To draw a missing exercise, add a scene to the fitting `tool/draw/scenes_*.dart`.
A scene poses the figure from `body.dart` and places equipment, or a second
person, from `stage.dart`. Draw it into another folder first and look at it:

```sh
dart run tool/draw_exercises.dart =sit-up some/folder
```

Then add its line to `tool/drawings.txt` and run the command again without the
folder. It also updates `lib/data/exercise_drawings.dart`. Without a name it
draws all of them, which takes about 4 minutes.

## Screenshots

```sh
flutter test tool
```

This renders the real screens with made-up data into
`docs/images/screen-*.png`: `readme_screenshots_test.dart` those in the README,
`guide_screenshots_test.dart` those in `docs/guide`. Run it after changing how a
screen looks. For one picture, add its name:

```sh
flutter test tool/guide_screenshots_test.dart --name '^library$'
```

When you add or change a feature or setting, update its page in
[the guide](guide/README.md) too.

## Logo

`docs/images/logo.svg` is the master. The same paths are used in
`android/app/src/main/res/drawable`:

| File | Used for |
|---|---|
| `ic_launcher_foreground.xml`, `ic_launcher_background.xml` | App icon |
| `ic_launcher_monochrome.xml` | Themed icon on Android 13 and newer |
| `ic_stat_logo.xml` | Notifications and status bar |

`mipmap-*/ic_launcher.png` are rendered from the SVG as a fallback.
