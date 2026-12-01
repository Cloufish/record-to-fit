# record-to-fit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A personal, offline, subscription-free Flutter Android app for logging strength workouts (routines, rest timer, set logging), browsing a pictured exercise library, spotting undertrained muscles, and tracking body photos and measurements.

**Architecture:** Single Flutter app. All state lives in one local SQLite database (drift) plus photo files in app-private storage. Pure-Dart domain logic (muscle volume, prefill, best set, unit conversion, rest timer) is kept separate from Flutter widgets and unit-tested; repositories wrap drift; Riverpod providers connect repositories to screens. The exercise library is bundled as a JSON asset + compressed images and seeded into the database on first launch.

**Tech Stack:** Flutter (latest stable) / Dart, drift + sqlite3_flutter_libs, flutter_riverpod, fl_chart, flutter_local_notifications, flutter_foreground_task, permission_handler, image_picker, path_provider, archive, share_plus, file_picker, uuid, image (tool script only). Use latest stable versions at install time.

**Spec:** `docs/superpowers/specs/2026-11-22-record-to-fit-design.md`

## Global Constraints

- Android only; target device OPPO Reno15 FS 5G, ColorOS 16, Android 16. `targetSdk` = Android 16 (API 36); `minSdk` 26.
- Installed as a sideloaded APK; no store, no accounts, no network calls at runtime (only the build-time exercise fetch script touches the network).
- Fully offline; all data on device. Progress photos stored in app-private storage only — never written to MediaStore / public gallery.
- Weights stored internally in **kg**; display in kg (default) or lb per setting.
- Undertraining: default threshold **10 sets/week** for Chest, Back, Shoulders, Biceps, Triceps, Core, Quads, Hamstrings, Glutes, Calves; warnings **off** by default for Forearms, Hips, Neck. Per set: group gets 1 if a primary muscle is in it, else 0.5 if a secondary is, else 0.
- Default measurement list: Body weight (kg), Waist, Chest, Hips, Arms, Thighs (cm).
- Photo poses: exactly `front`, `side`, `back`.
- Rest alarm: sound + vibration on an alarm-category channel; does not override Do Not Disturb.
- Every APK (debug and release) is signed with the single project keystore created in Task 1, so updates install over the top without uninstalling (no data loss).
- UI language English; theme follows system light/dark.
- Package id: `dev.recordtofit.app`; app label "record-to-fit".

## Review Focus

1. **App killed or phone restarted mid-workout** (ColorOS kills apps) → every completed set is already in the DB and the unfinished workout is offered for resume on next launch. Test: Task 8 `resumes unfinished workout after restart`.
2. **Screen locked / app backgrounded during rest** → remaining time derives from the stored wall-clock end time, not from ticks, and the alarm is scheduled at that end time. Test: Task 9 `remaining time follows wall clock after a jump`.
3. **Importing a corrupt, foreign or newer-version backup** → current data is left completely untouched, with a clear error. Test: Task 15 `invalid backup leaves existing data intact`.
4. **One exercise hitting several muscles in the same group** (lat pulldown: lats primary, middle back secondary) → Back counts 1 per set, not 1.5. Test: Task 7 `same group counted once per set`.
5. **Deleting a custom exercise or editing a routine that has history** → past workouts keep their sets and names. Tests: Task 5 `deleting used custom exercise archives it`, Task 8 `finished workout keeps routine name after rename`.

---

## File Structure

```
pubspec.yaml
android/app/build.gradle(.kts)          signing config, minSdk/targetSdk, package id
android/app/src/main/AndroidManifest.xml permissions, foreground service declaration
android/key.properties                   (git-ignored) keystore credentials
tool/fetch_exercises.dart                downloads + compresses free-exercise-db
assets/exercises/exercises.json          trimmed library data (generated)
assets/exercises/img/<id>/0.jpg, 1.jpg   compressed images (generated)
lib/main.dart                            app bootstrap, ProviderScope, theme
lib/app_shell.dart                       bottom navigation (Workout, Routines, Library, Progress, Settings)
lib/domain/muscles.dart                  Muscle, MuscleGroup, muscle→group map, default thresholds
lib/domain/set_type.dart                 SetType + defaultSetTypeFor()
lib/domain/units.dart                    kg/lb conversion + formatting
lib/domain/volume.dart                   planned/actual weekly sets per group, status
lib/domain/prefill.dart                  prefill values for next set
lib/domain/best_set.dart                 per-session best value per set type, e1RM
lib/domain/rest_timer.dart               RestTimer state machine (clock-injected)
lib/data/db.dart                         drift database + tables
lib/data/seed.dart                       library seeding from asset
lib/data/exercise_repo.dart
lib/data/routine_repo.dart
lib/data/workout_repo.dart
lib/data/measurement_repo.dart
lib/data/photo_repo.dart
lib/data/settings_repo.dart
lib/data/backup.dart                     export/import zip
lib/platform/rest_alarm.dart             RestAlarmScheduler (notifications, exact alarm)
lib/platform/workout_service.dart        foreground service start/stop
lib/platform/permissions.dart            permission checklist logic
lib/ui/library/…, lib/ui/routines/…, lib/ui/workout/…, lib/ui/progress/…, lib/ui/settings/…
test/…                                   mirrors lib/
```

---

### Task 1: Toolchain, project scaffold, signing, first install on the phone

**Files:**
- Create: Flutter project in repo root, `.gitignore` additions, `android/key.properties`, `android/app/upload-keystore.jks` (both git-ignored)
- Modify: `android/app/build.gradle(.kts)`, `pubspec.yaml`
- Test: `test/smoke_test.dart`

**Interfaces:**
- Produces: buildable project, `flutter test` and `flutter build apk --release` working, keystore used by both debug and release builds.

- [ ] **Step 1:** Install toolchain on Windows: Flutter SDK (stable, via official zip or `winget install Google.Flutter` if available), Android Studio (`winget install Google.AndroidStudio`), Android SDK Platform 36 + build-tools + platform-tools, then `flutter doctor --android-licenses`. Owner may need to click through installers.
- [ ] **Step 2:** Run `flutter doctor`. Expected: Flutter and Android toolchain checks green (Chrome/Visual Studio may be red — irrelevant).
- [ ] **Step 3:** `git init` in repo root; `flutter create --org dev.recordtofit --project-name record_to_fit --platforms android .` (keeps existing `docs/`). Set app label "record-to-fit", `minSdk 26`, `targetSdk 36`, applicationId `dev.recordtofit.app`.
- [ ] **Step 4:** Create keystore with `keytool -genkey -v -keystore android/app/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias recordtofit`; write `android/key.properties`; configure **both** `debug` and `release` buildTypes to use this signing config. Add `*.jks` and `key.properties` to `.gitignore`. Tell the owner to back up the keystore + password outside the repo (losing it means a future update requires uninstall = data loss).
- [ ] **Step 5:** Add dependencies from Tech Stack (`flutter pub add …`; `drift_dev`, `build_runner` as dev deps). Write `test/smoke_test.dart`: pumps `MyApp`, expects `find.text('record-to-fit')`.
- [ ] **Step 6:** Run `flutter test`. Expected: PASS.
- [ ] **Step 7:** Owner enables Developer options + USB debugging on the OPPO (Settings → About device → Version → tap Build number 7×). Run `flutter run` with phone connected. Expected: app opens on the phone.
- [ ] **Step 8:** Commit: `git add -A && git commit -m "chore: scaffold Flutter app with signing config"`.

---

### Task 2: Core domain types — muscles, set types, units

**Files:**
- Create: `lib/domain/muscles.dart`, `lib/domain/set_type.dart`, `lib/domain/units.dart`
- Test: `test/domain/muscles_test.dart`, `test/domain/set_type_test.dart`, `test/domain/units_test.dart`

**Interfaces:**
- Produces:
  - `enum Muscle { abdominals, abductors, adductors, biceps, calves, chest, forearms, glutes, hamstrings, lats, lowerBack, middleBack, neck, quadriceps, shoulders, traps, triceps }` with `static Muscle? fromDb(String s)` accepting free-exercise-db strings (`"lower back"`, `"middle back"`).
  - `enum MuscleGroup { chest, back, shoulders, biceps, triceps, forearms, core, quads, hamstrings, glutes, calves, hips, neck }` with `String get label`.
  - `MuscleGroup groupOf(Muscle m)`; `const Map<MuscleGroup, int?> defaultThresholds` (10 for the big ten, `null` = warnings off for forearms/hips/neck).
  - `enum SetType { weightReps, bodyweightReps, assisted, timed }`; `SetType defaultSetTypeFor({required String name, required String? equipment})`.
  - `enum WeightUnit { kg, lb }`; `double toDisplay(double kg, WeightUnit u)`; `double toKg(double value, WeightUnit u)`; `String formatWeight(double kg, WeightUnit u)` (max 1 decimal, trailing `.0` dropped, unit suffix).

- [ ] **Step 1: Write failing tests**

```dart
test('back group collects lats, middle back, lower back, traps', () {
  for (final m in [Muscle.lats, Muscle.middleBack, Muscle.lowerBack, Muscle.traps]) {
    expect(groupOf(m), MuscleGroup.back);
  }
  expect(groupOf(Muscle.abdominals), MuscleGroup.core);
  expect(groupOf(Muscle.abductors), MuscleGroup.hips);
  expect(groupOf(Muscle.quadriceps), MuscleGroup.quads);
});
test('fromDb parses spaced names', () {
  expect(Muscle.fromDb('lower back'), Muscle.lowerBack);
  expect(Muscle.fromDb('nonsense'), isNull);
});
test('default thresholds', () {
  expect(defaultThresholds[MuscleGroup.chest], 10);
  expect(defaultThresholds[MuscleGroup.neck], isNull);
  expect(defaultThresholds[MuscleGroup.forearms], isNull);
  expect(defaultThresholds[MuscleGroup.hips], isNull);
});
test('default set types', () {
  expect(defaultSetTypeFor(name: 'Plank', equipment: 'body only'), SetType.timed);
  expect(defaultSetTypeFor(name: 'Wall Sit Hold', equipment: null), SetType.timed);
  expect(defaultSetTypeFor(name: 'Band Assisted Pull-Up', equipment: 'bands'), SetType.assisted);
  expect(defaultSetTypeFor(name: 'Pushups', equipment: 'body only'), SetType.bodyweightReps);
  expect(defaultSetTypeFor(name: 'Barbell Bench Press', equipment: 'barbell'), SetType.weightReps);
});
test('units round-trip and format', () {
  expect(toDisplay(100, WeightUnit.lb), closeTo(220.46, 0.01));
  expect(toKg(225, WeightUnit.lb), closeTo(102.06, 0.01));
  expect(formatWeight(80, WeightUnit.kg), '80 kg');
  expect(formatWeight(82.5, WeightUnit.kg), '82.5 kg');
  expect(formatWeight(100, WeightUnit.lb), '220.5 lb');
});
```

- [ ] **Step 2:** `flutter test test/domain` → FAIL (undefined symbols).
- [ ] **Step 3:** Implement. `defaultSetTypeFor` rule order (case-insensitive name): contains `plank` or `hold` → timed; contains `assisted` → assisted; equipment `body only` → bodyweightReps; else weightReps.
- [ ] **Step 4:** `flutter test test/domain` → PASS.
- [ ] **Step 5:** Commit `feat: domain types for muscles, set types, units`.

---

### Task 3: Database schema and settings

**Files:**
- Create: `lib/data/db.dart` (+ generated `db.g.dart`), `lib/data/settings_repo.dart`
- Test: `test/data/db_test.dart`, `test/data/settings_repo_test.dart`

**Interfaces:**
- Consumes: `SetType`, `MuscleGroup`, `WeightUnit` (Task 2).
- Produces: `class AppDatabase extends _$AppDatabase` with `AppDatabase(QueryExecutor e)`, `schemaVersion => 1`, and `AppDatabase.forTesting()` using `NativeDatabase.memory()`. Tables (drift, enums stored via `textEnum`, lists as JSON text via a `StringListConverter`):
  - `Exercises`: `id TEXT PK` (library id or uuid), `name`, `category`, `equipment?`, `level?`, `primaryMuscles` (List<String>), `secondaryMuscles`, `instructions`, `images` (List<String>; `asset:` or `file:` prefix), `setType`, `isCustom bool`, `archived bool default false`.
  - `Routines`: `id INT PK auto`, `name`, `timesPerWeek INT default 1`, `sortOrder INT`.
  - `RoutineExercises`: `id`, `routineId FK cascade`, `exerciseId FK`, `position`, `targetSets`, `targetReps?`, `targetWeightKg?`, `targetSeconds?`, `restSeconds`.
  - `Workouts`: `id`, `routineId?` (FK set null), `routineName?` (snapshot), `startedAt DateTime`, `finishedAt DateTime?`, `note?`.
  - `WorkoutSets`: `id`, `workoutId FK cascade`, `exerciseId FK`, `exerciseOrder INT`, `setIndex INT`, `setType`, `weightKg REAL?`, `reps INT?`, `seconds INT?`, `isWarmup bool`, `completedAt DateTime`.
  - `MeasurementTypes`: `id`, `name`, `unit TEXT ('kg'|'cm')`, `isBodyWeight bool`, `sortOrder`, `active bool`.
  - `Measurements`: `id`, `typeId FK cascade`, `value REAL`, `takenAt DateTime`.
  - `ProgressPhotos`: `id`, `takenAt DateTime`, `pose TEXT ('front'|'side'|'back')`, `relativePath TEXT`, `note?`.
  - `Settings`: `key TEXT PK`, `value TEXT`.
  - `onCreate` inserts the six default measurement types from Global Constraints.
- `class SettingsRepo { Future<WeightUnit> weightUnit(); Future<void> setWeightUnit(WeightUnit); Future<Map<MuscleGroup,int?>> thresholds(); Future<void> setThreshold(MuscleGroup, int?); Stream<…> watch…; }` — missing keys fall back to `WeightUnit.kg` / `defaultThresholds`.

- [ ] **Step 1: Failing tests**

```dart
test('fresh db has six default measurement types', () async {
  final db = AppDatabase.forTesting();
  final types = await db.select(db.measurementTypes).get();
  expect(types.map((t) => t.name), ['Body weight','Waist','Chest','Hips','Arms','Thighs']);
  expect(types.first.isBodyWeight, isTrue);
  expect(types.first.unit, 'kg');
});
test('deleting a workout cascades its sets', () async { /* insert workout + 2 sets, delete workout, expect 0 sets */ });
test('settings fall back to defaults then persist', () async {
  final repo = SettingsRepo(AppDatabase.forTesting());
  expect(await repo.weightUnit(), WeightUnit.kg);
  expect((await repo.thresholds())[MuscleGroup.back], 10);
  await repo.setWeightUnit(WeightUnit.lb);
  await repo.setThreshold(MuscleGroup.neck, 4);
  expect(await repo.weightUnit(), WeightUnit.lb);
  expect((await repo.thresholds())[MuscleGroup.neck], 4);
});
```

- [ ] **Step 2:** `flutter test test/data` → FAIL. (If drift's native in-memory DB can't find sqlite on Windows, follow drift's "testing on desktop" note and put `sqlite3.dll` on PATH — record what was needed in `README.md`.)
- [ ] **Step 3:** Implement tables, `dart run build_runner build --delete-conflicting-outputs`, implement `SettingsRepo`. Enable `PRAGMA foreign_keys = ON` in `beforeOpen`.
- [ ] **Step 4:** `flutter test test/data` → PASS.
- [ ] **Step 5:** Commit `feat: drift schema and settings repo`.

---

### Task 4: Exercise library data pipeline and seeding

**Files:**
- Create: `tool/fetch_exercises.dart`, `assets/exercises/**` (generated, committed), `lib/data/seed.dart`
- Modify: `pubspec.yaml` (assets)
- Test: `test/data/seed_test.dart`, `test/fixtures/exercises_sample.json`

**Interfaces:**
- Consumes: `AppDatabase`, `defaultSetTypeFor`.
- Produces: `Future<int> seedLibrary(AppDatabase db, String json)` — inserts library exercises not yet present (by id), never touches existing rows (keeps owner's set-type changes), returns number inserted. Called at app start with `rootBundle.loadString('assets/exercises/exercises.json')`.

- [ ] **Step 1:** Write `tool/fetch_exercises.dart` (run with `dart run tool/fetch_exercises.dart`): download `https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json` and each image from `…/main/exercises/<path>`; resize to max 480 px width, JPEG quality 70 (package `image`); write `assets/exercises/img/<id>/<n>.jpg` and a trimmed `exercises.json` with fields `id,name,category,equipment,level,primaryMuscles,secondaryMuscles,instructions,images` (images rewritten to `asset:assets/exercises/img/<id>/<n>.jpg`). Skip already-downloaded files so reruns are cheap.
- [ ] **Step 2:** Run it. Expected: ~800 entries, ~1,600 images; print total asset size (target < 80 MB; lower quality if above).
- [ ] **Step 3: Failing tests** (fixture with 3 exercises: barbell bench press, plank, pushups)

```dart
test('seeds library with default set types', () async {
  final db = AppDatabase.forTesting();
  expect(await seedLibrary(db, fixture), 3);
  final plank = await (db.select(db.exercises)..where((e) => e.name.equals('Plank'))).getSingle();
  expect(plank.setType, SetType.timed);
  expect(plank.isCustom, isFalse);
});
test('reseeding is idempotent and keeps user changes', () async {
  final db = AppDatabase.forTesting();
  await seedLibrary(db, fixture);
  await (db.update(db.exercises)..where((e) => e.name.equals('Pushups')))
      .write(const ExercisesCompanion(setType: Value(SetType.weightReps)));
  expect(await seedLibrary(db, fixture), 0);
  final p = await (db.select(db.exercises)..where((e) => e.name.equals('Pushups'))).getSingle();
  expect(p.setType, SetType.weightReps);
});
```

- [ ] **Step 4:** Run → FAIL. **Step 5:** Implement `seedLibrary` (single transaction, `insertOrIgnore`). **Step 6:** Run → PASS.
- [ ] **Step 7:** Commit `feat: bundle free-exercise-db and seed on first launch`.

---

### Task 5: Exercise library — repository and screens (incl. custom exercises)

**Files:**
- Create: `lib/data/exercise_repo.dart`, `lib/domain/exercise_filter.dart`, `lib/ui/library/library_screen.dart`, `lib/ui/library/exercise_detail_screen.dart`, `lib/ui/library/custom_exercise_form.dart`, `lib/ui/common/exercise_image.dart`, `lib/app_shell.dart`
- Test: `test/domain/exercise_filter_test.dart`, `test/data/exercise_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `Muscle`, `MuscleGroup`, `SetType`.
- Produces:
  - `class ExerciseFilter { String query; Set<MuscleGroup> groups; Set<String> equipment; Set<String> categories; }` with `static const strengthCategories = {'strength','powerlifting','olympic weightlifting','strongman','plyometrics'}` as the default `categories`, and `bool matches(Exercise e)` (name contains query case-insensitively; group matches any primary muscle; equipment `null` treated as `'other'`).
  - `ExerciseRepo`: `Stream<List<Exercise>> watchAll({bool includeArchived = false})`, `Future<Exercise> get(String id)`, `Future<String> createCustom({required String name, required List<Muscle> primary, List<Muscle> secondary, String? equipment, required SetType setType, String? photoPath})` (copies photo into app docs `custom_exercises/<uuid>.jpg`, stores `file:` path), `Future<void> setSetType(String id, SetType t)`, `Future<void> deleteCustom(String id)` (hard delete if unused, else `archived = true`).
  - `ExerciseImage(String ref)` widget resolving `asset:` / `file:` refs.
  - `AppShell` with five tabs; Library tab wired now, others placeholder.

- [ ] **Step 1: Failing tests**

```dart
test('default filter hides stretching', () {
  final f = ExerciseFilter();
  expect(f.matches(ex(category: 'stretching')), isFalse);
  expect(f.matches(ex(category: 'strength')), isTrue);
});
test('home filter: body only + dumbbell', () {
  final f = ExerciseFilter(equipment: {'body only', 'dumbbell'});
  expect(f.matches(ex(equipment: 'barbell')), isFalse);
  expect(f.matches(ex(equipment: 'dumbbell')), isTrue);
});
test('group filter matches primary muscles only', () {
  final f = ExerciseFilter(groups: {MuscleGroup.back});
  expect(f.matches(ex(primary: ['lats'])), isTrue);
  expect(f.matches(ex(primary: ['biceps'], secondary: ['lats'])), isFalse);
});
test('deleting used custom exercise archives it', () async {
  // create custom, log one WorkoutSet referencing it, deleteCustom
  // expect row still exists with archived == true, not in watchAll(), set still present
});
test('deleting unused custom exercise removes it', () async { /* expect row gone */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement filter + repo. **Step 4:** Run → PASS.
- [ ] **Step 5:** Build screens: Library list (search field, filter chips for muscle group / equipment / category, thumbnail of image 0), detail (both images, muscles, equipment, instructions, set-type dropdown → `setSetType`, placeholder area for progress chart from Task 11), "+" FAB → custom exercise form (name, primary/secondary muscle multi-select, equipment, set type, optional photo via `image_picker`).
- [ ] **Step 6:** `flutter run` on phone: search "bench", filter Back, open detail with images, create a custom exercise with a photo. Expected: all work offline (airplane mode).
- [ ] **Step 7:** Commit `feat: exercise library screens and custom exercises`.

---

### Task 6: Routines — repository and builder screen

**Files:**
- Create: `lib/data/routine_repo.dart`, `lib/ui/routines/routines_screen.dart`, `lib/ui/routines/routine_editor_screen.dart`, `lib/ui/routines/exercise_picker.dart`
- Test: `test/data/routine_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `ExerciseRepo`, library filter UI (reused in picker).
- Produces: `class RoutineWithItems { Routine routine; List<(RoutineExercise item, Exercise exercise)> items; }`; `RoutineRepo`: `Stream<List<RoutineWithItems>> watchAll()`, `Future<RoutineWithItems> get(int id)`, `Future<int> create(String name)`, `rename(int id, String)`, `setTimesPerWeek(int id, int)`, `addExercise(int routineId, String exerciseId)` (defaults: 3 sets, 10 reps or 30 s for timed, rest 90 s, appended last), `updateItem(RoutineExercisesCompanion)`, `removeItem(int itemId)`, `reorder(int routineId, List<int> itemIdsInOrder)`, `delete(int id)`.

- [ ] **Step 1: Failing tests**

```dart
test('addExercise uses defaults by set type', () async {
  // weightReps exercise → targetSets 3, targetReps 10, restSeconds 90, targetSeconds null
  // timed exercise → targetSeconds 30, targetReps null
});
test('reorder persists positions', () async { /* add A,B,C; reorder [C,A,B]; get → C,A,B */ });
test('deleting routine keeps its past workouts', () async {
  // workout with routineId set; delete routine → workout remains, routineId null, routineName unchanged
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Screens: routines list (start button per routine is wired in Task 10), editor with name, times-per-week stepper (1–7), reorderable list showing "4 sets × 8 · rest 2:00" (or "3 × 30 s"), tap to edit targets (fields shown per set type), "+ Add exercise" opens picker. Leave a slot below the list for the volume panel (Task 7).
- [ ] **Step 6:** Commit `feat: routine builder`.

---

### Task 7: Muscle volume analysis — planned and actual

**Files:**
- Create: `lib/domain/volume.dart`, `lib/ui/common/volume_panel.dart`, `lib/ui/progress/muscle_balance_screen.dart`
- Modify: `lib/ui/routines/routine_editor_screen.dart` (insert panel)
- Test: `test/domain/volume_test.dart`

**Interfaces:**
- Consumes: `Muscle`, `MuscleGroup`, `groupOf`, thresholds from `SettingsRepo`, `RoutineRepo.watchAll`, `WorkoutRepo.setsBetween` (Task 8 — the actual-view screen can be finished at the end of Task 8 if needed).
- Produces:
  - `double groupCredit(MuscleGroup g, List<Muscle> primary, List<Muscle> secondary)` → 1, 0.5, or 0.
  - `Map<MuscleGroup, double> plannedWeeklySets(List<PlannedItem> items)` where `PlannedItem(List<Muscle> primary, List<Muscle> secondary, int sets, int timesPerWeek)`.
  - `Map<MuscleGroup, double> actualSets(List<LoggedSet> sets, {required DateTime now})` where `LoggedSet(List<Muscle> primary, List<Muscle> secondary, bool isWarmup, DateTime completedAt)`; counts non-warm-up sets with `completedAt` in `(now - 7 days, now]`.
  - `enum VolumeStatus { ok, low, missing, notTracked }`; `VolumeStatus statusFor(double sets, int? threshold)` — null threshold → notTracked; 0 → missing; < threshold → low; else ok.
  - `VolumePanel(Map<MuscleGroup,double>, Map<MuscleGroup,int?> thresholds)` bar list as in the spec sketch ("12 sets ✓", "2 sets ⚠ low", "0 sets ⚠ missing"); notTracked groups shown greyed, no warning. Every group always listed (all 13).

- [ ] **Step 1: Failing tests**

```dart
test('same group counted once per set', () {
  expect(groupCredit(MuscleGroup.back, [Muscle.lats], [Muscle.middleBack]), 1.0);
  expect(groupCredit(MuscleGroup.biceps, [Muscle.lats], [Muscle.biceps]), 0.5);
  expect(groupCredit(MuscleGroup.chest, [Muscle.lats], [Muscle.biceps]), 0.0);
});
test('planned multiplies sets by times per week', () {
  final r = plannedWeeklySets([PlannedItem([Muscle.chest], [Muscle.triceps], 4, 2)]);
  expect(r[MuscleGroup.chest], 8);
  expect(r[MuscleGroup.triceps], 4);
  expect(r[MuscleGroup.hamstrings], 0);
});
test('actual ignores warm-ups and sets older than 7 days', () {
  final now = DateTime(2026, 11, 22, 12);
  final r = actualSets([
    LoggedSet([Muscle.chest], [], false, now.subtract(const Duration(days: 1))),
    LoggedSet([Muscle.chest], [], true,  now.subtract(const Duration(days: 1))),
    LoggedSet([Muscle.chest], [], false, now.subtract(const Duration(days: 8))),
  ], now: now);
  expect(r[MuscleGroup.chest], 1);
});
test('status', () {
  expect(statusFor(0, 10), VolumeStatus.missing);
  expect(statusFor(2, 10), VolumeStatus.low);
  expect(statusFor(10, 10), VolumeStatus.ok);
  expect(statusFor(0, null), VolumeStatus.notTracked);
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Put `VolumePanel` (planned, all routines) under the routine editor list; add Muscle balance screen (actual, last 7 days) reachable from the Progress tab.
- [ ] **Step 6:** Commit `feat: planned and actual muscle volume`.

---

### Task 8: Workout session logic and persistence

**Files:**
- Create: `lib/data/workout_repo.dart`, `lib/domain/prefill.dart`, `lib/domain/workout_session.dart`
- Test: `test/domain/prefill_test.dart`, `test/domain/workout_session_test.dart`, `test/data/workout_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `RoutineRepo.get`, `SetType`.
- Produces:
  - `WorkoutRepo`: `Future<int> start({int? routineId})` (snapshots `routineName`), `Future<Workout?> unfinished()`, `Future<int> logSet(WorkoutSetsCompanion)`, `updateSet(…)`, `deleteSet(int id)`, `finish(int workoutId)`, `discard(int workoutId)`, `Stream<List<Workout>> watchHistory()`, `Future<List<WorkoutSet>> setsFor(int workoutId)`, `Future<List<WorkoutSet>> lastSessionSets(String exerciseId, {int? excludeWorkoutId})` (sets from the most recent *finished* workout containing that exercise), `Future<List<(WorkoutSet, Exercise)>> setsBetween(DateTime from, DateTime to)`.
  - `class SetValues { double? weightKg; int? reps; int? seconds; }`
  - `SetValues prefillFor({required int setIndex, required List<WorkoutSet> lastSession, required RoutineExercise? target})` — working (non-warm-up) set at same index from last session; else last working set of last session; else routine target; else empty.
  - `class WorkoutSession extends Notifier<WorkoutSessionState>` (Riverpod) with `startFromRoutine(int id)`, `startEmpty()`, `resume(int workoutId)`, `completeSet(SetValues v, {bool warmup = false})` (persists immediately, then returns rest duration for the timer), `addSet()`, `skipExercise()`, `addExercise(String exerciseId)`, `goToExercise(int order)`, `finish()`. State: list of `SessionExercise(exercise, order, plannedSets, restSeconds, done: List<WorkoutSet>)`, `currentOrder`, `currentSetIndex`.

- [ ] **Step 1: Failing tests**

```dart
test('prefill uses same set index from last time', () {
  final last = [s(0, 80, 8), s(1, 80, 8), s(2, 80, 7)];
  expect(prefillFor(setIndex: 2, lastSession: last, target: null).reps, 7);
});
test('prefill skips warm-ups and falls back to last working set', () {
  final last = [s(0, 40, 10, warmup: true), s(1, 80, 8)];
  expect(prefillFor(setIndex: 0, lastSession: last, target: null).weightKg, 80);
  expect(prefillFor(setIndex: 5, lastSession: last, target: null).weightKg, 80);
});
test('prefill falls back to routine target', () {
  expect(prefillFor(setIndex: 0, lastSession: [], target: t(reps: 10, weightKg: 60)).weightKg, 60);
});
test('resumes unfinished workout after restart', () async {
  // start workout, log 2 sets, create a NEW WorkoutSession on the same db, resume(unfinished().id)
  // expect done sets == 2 and currentSetIndex == 2 on the first exercise
});
test('finished workout keeps routine name after rename', () async {
  // start from routine "Push Day", finish, rename routine "Push A" → history row routineName == "Push Day"
});
test('lastSessionSets ignores the current unfinished workout', () async { /* … */ });
test('skip and extra set', () async {
  // routine 2 exercises × 3 sets; addSet → plannedSets 4; skipExercise → currentOrder == 1
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: workout session logic with immediate persistence`.

---

### Task 9: Rest timer, alarm, foreground service, permission checklist

**Files:**
- Create: `lib/domain/rest_timer.dart`, `lib/platform/rest_alarm.dart`, `lib/platform/workout_service.dart`, `lib/platform/permissions.dart`, `lib/ui/workout/permission_checklist_screen.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`
- Test: `test/domain/rest_timer_test.dart`, `test/platform/permissions_test.dart`

**Interfaces:**
- Produces:
  - `class RestTimer { RestTimer({DateTime Function() clock = DateTime.now}); void start(Duration d); void addSeconds(int s); void pause(); void resume(); void cancel(); Duration get remaining; bool get isRunning; bool get isPaused; DateTime? get endsAt; }` — running state stores absolute `endsAt`; paused state stores remaining.
  - `abstract class RestAlarmScheduler { Future<void> scheduleAt(DateTime at, {required String exerciseName}); Future<void> cancel(); }` + `NotificationRestAlarm` implementation: channel id `rest_timer`, importance max, `AudioAttributesUsage.alarm`, vibration on, `AndroidScheduleMode.exactAllowWhileIdle`; title "Rest over", body "Next: <exercise>".
  - `WorkoutService.start(String title)` / `.stop()` / `.update(String text)` using `flutter_foreground_task` (ongoing notification "Workout in progress").
  - `enum PermissionItem { notifications, exactAlarm, batteryOptimization, colorOsBackground }`; `Future<Map<PermissionItem,bool>> checkAll()`; `Future<void> request(PermissionItem)`; `colorOsBackground` cannot be read — it's shown as a manual step that opens app settings (`openAppSettings()`), with instructions text "Settings → Battery → allow background activity / auto-launch for record-to-fit", and marked done when the owner taps "I've done this" (stored in settings key `coloros_ack`).
  - `bool allRequiredGranted(Map<PermissionItem,bool>)`.
- Manifest: `POST_NOTIFICATIONS`, `USE_EXACT_ALARM` (sideloaded, timer app → auto-granted), `SCHEDULE_EXACT_ALARM` (maxSdk fallback), `VIBRATE`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE` with the service's `foregroundServiceType="specialUse"` and property explaining "workout rest timer", `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, `WAKE_LOCK`, `RECEIVE_BOOT_COMPLETED` (as required by the notifications plugin).

- [ ] **Step 1: Failing tests**

```dart
test('remaining time follows wall clock after a jump', () {
  var now = DateTime(2026, 11, 22, 10);
  final t = RestTimer(clock: () => now)..start(const Duration(seconds: 90));
  now = now.add(const Duration(seconds: 60)); // app was frozen in background
  expect(t.remaining, const Duration(seconds: 30));
  now = now.add(const Duration(seconds: 45));
  expect(t.remaining, Duration.zero);
  expect(t.isRunning, isFalse);
});
test('pause freezes, +30s extends', () {
  var now = DateTime(2026, 11, 22, 10);
  final t = RestTimer(clock: () => now)..start(const Duration(seconds: 60));
  now = now.add(const Duration(seconds: 10));
  t.pause();
  now = now.add(const Duration(minutes: 5));
  expect(t.remaining, const Duration(seconds: 50));
  t.resume(); t.addSeconds(30);
  expect(t.remaining, const Duration(seconds: 80));
  expect(t.endsAt, now.add(const Duration(seconds: 80)));
});
test('checklist requires notifications, exact alarm, battery, coloros ack', () {
  expect(allRequiredGranted({for (final p in PermissionItem.values) p: true}), isTrue);
  expect(allRequiredGranted({for (final p in PermissionItem.values) p: p != PermissionItem.batteryOptimization}), isFalse);
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement `RestTimer` and `allRequiredGranted`; implement platform classes + manifest. **Step 4:** Run → PASS.
- [ ] **Step 5:** Build the checklist screen (one row per item with status + "Fix" button). It is shown before the first workout and whenever `checkAll()` reports a missing item at workout start.
- [ ] **Step 6:** Commit `feat: rest timer, exact alarm, foreground service, permission checklist`.

---

### Task 10: Workout screen, history and editing past workouts

**Files:**
- Create: `lib/ui/workout/workout_tab.dart`, `lib/ui/workout/active_workout_screen.dart`, `lib/ui/workout/set_entry.dart`, `lib/ui/workout/history_screen.dart`, `lib/ui/workout/workout_detail_screen.dart`
- Modify: `lib/ui/routines/routines_screen.dart` (Start button), `lib/main.dart` (resume prompt)
- Test: `test/ui/set_entry_test.dart`

**Interfaces:**
- Consumes: `WorkoutSession`, `RestTimer`, `RestAlarmScheduler`, `WorkoutService`, `PermissionItem` checklist, `formatWeight`/`toKg`, `SettingsRepo.weightUnit`.
- Produces: `SetEntry({required SetType type, required SetValues initial, required WeightUnit unit, required void Function(SetValues, {bool warmup}) onDone})` — fields per set type: weightReps → weight + reps; bodyweightReps → reps + optional "added weight"; assisted → "assistance" weight + reps; timed → seconds. Weight steppers move ±2.5 kg (±5 lb).

- [ ] **Step 1: Failing widget tests**

```dart
testWidgets('weightReps shows weight and reps prefilled, done returns kg', (t) async {
  SetValues? got;
  await t.pumpWidget(wrap(SetEntry(type: SetType.weightReps,
      initial: SetValues(weightKg: 80, reps: 8), unit: WeightUnit.kg,
      onDone: (v, {warmup = false}) => got = v)));
  expect(find.text('80'), findsOneWidget);
  expect(find.text('8'), findsOneWidget);
  await t.tap(find.byKey(const Key('set-done')));
  expect(got!.weightKg, 80); expect(got!.reps, 8);
});
testWidgets('lb entry converts to kg', (t) async { /* initial 100 kg shows 220.5; done returns ~100 kg */ });
testWidgets('timed shows seconds only', (t) async { /* no weight field */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement `SetEntry`. **Step 4:** Run → PASS.
- [ ] **Step 5:** Active workout screen per spec sketch: header "Bench Press — set 2 of 4", "Last time: 80 kg × 8, 80 × 8, 80 × 7", big rest countdown with ⏸ and +30s, `SetEntry` for the next set, warm-up toggle, overflow menu (skip exercise, add set, add exercise, go to exercise, finish). Done → `completeSet` → `RestTimer.start(rest)` + `RestAlarmScheduler.scheduleAt(endsAt)`; +30s / pause reschedule or cancel the alarm. Starting a workout runs the permission check then `WorkoutService.start`; finish/discard stops it and cancels alarms.
- [ ] **Step 6:** Workout tab: "Resume workout" card if `unfinished()`, "Start empty workout", list of routines with Start, link to History. History: list by date (routine name, duration, set count); detail screen lets you edit/delete sets and change the date.
- [ ] **Step 7:** On launch, if an unfinished workout exists, show a dialog "Resume workout from <time>?" (Resume / Discard).
- [ ] **Step 8: Device check on the OPPO** (release-signed build): start a routine, complete a set with 60 s rest, lock the screen, wait. Expected: phone sounds + vibrates at 60 s. Repeat after swiping the app away from recents. Force-stop via settings mid-workout, reopen → resume dialog with sets intact.
- [ ] **Step 9:** Commit `feat: active workout screen and history`.

---

### Task 11: Exercise progress (best set) charts

**Files:**
- Create: `lib/domain/best_set.dart`, `lib/ui/library/exercise_progress_chart.dart`
- Modify: `lib/ui/library/exercise_detail_screen.dart`
- Test: `test/domain/best_set_test.dart`

**Interfaces:**
- Consumes: `WorkoutRepo` (sets per exercise grouped by workout), `SetType`.
- Produces: `double estimatedOneRepMax(double kg, int reps)` (Epley `kg * (1 + reps / 30)`, `reps == 1 → kg`); `class SessionBest { DateTime date; double value; String label; }`; `List<SessionBest> bestPerSession(SetType type, List<(DateTime workoutDate, List<WorkoutSet>)> sessions)` — warm-ups excluded; weightReps → heaviest weight (also exposes e1RM series via `e1rmPerSession`); bodyweightReps → most reps; assisted → lowest assistance weight; timed → longest seconds; sorted by date ascending; sessions with no working sets skipped.

- [ ] **Step 1: Failing tests**

```dart
test('e1rm Epley', () {
  expect(estimatedOneRepMax(100, 1), 100);
  expect(estimatedOneRepMax(100, 10), closeTo(133.33, 0.01));
});
test('best per session by type, warm-ups ignored', () {
  final d1 = DateTime(2026, 11, 1), d2 = DateTime(2026, 11, 8);
  expect(bestPerSession(SetType.weightReps, [(d2, [w(80, 8), w(120, 1, warmup: true)]), (d1, [w(75, 8)])])
      .map((b) => b.value), [75, 80]);
  expect(bestPerSession(SetType.assisted, [(d1, [w(30, 8), w(20, 6)])]).single.value, 20);
  expect(bestPerSession(SetType.timed, [(d1, [sec(45), sec(60)])]).single.value, 60);
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement + `fl_chart` line chart on exercise detail (weightReps shows toggle Best weight / Est. 1RM; values converted to display unit). **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: exercise progress charts`.

---

### Task 12: Body measurements

**Files:**
- Create: `lib/data/measurement_repo.dart`, `lib/ui/progress/progress_tab.dart`, `lib/ui/progress/measurements_screen.dart`, `lib/ui/progress/measurement_chart_screen.dart`
- Test: `test/data/measurement_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `formatWeight` (body weight respects kg/lb; others always cm).
- Produces: `MeasurementRepo`: `Stream<List<MeasurementType>> watchActiveTypes()`, `addType(String name, {String unit = 'cm'})`, `setActive(int typeId, bool)` (removing a type = deactivate; history kept), `reorderTypes(List<int>)`, `Future<void> record(int typeId, double value, DateTime at)` (body weight value in kg), `updateEntry`, `deleteEntry`, `Stream<List<Measurement>> watchHistory(int typeId)` ascending, `Future<Map<int, Measurement?>> latestPerType()`.
- `ProgressTab` lists: Measurements, Photos (Task 13), Muscle balance (Task 7).

- [ ] **Step 1: Failing tests**

```dart
test('deactivated type keeps history', () async {
  // record waist 85 → setActive(waist, false) → not in watchActiveTypes, watchHistory(waist) still has 85
});
test('latestPerType picks newest by takenAt', () async { /* two entries, older inserted last → latest is newer one */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement repo. **Step 4:** Run → PASS.
- [ ] **Step 5:** Screens: "Log measurements" form showing all active types with last value as hint (enter any subset, one date); per-type chart screen (fl_chart line) with entry list (edit/delete); manage types (add, hide, reorder).
- [ ] **Step 6:** Commit `feat: body measurements`.

---

### Task 13: Progress photos with poses and comparison

**Files:**
- Create: `lib/data/photo_repo.dart`, `lib/ui/progress/photos_screen.dart`, `lib/ui/progress/photo_compare_screen.dart`
- Test: `test/data/photo_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, `path_provider` (`getApplicationDocumentsDirectory()` → `photos/`), `image_picker`.
- Produces: `enum Pose { front, side, back }`; `PhotoRepo(AppDatabase db, Directory photosDir)`: `Future<int> add(File source, {required Pose pose, required DateTime takenAt, String? note})` (copies to `photos/<uuid>.jpg`, stores relative path, deletes `source` if it is inside the app cache), `delete(int id)` (row + file), `Stream<List<ProgressPhoto>> watchAll()` newest first, `Future<List<DateTime>> datesWithPhotos()` (distinct calendar days), `Future<Map<Pose,(ProgressPhoto?, ProgressPhoto?)>> compare(DateTime dayA, DateTime dayB)`, `File fileFor(ProgressPhoto)`.

- [ ] **Step 1: Failing tests** (use a temp dir)

```dart
test('add copies into private dir and stores relative path', () async {
  // add(tempFile, pose: Pose.front) → file exists under photosDir, row.relativePath starts with 'photos/' or is relative, row.pose == 'front'
});
test('compare matches poses across two days', () async {
  // day A: front, side; day B: front, back
  // compare → front: (A,B), side: (A,null), back: (null,B)
});
test('delete removes file and row', () async { /* … */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Screens: photo grid grouped by date with pose badge; "+" → camera or gallery → pose picker (front/side/back, required) + date (default now) + note; compare screen: pick two dates, tabs Front/Side/Back, side-by-side images with dates.
- [ ] **Step 6: Device check:** take a photo via the app, open the OPPO Photos/Gallery app. Expected: the photo does **not** appear there.
- [ ] **Step 7:** Commit `feat: progress photos with pose comparison`.

---

### Task 14: Settings screen

**Files:**
- Create: `lib/ui/settings/settings_screen.dart`
- Modify: `lib/main.dart` (theme `ThemeMode.system`)
- Test: `test/ui/settings_screen_test.dart`

**Interfaces:**
- Consumes: `SettingsRepo`, `MuscleGroup.label`, backup actions (Task 15 adds buttons), `PermissionItem` checklist screen.
- Produces: settings UI: Weight unit (kg/lb), Muscle targets (per group: number field or "Off"), "Rest timer permissions" (opens checklist), Backup section placeholder.

- [ ] **Step 1: Failing widget test**

```dart
testWidgets('switching to lb persists', (t) async {
  // pump with in-memory db, tap 'lb' → SettingsRepo.weightUnit() == WeightUnit.lb
});
testWidgets('turning a group target off stores null', (t) async { /* neck → Off → thresholds()[neck] == null */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: settings screen`.

---

### Task 15: Backup export and import

**Files:**
- Create: `lib/data/backup.dart`
- Modify: `lib/ui/settings/settings_screen.dart`
- Test: `test/data/backup_test.dart`

**Interfaces:**
- Consumes: `AppDatabase`, photo dir, custom exercise photo dir.
- Produces:
  - `const backupFormatVersion = 1;`
  - `Future<File> exportBackup(AppDatabase db, Directory appDocs, Directory outDir)` → `record-to-fit-backup-YYYY-MM-DD.zip` containing `backup.json` (`{"format":"record-to-fit","version":1,"schemaVersion":1,"exportedAt":…, "tables": {<table>: [rows]}}` for every table incl. exercises and settings) plus `photos/**` and `custom_exercises/**`.
  - `Future<BackupInfo> inspectBackup(File zip)` → counts (workouts, sets, photos, measurements, exportedAt) or throws `BackupException(message)` for: not a zip, missing `backup.json`, `format` ≠ `record-to-fit`, `version` > `backupFormatVersion`, referenced photo missing in zip.
  - `Future<void> importBackup(AppDatabase db, Directory appDocs, File zip)` — calls `inspectBackup` first; extracts files to a staging dir; replaces all tables in one transaction; only after commit swaps staging dirs in for `photos/` and `custom_exercises/`; on any failure the DB transaction rolls back and existing files stay.
  - UI: "Export backup" → share sheet (`share_plus`) and also save to Downloads; "Import backup" → `file_picker` → show `BackupInfo` → confirm "This replaces all current data" → import → snackbar.

- [ ] **Step 1: Failing tests**

```dart
test('export then import round-trips everything', () async {
  // db A: routine, finished workout with 3 sets, measurement, photo file, custom exercise with photo, unit=lb
  // export → import into fresh db B + empty dir → same row counts, same set values, photo file bytes equal, unit lb
});
test('invalid backup leaves existing data intact', () async {
  // db with 1 workout + 1 photo; for each of [random bytes, zip without backup.json, version 99, format 'other']:
  //   expect(importBackup(...), throwsA(isA<BackupException>()))
  //   expect workouts count still 1 and photo file still exists
});
test('import replaces, not merges', () async { /* db has workout X; import backup with workout Y → only Y */ });
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat: backup export and import`.

---

> **Execution order:** Tasks 17 and 18 (at the end of this file, from the calendar & reminders addendum) run **after Task 15 and before Task 16**.

### Task 16: Release build, install, and on-device acceptance

**Files:**
- Create: `README.md` (build, install, keystore backup reminder, rerunning `tool/fetch_exercises.dart`)

- [ ] **Step 1:** `flutter test` → all PASS. `flutter analyze` → no errors.
- [ ] **Step 2:** `flutter build apk --release`. Expected: `build/app/outputs/flutter-apk/app-release.apk`; report its size.
- [ ] **Step 3:** Install: `adb install -r build/app/outputs/flutter-apk/app-release.apk` (or copy the APK to the phone and open it, allowing "install unknown apps").
- [ ] **Step 4: Update-keeps-data check:** log a workout and a measurement, bump `version` in `pubspec.yaml`, rebuild, `adb install -r` again. Expected: installs without uninstall; data still present.
- [ ] **Step 5: Acceptance walk-through on the OPPO, airplane mode on:** browse library + filter home equipment; build "Push Day" and see volume warnings; run it with locked-screen rest alarm; log a warm-up and a timed plank; check muscle balance; log measurements and see chart; take front/side/back photos and compare two dates; switch to lb and back; export backup, wipe app data, import backup, verify everything returned. Calendar & reminders: set a weekly plan with today planned, temporarily set reminder times a few minutes ahead, lock the phone and swipe the app away → reminder arrives on time with a sensible message; start a workout → later reminders for today don't arrive; skip a future day (free skip counter drops); restart the phone → a reminder set for after the restart still arrives; restore times to 11:00/15:00/18:00.
- [ ] **Step 6:** Commit `docs: README with build and install steps` and tag `v1.0.0`.

---

# Addendum — Workout Calendar & Motivational Reminders

**Spec:** `docs/superpowers/specs/2026-11-22-calendar-reminders-design.md` (extends the main spec; all Global Constraints above still apply)

**Execution order:** Task 17 → Task 18, after Task 15, before Task 16.

## Addendum Global Constraints

- Reminder times default **11:00 / 15:00 / 18:00**, editable; no reminder between **22:00 and 07:00**; master on/off toggle.
- Reminders only on planned days, plus gap nudges on days **4, 7, 14, 21, 28** after the last workout (skipped if that date is planned). Schedule horizon **28 days**.
- Starting any workout today cancels today's remaining reminders; discarding it restores them (schedule rebuild).
- "Trained" on a date = a workout with local start date = that date and ≥ 1 completed non-warm-up set.
- Streak: planned days only; kept if trained that date or the next (one-day grace); each workout keeps at most one planned day (own date first, else previous date's); a planned day is pending until its grace day ends; unplanned workouts don't add; derived, never stored.
- Skips: **2 free skips per calendar quarter**, no carry-over, counted in the skipped date's quarter; a free skip = neutral day; a skip with none left = missed. Moving a day never uses a skip.
- Weekly pattern is versioned by effective-from date; editing creates a version effective today; dates before the first version have no planned days.
- Milestones: **5, 10, 25, 50, 100**, then every 50.
- Messages: offline templates; ≥ **8 per slot** (morning/afternoon/evening) and **6 gap-nudge**; English; never mention body, weight loss or appearance; cheeky evening templates only when streak ≥ 3 or at risk; avoid the last **10** template ids; weights in the owner's unit.
- Reminder notifications: own channel `workout_reminders` (normal sound, respects DND), ids **1000–1999** (rest alarm keeps id 1); never `cancelAll`; tap opens the Workout tab.
- Calendar lives at the top of the Workout tab; weeks start Monday.

## Addendum Review Focus

1. **A missed planned day followed by a workout the next day that is itself planned** → that one workout keeps only its own day; the previous day is missed. Test: Task 17 `one workout keeps one planned day`.
2. **Editing the weekly plan** → past marks and streak unchanged. Test: Task 17 `pattern change does not rewrite history`.
3. **Workout started today, then discarded** → today's later reminders come back on rebuild. Test: Task 18 `discarded workout restores todays reminders`.
4. **Owner doesn't open the app for 3 weeks** → gap nudges still scheduled within the 28-day horizon; streak facts computed as if no workouts happened. Test: Task 18 `long absence schedules gap nudges`.
5. **Reminder rebuild must not touch the rest alarm** → id 1 never cancelled by the reminder scheduler. Test: Task 18 `rebuild only cancels reminder id range`.

---

### Task 17: Weekly plan, day overrides, skips, streak and calendar

**Files:**
- Modify: `lib/data/db.dart` (+ regenerate `db.g.dart`) — tables below; schema stays v1 (pre-release, edited in place)
- Create: `lib/domain/plan.dart`, `lib/domain/streak.dart`, `lib/data/plan_repo.dart`, `lib/ui/workout/calendar_section.dart`, `lib/ui/workout/day_sheet.dart`, `lib/ui/workout/weekly_plan_screen.dart`, `lib/ui/workout/milestone_dialog.dart`
- Modify: `lib/data/workout_repo.dart` (add `trainedDayCounts`), `lib/ui/workout/workout_tab.dart` (calendar on top), active-workout finish flow (milestone dialog), `lib/data/providers.dart`
- Test: `test/domain/plan_test.dart`, `test/domain/streak_test.dart`, `test/data/plan_repo_test.dart`, `test/ui/calendar_section_test.dart`

**Interfaces:**
- Consumes: `WorkoutRepo`, `RoutineRepo`, `AppDatabase`, injected clock (`workoutClockProvider`), Workout tab and finish flow from Task 10.
- Produces:
  - Tables: `PlanVersions(id, effectiveFrom DateTime /*local midnight*/)`; `PlanVersionDays(versionId FK cascade, weekday INT 1–7 /*DateTime.monday..sunday*/, planned bool, routineId INT? FK set null)`; `DayOverrides(date DateTime PK /*local midnight*/, kind TEXT 'skip'|'planned', routineId INT? FK set null, freeSkip bool, moved bool default false)`.
  - `class PatternDay { final bool planned; final int? routineId; }`; `class DayOverride { DateTime date; String kind; int? routineId; bool freeSkip; bool moved; }`; `class DayPlan { final DateTime date; final bool planned; final int? routineId; final bool skipped; final bool neutral /*free skip or moved source*/; }` (planned && routineId == null → shown as "Workout").
  - `List<DayPlan> planBetween(DateTime from, DateTime to, {required List<(DateTime, Map<int, PatternDay>)> versions, required Map<DateTime, DayOverride> overrides})` — inclusive local dates; overrides win; a skip ⇒ `planned:false, skipped:true, neutral: freeSkip || moved`.
  - `int freeSkipsLeft(DateTime date, Iterable<DayOverride> overrides)` — 2 minus free (non-moved) skips in `date`'s calendar quarter, floor 0.
  - `enum DayMark { trained, missed, pending, plannedFuture, rest, skippedFree, skippedMissed }`
  - `class StreakResult { final int streak; final bool atRisk; final Map<DateTime, DayMark> marks; }`
  - `StreakResult computeStreak({required List<DayPlan> days, required Map<DateTime, int> trainedCounts, required DateTime asOf})` — rules in Addendum Global Constraints; a non-neutral skip counts as missed; `atRisk` = streak > 0 and (a pending planned day's grace ends on `asOf`, or `asOf` is planned and untrained while the previous planned day is still pending).
  - `bool isMilestone(int streak)`; `int nextMilestone(int streak)`.
  - `WorkoutRepo.trainedDayCounts(DateTime from, DateTime to)` → `Future<Map<DateTime, int>>` (workouts with ≥1 non-warm-up set, keyed by local start date).
  - `PlanRepo(AppDatabase db, DateTime Function() now)`: `currentPattern()`, `setWeeklyPattern(Map<int, PatternDay>)` (new version effective today; replaces one already effective today), `planBetween(from, to)`, `freeSkipsLeft(date)`, `Future<bool> skip(DateTime date)` (returns whether it was free), `moveDay(DateTime from, DateTime to)` (source gets a `skip` override with `moved:true`; target gets `planned` with the source's routine; throws `ArgumentError` if `from` isn't a today/future planned day or `to` is past or already planned), `planOn(DateTime date, int routineId)`, `clearOverride(DateTime date)`, `Stream<void> watchChanges()`.
  - Providers: `planRepoProvider`, `streakProvider` (StreamProvider.autoDispose<StreakResult> as of today), `calendarMonthProvider` (family by month → DayPlans + marks).

- [ ] **Step 1: Write failing pure tests** (`test/domain/plan_test.dart`, `test/domain/streak_test.dart`). Fixtures: `d(n) = DateTime(2026, 11, n)` (Mon 2 … Sun 8, Mon 9); patterns `monWedFri`, `monTue`; helpers `plan(pattern, from, to)` and `planWith(pattern, skips: {date: free}, from, to)` built from `planBetween`.

```dart
test('overrides win over pattern; skip makes day unplanned', () {
  final days = planBetween(d(2), d(8), versions: [(d(1), monWedFri)],
      overrides: {d(4): skipOv(d(4), free: true), d(7): plannedOv(d(7), routineId: 3)});
  expect(days.where((x) => x.planned).map((x) => x.date), [d(2), d(6), d(7)]);
  expect(days.firstWhere((x) => x.date == d(4)).skipped, isTrue);
});
test('pattern change does not rewrite history', () {
  // v1 Mon/Wed/Fri from Nov 1; v2 Sat-only from Nov 5
  final days = planBetween(d(2), d(8), versions: [(d(1), monWedFri), (d(5), satOnly)], overrides: {});
  expect(days.where((x) => x.planned).map((x) => x.date), [d(2), d(4), d(7)]);
});
test('no planned days before first version', () {
  expect(planBetween(d(2), d(8), versions: [(d(6), monWedFri)], overrides: {}).where((x) => x.planned).map((x) => x.date), [d(6)]);
});
test('free skips: 2 per quarter, no carry-over, moves excluded', () {
  expect(freeSkipsLeft(DateTime(2026, 11, 20), [skipOv(DateTime(2026, 10, 5), free: true)]), 1);
  expect(freeSkipsLeft(DateTime(2026, 11, 20), [skipOv(DateTime(2026, 10, 5), free: true), skipOv(DateTime(2026, 11, 1), free: true)]), 0);
  expect(freeSkipsLeft(DateTime(2026, 11, 20), [skipOv(DateTime(2026, 11, 1), free: true, moved: true)]), 2);
  expect(freeSkipsLeft(DateTime(2027, 1, 2), [skipOv(DateTime(2026, 12, 5), free: true)]), 2);
});
test('kept same day and with one-day grace', () {
  final r = computeStreak(days: plan(monWedFri, d(2), d(9)), trainedCounts: {d(2): 1, d(5): 1, d(6): 1}, asOf: d(8));
  expect(r.streak, 3);
});
test('one workout keeps one planned day', () {
  final r = computeStreak(days: plan(monTue, d(2), d(9)), trainedCounts: {d(3): 1}, asOf: d(6));
  expect(r.marks[d(2)], DayMark.missed);
  expect(r.marks[d(3)], DayMark.trained);
  expect(r.streak, 1);
});
test('yesterday is pending, not missed, and streak at risk', () {
  final r = computeStreak(days: plan(monWedFri, d(2), d(7)), trainedCounts: {d(2): 1}, asOf: d(5));
  expect(r.marks[d(4)], DayMark.pending);
  expect(r.streak, 1);
  expect(r.atRisk, isTrue);
});
test('free skips neutral; skip without free counts as missed', () {
  final a = computeStreak(days: planWith(monWedFri, skips: {d(4): true}, from: d(2), to: d(9)), trainedCounts: {d(2): 1, d(6): 1}, asOf: d(8));
  expect(a.streak, 2);
  expect(a.marks[d(4)], DayMark.skippedFree);
  final b = computeStreak(days: planWith(monWedFri, skips: {d(4): false}, from: d(2), to: d(9)), trainedCounts: {d(2): 1, d(6): 1}, asOf: d(8));
  expect(b.streak, 1);
  expect(b.marks[d(4)], DayMark.skippedMissed);
});
test('unplanned workouts do not add to streak', () {
  expect(computeStreak(days: plan(monWedFri, d(2), d(9)), trainedCounts: {d(2): 1, d(3): 1}, asOf: d(4)).streak, 1);
});
test('milestones', () {
  expect([4, 5, 10, 25, 50, 100, 120, 150].map(isMilestone), [false, true, true, true, true, true, false, true]);
  expect(nextMilestone(12), 25);
  expect(nextMilestone(100), 150);
});
```

- [ ] **Step 2:** `flutter test test/domain/plan_test.dart test/domain/streak_test.dart` → FAIL (undefined symbols).
- [ ] **Step 3:** Implement `lib/domain/plan.dart` and `lib/domain/streak.dart` (pure Dart). Matching: first let every planned, non-neutral day claim a workout on its own date; then let each still-unkept planned day claim a leftover workout on the next date; a workout is used at most once. Count back from the latest non-pending planned day to the first missed/`skippedMissed` day; add kept pending days.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5: Failing repo tests** (`test/data/plan_repo_test.dart`, in-memory DB, fixed clock 2026-11-04 10:00): `setWeeklyPattern twice on the same day keeps one version`; `skip uses free skips then non-free` (third skip in the quarter returns false and stores freeSkip false); `moveDay does not consume a free skip` (freeSkipsLeft unchanged; target planned with same routine); `moveDay rejects past target and already-planned target` (ArgumentError); `trainedDayCounts ignores warm-up-only workouts`.
- [ ] **Step 6:** Run → FAIL. **Step 7:** Implement tables, `PlanRepo`, `WorkoutRepo.trainedDayCounts`; regenerate drift code. **Step 8:** Run → PASS.
- [ ] **Step 9: UI.** `CalendarSection` at the top of the Workout tab: streak line "🔥 Streak: N planned workouts in a row" (N=0 → "Start your streak today"); Monday-first month grid with prev/next arrows; marks ✓ trained, ✗ missed/skippedMissed, ● today planned, ○ future planned, with routine name (or "Workout") under the day number; free-skipped days greyed "skip". "Edit weekly plan" → `WeeklyPlanScreen` (Mon–Sun rows, dropdown "Rest" + routines). Day tap → `DaySheet`: past → that day's workouts; today → planned routine Start / Start empty workout; future planned → "Move to…" (date picker disabling past and planned dates) and "Skip" with dialog "Use a free skip (X of 2 left this quarter)" or "No free skips left — this will count as missed"; future rest → "Plan a routine here". Widget test `calendar_section_test.dart`: one trained, one missed, today planned → finds "✓", "✗", "●" and the streak line.
- [ ] **Step 10:** In Task 10's finish flow: after finishing, recompute the streak; if it increased and `isMilestone(streak)`, show `MilestoneDialog` ("🔥 N planned workouts in a row!").
- [ ] **Step 11:** `flutter test` all PASS; `flutter build apk --debug` succeeds. Commit `feat: workout calendar, weekly plan, skips and streak`.

---

### Task 18: Reminder messages and scheduling

**Files:**
- Create: `lib/domain/reminder_facts.dart`, `lib/domain/reminder_messages.dart`, `lib/domain/reminder_schedule.dart`, `lib/platform/reminder_scheduler.dart`, `lib/ui/settings/reminder_settings_section.dart`
- Modify: `lib/data/settings_repo.dart`, `lib/platform/notifications.dart` (port interface, channel, tap handling), `lib/main.dart` (rebuild on start/resume, timezone change), workout start/finish/discard call sites, `PlanRepo` mutation call sites, backup import success path, `lib/data/providers.dart`
- Test: `test/domain/reminder_messages_test.dart`, `test/domain/reminder_schedule_test.dart`, `test/platform/reminder_scheduler_test.dart`, `test/data/settings_repo_test.dart` (extend), `test/ui/reminder_settings_test.dart`

**Interfaces:**
- Consumes: `PlanRepo.planBetween`, `computeStreak`, `nextMilestone` (Task 17); `WorkoutRepo.trainedDayCounts` / `lastSessionSets` / `sessionsForExercise` (Tasks 8, 17); `bestPerSession` (Task 11); `actualSets` + thresholds (Task 7); `formatWeight` + unit setting; shared notifications helper and exact-alarm check (Task 9).
- Produces:
  - `class ReminderSettings { final bool enabled; final List<int> minutesOfDay; static const defaults = ReminderSettings(enabled: true, minutesOfDay: [660, 900, 1080]); }`; `SettingsRepo.reminderSettings()`, `setReminderSettings(ReminderSettings)` (throws `ArgumentError` if a time is < 420 or ≥ 1320 minutes, or times are not strictly ascending, or count ≠ 3), `recentTemplateIds()` / `setRecentTemplateIds(List<String>)` (keeps last 10), `storedTimezone()` / `setStoredTimezone(String)`. Keys `reminders.enabled`, `reminders.times`, `reminders.recent`, `reminders.tz`.
  - `enum ReminderSlot { morning, afternoon, evening, gapNudge }` (times[0..2] → morning/afternoon/evening; gap nudge uses times[0]).
  - `class ReminderFacts { final String? routineName; final String? lastBestSet; final int streak; final int nextMilestone; final bool streakAtRisk; final String? recentPr; final String? neglectedGroup; final int? neglectedDays; final int? daysSinceLastWorkout; }`
  - `enum Fact { routineName, lastBestSet, streak, streakAtRisk, recentPr, neglectedGroup, daysSinceLastWorkout }`
  - `class ReminderTemplate { final String id; final ReminderSlot slot; final Set<Fact> needs; final bool cheeky; final String title; final String Function(ReminderFacts) body; }`; `final List<ReminderTemplate> reminderTemplates` — ≥ 8 morning, ≥ 8 afternoon, ≥ 8 evening (≥ 3 cheeky, ≥ 3 not), ≥ 6 gapNudge; each slot has ≥ 1 template with `needs: {}`; includes the spec's three example lines.
  - `class ReminderMessage { final String templateId; final String title; final String body; }`; `ReminderMessage compose(ReminderSlot slot, ReminderFacts facts, {required List<String> recentIds, required Random rng})` — eligible: slot matches; every `need` present (`streak` needs > 0, `streakAtRisk` needs true); cheeky only if `streak >= 3 || streakAtRisk`; prefer ids not in `recentIds`.
  - `class PlannedReminder { final DateTime at; final ReminderSlot slot; final DateTime forDate; }`; `List<PlannedReminder> buildSchedule({required DateTime now, required List<DayPlan> days /*today..today+27*/, required ReminderSettings settings, required DateTime? lastTrainedDate, required bool workoutStartedToday})` — sorted by `at`, only `at > now`.
  - `Future<ReminderFacts> factsFor(DateTime forDate, {…repos})` — streak via `computeStreak(asOf: forDate)` with current trained counts (i.e. assuming no further workouts); neglected group = tracked group (threshold not off) with most days since last trained, ties → lowest 7-day sets; recent PR = an exercise whose latest session best beats all earlier sessions, within 7 days before `forDate`; last best set of the planned routine's first exercise phrased per set type ("Bench Press 80 kg × 8", "Pull-up 12 reps", "Pull-up +10 kg × 6", "Plank 60 s").
  - `abstract class NotificationsPort { Future<List<int>> pendingIds(); Future<void> cancel(int id); Future<void> schedule(int id, DateTime at, String title, String body, {required String channelId, required bool exact, String? payload}); Future<bool> canScheduleExact(); }` + real adapter over the Task 9 plugin instance.
  - `ReminderScheduler(NotificationsPort port, …repos, DateTime Function() now, Random rng)` with `Future<void> rebuild()` — cancels only pending ids in 1000–1999; if disabled, stops there; otherwise schedules `buildSchedule` results as ids 1000+i on channel `workout_reminders` with payload `'open:workout'`, exact if `canScheduleExact()` else inexact; persists updated recent ids. `reminderSchedulerProvider`; `requestReminderRebuild(Ref)` debounced 500 ms.

- [ ] **Step 1: Failing tests** (`reminder_schedule_test.dart`, `reminder_messages_test.dart`, settings tests). Helper `plan28(from, planned: {dates})` builds 28 `DayPlan`s.

```dart
test('three slots on planned days only, past slots dropped', () {
  final s = buildSchedule(now: DateTime(2026, 11, 4, 12), days: plan28(from: DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 4), DateTime(2026, 11, 6)}),
      settings: ReminderSettings.defaults, lastTrainedDate: DateTime(2026, 11, 3), workoutStartedToday: false);
  expect(s.where((r) => r.forDate == DateTime(2026, 11, 4)).map((r) => r.at.hour), [15, 18]);
  expect(s.where((r) => r.forDate == DateTime(2026, 11, 6)).map((r) => r.at.hour), [11, 15, 18]);
  expect(s.where((r) => r.forDate == DateTime(2026, 11, 5)), isEmpty);
});
test('discarded workout restores todays reminders', () {
  List<PlannedReminder> b(bool started) => buildSchedule(now: DateTime(2026, 11, 4, 12), days: plan28(from: DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 4)}),
      settings: ReminderSettings.defaults, lastTrainedDate: DateTime(2026, 11, 3), workoutStartedToday: started);
  expect(b(true).where((r) => r.forDate == DateTime(2026, 11, 4)), isEmpty);
  expect(b(false).where((r) => r.forDate == DateTime(2026, 11, 4)).length, 2);
});
test('long absence schedules gap nudges', () {
  final s = buildSchedule(now: DateTime(2026, 11, 4, 8), days: plan28(from: DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 8)}),
      settings: ReminderSettings.defaults, lastTrainedDate: DateTime(2026, 11, 1), workoutStartedToday: false);
  final nudges = s.where((r) => r.slot == ReminderSlot.gapNudge);
  expect(nudges.map((r) => r.forDate.day), [5, 15, 22, 29]); // day 7 (Nov 8) is planned → no nudge
  expect(nudges.every((r) => r.at.hour == 11), isTrue);
});
test('disabled → empty schedule', () {
  expect(buildSchedule(now: DateTime(2026, 11, 4, 8), days: plan28(from: DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 4)}),
      settings: const ReminderSettings(enabled: false, minutesOfDay: [660, 900, 1080]), lastTrainedDate: null, workoutStartedToday: false), isEmpty);
});
test('settings reject quiet hours and unordered times', () async {
  expect(() => repo.setReminderSettings(const ReminderSettings(enabled: true, minutesOfDay: [400, 900, 1080])), throwsArgumentError);
  expect(() => repo.setReminderSettings(const ReminderSettings(enabled: true, minutesOfDay: [660, 1320, 1080])), throwsArgumentError);
  expect(await repo.reminderSettings(), ReminderSettings.defaults);
});
test('template pool sizes and safety', () {
  int n(ReminderSlot s) => reminderTemplates.where((t) => t.slot == s).length;
  expect([n(ReminderSlot.morning), n(ReminderSlot.afternoon), n(ReminderSlot.evening)].every((x) => x >= 8), isTrue);
  expect(n(ReminderSlot.gapNudge), greaterThanOrEqualTo(6));
  final banned = RegExp(r'\b(fat|belly|flabby|lazy|ugly|skinny|weight loss|lose weight|body)\b', caseSensitive: false);
  for (final t in reminderTemplates) {
    expect(banned.hasMatch('${t.title} ${t.body(fullFacts)}'), isFalse, reason: t.id);
  }
});
test('cheeky only when streak >= 3 or at risk', () {
  for (var i = 0; i < 50; i++) {
    final m = compose(ReminderSlot.evening, factsWith(streak: 1, atRisk: false), recentIds: const [], rng: Random(i));
    expect(reminderTemplates.firstWhere((t) => t.id == m.templateId).cheeky, isFalse);
  }
});
test('needs respected and recent ids avoided', () {
  final m = compose(ReminderSlot.morning, const ReminderFacts(streak: 0, nextMilestone: 5, streakAtRisk: false), recentIds: const [], rng: Random(1));
  expect(reminderTemplates.firstWhere((t) => t.id == m.templateId).needs, isEmpty);
  final ids = <String>[];
  for (var i = 0; i < 8; i++) {
    ids.add(compose(ReminderSlot.morning, fullFacts, recentIds: ids, rng: Random(i)).templateId);
  }
  expect(ids.toSet().length, 8);
});
```

- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement the settings additions, `reminder_messages.dart` (tone: 11:00 friendly plan, 15:00 nudge, 18:00 cheeky-or-firm last call, warm gap nudges; jokes target the streak and equipment, never the person), `reminder_schedule.dart`, `reminder_facts.dart`. **Step 4:** Run → PASS.
- [ ] **Step 5: Failing scheduler tests** (`test/platform/reminder_scheduler_test.dart`, fake `NotificationsPort`, in-memory DB): `rebuild only cancels reminder id range` (pending [1, 1003, 1500, 2001] → cancelled exactly [1003, 1500]); `rebuild schedules ids from 1000, exact when allowed, inexact otherwise`; `disabled reminders cancel and schedule nothing`; `recent template ids persisted after rebuild (max 10)`.
- [ ] **Step 6:** Run → FAIL. **Step 7:** Implement `NotificationsPort` + adapter, `ReminderScheduler`, channel `workout_reminders` ("Workout reminders", default importance, normal sound), tap payload `'open:workout'` → AppShell switches to the Workout tab. Wire `requestReminderRebuild` into: app start; `AppLifecycleListener.onResume` (also compare the device timezone name with `storedTimezone()`; on change re-init tz, store, rebuild); workout start/finish/discard; every `PlanRepo` mutation call site; reminder settings save; backup import success. **Step 8:** Run → PASS.
- [ ] **Step 9:** Settings → "Reminders" section: on/off switch; three time pickers (06:30 or 22:15 shows "Reminders can't be set between 22:00 and 07:00" and doesn't save; out-of-order times show "Times must be in order"); warning banner with "Fix" (opens the Task 9 checklist) when exact alarms are unavailable. Widget test `reminder_settings_test.dart`: picking 06:30 shows the error and settings stay at defaults.
- [ ] **Step 10:** `flutter test` all PASS; `flutter build apk --debug` succeeds. Commit `feat: motivational workout reminders`.

---

# Addendum 2 — Add exercise to routine from Library

**Spec:** `docs/superpowers/specs/2026-11-22-add-to-routine-design.md` · runs after the final-review fix wave.

### Task 19: "Add to routine" from the exercise detail screen

**Files:**
- Create: `lib/ui/library/add_to_routine_sheet.dart`
- Modify: `lib/ui/library/exercise_detail_screen.dart`, `lib/data/routine_repo.dart` (add `containsExercise`)
- Test: `test/ui/add_to_routine_test.dart`, `test/data/routine_repo_test.dart` (extend)

**Interfaces:**
- Consumes: `RoutineRepo.watchAll/create/addExercise` (Task 6), routine editor screen (Task 6), `Exercise.archived`.
- Produces: `Future<bool> RoutineRepo.containsExercise(int routineId, String exerciseId)`; `Future<void> showAddToRoutineSheet(BuildContext context, WidgetRef ref, Exercise exercise)`.

- [ ] **Step 1: Failing tests**
  - repo: `containsExercise true after addExercise, false otherwise`.
  - widget `adds exercise to chosen routine`: routines "Push Day"(0 items) and "Legs"; open detail of a weightReps exercise → tap "Add to routine" → tap "Push Day" → Push Day has 1 item with targetSets 3, targetReps 10, restSeconds 90; snackbar "Added to Push Day" with "Edit".
  - widget `asks before adding a duplicate`: exercise already in Push Day → dialog "… is already in Push Day. Add again?" → Cancel leaves 1 item; Add again → 2 items.
  - widget `new routine from sheet`: "+ New routine" → name "Pull" → routine Pull exists with the exercise.
  - widget `hidden for archived exercise`: archived custom exercise detail shows no "Add to routine".
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. Snackbar "Edit" pushes the routine editor for that routine. **Step 4:** Run → PASS; full suite; `flutter build apk --debug`.
- [ ] **Step 5:** Commit `feat: add exercise to routine from library`.

---

# Addendum 3 — Controller (gamepad) support

**Spec:** `docs/superpowers/specs/2026-11-22-gamepad-design.md`

### Task 20: Controller buttons on the workout screen + keep screen awake

**Files:**
- Create: `lib/domain/controller_actions.dart`, `lib/ui/workout/controller_input.dart`, `lib/ui/settings/controller_settings_screen.dart`
- Modify: `lib/data/settings_repo.dart`, `lib/domain/workout_session.dart` (`undoLastSet`), `lib/data/workout_repo.dart` (if needed), `lib/ui/workout/active_workout_screen.dart`, `lib/ui/settings/settings_screen.dart`, `pubspec.yaml` (`wakelock_plus`)
- Test: `test/domain/controller_actions_test.dart`, `test/ui/controller_input_test.dart`, `test/ui/controller_settings_test.dart`, `test/domain/workout_session_test.dart` (extend), `test/data/settings_repo_test.dart` (extend)

**Interfaces:**
- Produces:
  - `enum ControllerAction { completeSet, addRest30, skipRest, togglePauseRest, undoLastSet }` with `label`.
  - `class ControllerMapping { final Map<ControllerAction, int /*LogicalKeyboardKey.keyId*/> keys; static final defaults = {completeSet: LogicalKeyboardKey.gameButtonA.keyId, addRest30: LogicalKeyboardKey.gameButtonB.keyId}; ControllerAction? actionFor(int keyId); ControllerMapping assign(ControllerAction a, int keyId) /*removes keyId from any other action*/; ControllerMapping clear(ControllerAction a); }`
  - `SettingsRepo.controllerMapping()` / `setControllerMapping(ControllerMapping)` / `watchControllerMapping()` (key `controller.<action>`; value keyId or `none`).
  - `class ControllerPressFilter { ControllerPressFilter({DateTime Function() now}); bool accept(ControllerAction a); }` — rejects the same action within 600 ms.
  - `Future<bool> WorkoutSession.undoLastSet()` — deletes the most recent set of the current workout, restores current exercise/set position, returns false if none.
  - `ControllerInput` widget wrapping the active workout body: registers a `HardwareKeyboard` handler on mount (KeyDownEvent only, ignores KeyRepeatEvent), unregisters on dispose, maps via `ControllerMapping`, dispatches to the same code paths as the on-screen buttons, gives `HapticFeedback.mediumImpact()` + snackbar. Undo needs a second press within 3 s ("Press again to undo set N").
  - Wakelock: `WakelockPlus.enable()` when the active workout screen mounts, `disable()` on dispose (behind a small `ScreenAwake` interface + provider so tests use a fake).

- [ ] **Step 1: Failing tests**
  - `ControllerMapping`: defaults; `assign` moves a key off another action; `actionFor` unknown key → null.
  - settings repo: mapping round-trip; cleared action persists as none.
  - `ControllerPressFilter`: same action at +300 ms rejected, at +700 ms accepted; different action at +100 ms accepted.
  - `undoLastSet`: after 2 logged sets → 1 row left, currentSetIndex back to 1; with none → false.
  - widget `controller A logs one set and starts rest`: active workout with fakes; simulate `gameButtonA` key down (`simulateKeyDownEvent(LogicalKeyboardKey.gameButtonA)`) → exactly one set row with prefilled values, rest timer running, snackbar shows "logged".
  - widget `double press within 600 ms logs once`.
  - widget `undo needs a second press` (first press → no deletion + prompt; second within 3 s → deleted).
  - widget `keys ignored outside the workout screen` (on Library tab, pressing A logs nothing).
  - widget `wakelock enabled on open and disabled on leave` (fake ScreenAwake).
  - settings widget `learn a button`: tap "Complete set" → press `keyX` → mapping shows keyX for Complete set.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS; full suite; `flutter build apk --debug`.
- [ ] **Step 5:** Add to `docs/device-acceptance-checklist.md`: pair 8BitDo Micro (Android/D-input mode), press A on the workout screen → set logged + rest starts; screen stays on during the workout; try keyboard mode and re-learn the button. Commit `feat: controller buttons and keep-awake during workouts`.

---

# Addendum 4 — "Search on YouTube" (owner request, small; no separate spec)

**Intent:** from an exercise's detail screen, jump to YouTube search results for that exercise to watch technique videos. Only user-initiated network use in the app (opens an external app/browser; the app itself still makes no network calls).

### Task 21: "Search on YouTube" button on exercise detail

**Files:** Modify `lib/ui/library/exercise_detail_screen.dart`, `pubspec.yaml` (`url_launcher`), `android/app/src/main/AndroidManifest.xml` (`<queries>` for `https` VIEW intents, required on Android 11+); Create `lib/ui/library/youtube_link.dart`; Test `test/ui/youtube_link_test.dart`.

**Interfaces:** `Uri youtubeSearchUri(String exerciseName)` → `https://www.youtube.com/results?search_query=<urlencoded name>`; button label exactly **"Search on YouTube"** (with a play/video icon) below the images/instructions, shown for all exercises incl. custom; opens with `launchUrl(uri, mode: LaunchMode.externalApplication)` behind a small `LinkOpener` interface + provider (fake in tests); if it can't open, snackbar "Couldn't open YouTube".

- [ ] **Step 1: Failing tests:** `youtubeSearchUri('Barbell Bench Press')` == `https://www.youtube.com/results?search_query=Barbell+Bench+Press` (or `%20`-encoded — assert via `Uri.queryParameters['search_query'] == 'Barbell Bench Press'` and host `www.youtube.com`, path `/results`); names with `&`/`/` encoded safely; widget: detail screen shows "Search on YouTube", tapping calls the fake opener with that URI; failure → snackbar.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement. **Step 4:** Run → PASS; full suite; `flutter build apk --debug`.
- [ ] **Step 5:** Add a checklist line in `docs/device-acceptance-checklist.md` (tap Search on YouTube → YouTube app opens with results). Commit `feat: search exercise on YouTube`.

---

# Addendum 5 — Exercise popularity

**Spec:** `docs/superpowers/specs/2026-11-22-exercise-popularity-design.md`

### Task 22: Popularity rating, personal usage and "Most popular" sort

**Files:** Create `assets/exercises/popularity.json`, `lib/domain/popularity.dart`; Modify `pubspec.yaml` (asset), `lib/data/workout_repo.dart` (usage counts), `lib/data/settings_repo.dart` (sort choice), `lib/ui/library/exercise_browser.dart` (+ row widget), `lib/data/providers.dart`; Test `test/domain/popularity_test.dart`, `test/data/workout_repo_test.dart` (extend), `test/ui/exercise_browser_sort_test.dart`, `test/assets_manifest_test.dart` (extend).

**Interfaces:**
- `int ruleRating({required String category, required String? equipment, required String? level})` (1–3); `int popularityOf(Exercise e, Map<String,int> curated)` (curated value if present, custom → 3, else rule).
- `enum LibrarySort { popular, alphabetical }`; `SettingsRepo.librarySort()/setLibrarySort()/watchLibrarySort()` (key `library.sort`, default popular).
- `Future<Map<String,int>> WorkoutRepo.usageCounts({required DateTime since})` + `watchUsageCounts(...)` — distinct workouts per exerciseId with ≥1 non-warm-up set, startedAt ≥ since.
- `List<Exercise> sortExercises(List<Exercise> xs, {required LibrarySort sort, required Map<String,int> usage, required Map<String,int> curated})` — popular: usage desc, popularity desc, name (case-insensitive) asc; alphabetical: name asc.
- `curatedPopularityProvider` (FutureProvider loading the asset), `usageCountsProvider` (since = now − 90 days, reactive).

- [ ] **Step 1: Failing tests:**
  - rule: barbell strength intermediate → 3; stretching body only → 2; strongman other → 1; expert barbell → 2; clamp ≥1.
  - popularityOf: curated id → its value; custom → 3; other → rule.
  - sortExercises popular: usage beats stars; stars beat name; ties by name; alphabetical ignores usage.
  - usageCounts: two workouts with bench (one warm-up-only) → 1; a workout 100 days ago not counted; same workout with 3 bench sets counts 1.
  - asset: every id in popularity.json exists in exercises.json; values are 4 or 5; at least 100 entries.
  - widget: Library shows ★ and "Used 2×"; default order puts the used exercise first; switching to A–Z reorders and persists.
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement (curate ids from assets/exercises/exercises.json names). **Step 4:** Run → PASS; full suite; `flutter build apk --debug`.
- [ ] **Step 5:** Commit `feat: exercise popularity and most-popular sort`.

---

# Addendum 6 — Automatic backups & progression hints

**Spec:** `docs/superpowers/specs/2026-11-24-auto-backup-and-progression-design.md` · Task 23 then Task 24 (both touch settings).

### Task 23: Automatic backups to a chosen folder + streaming backup

**Files:** Modify `lib/data/backup.dart` (streaming export/import), `lib/data/settings_repo.dart` (auto-backup keys), `lib/ui/settings/settings_screen.dart` / `lib/ui/settings/backup_actions.dart`, `lib/main.dart` / `lib/app_shell.dart` (start/resume trigger), finish flow; Create `lib/platform/backup_folder.dart` (SAF port + adapter), `lib/data/auto_backup.dart`; `pubspec.yaml` (SAF plugin). Tests: `test/data/auto_backup_test.dart`, `test/data/backup_test.dart` (still green + streaming), `test/ui/auto_backup_settings_test.dart`.

**Interfaces:**
- `abstract class BackupFolder { Future<String?> pick(); Future<bool> hasAccess(String treeUri); Future<List<({String name, String uri})>> list(String treeUri); Future<void> write(String treeUri, String name, File source); Future<void> delete(String docUri); }` + real adapter + `backupFolderProvider`.
- Settings keys: `autobackup.enabled`, `autobackup.treeUri`, `autobackup.lastSuccess` (ISO), `autobackup.lastError`.
- `class AutoBackup { Future<AutoBackupResult> runIfDue({required DateTime now}); }` — due if enabled && treeUri set && (lastSuccess null || now − lastSuccess ≥ 7 days); exports to a temp file (existing `exportBackup`), writes `record-to-fit-auto-YYYY-MM-DD.zip`, prunes auto files beyond the newest 5 (match prefix `record-to-fit-auto-` only), records lastSuccess / clears lastError; on any error records lastError and returns failure. Single-flight (concurrent calls share one run). `requestAutoBackup(Ref)` debounced, called on start/resume and after workout finish.
- `exportBackup` / `importBackup` stream entries (no whole-archive bytes in memory): use the archive package's file-based encoder/`InputFileStream`/`OutputFileStream` (check current API).

- [ ] **Step 1 failing tests:** not due within 7 days; due at 7 days; due when never; disabled/no folder → not run; writes file with dated name; prunes to 5 keeping newest and leaves unrelated files; write failure → lastError set, lastSuccess unchanged; concurrent calls → one write; settings shows "Last backup: 3 days ago" and the failure banner with Fix; streaming export/import round-trip of a backup with 50 photos (generated small files) still passes existing backup tests.
- [ ] **Step 2–4:** RED → implement → GREEN; full suite; `flutter build apk --debug`; Android manifest/plugin setup per plugin README.
- [ ] **Step 5:** checklist line (choose a Drive-synced folder, open app, file appears; revoke → banner). Commit `feat: automatic backups to a chosen folder`.

### Task 24: Progression hints

**Files:** Modify `lib/domain/prefill.dart`, `lib/domain/workout_session.dart` / active workout screen + set entry hint line, `lib/data/settings_repo.dart`, `lib/ui/settings/settings_screen.dart`; Tests `test/domain/prefill_test.dart` (extend), `test/ui/progression_hint_test.dart`, settings tests.

**Interfaces:**
- `class ProgressionSettings { final bool enabled; final double weightStepKg; static const defaults = ProgressionSettings(enabled: true, weightStepKg: 2.5); }`; SettingsRepo keys `progression.enabled`, `progression.stepKg` (lb users see/enter 5 lb ↔ 2.26796 kg stored; default for lb = 5 lb).
- `class ProgressionHint { final String text; }`; `({SetValues values, ProgressionHint? hint}) prefillWithProgression({required int setIndex, required List<WorkoutSet> lastSession, required RoutineExercise? target, required SetType type, required ProgressionSettings settings, required WeightUnit unit})` — condition and steps exactly per spec; otherwise delegates to existing `prefillFor` with hint null.

- [ ] **Step 1 failing tests:** hit 3×10 at 80 kg → 82.5 kg + hint "↑ +2.5 kg — you hit 3 × 10 last time"; one set 9 reps → 80 kg, no hint; only 2 of 3 target sets done → no hint; no routine target → no hint; bodyweight 3×12 hit → 13 reps; timed 3×30 s hit → 35 s; assisted 20 kg hit → 17.5 kg (floor 0); lb user step 5 lb; disabled → no hint; warm-ups ignored; widget: hint text shown on the active screen and controller A logs 82.5.
- [ ] **Step 2–4:** RED → implement → GREEN; full suite; debug build.
- [ ] **Step 5:** Commit `feat: progression hints`.

---

# Addendum 7 — Workout screen, live notification & library categories

**Spec:** `docs/superpowers/specs/2026-11-26-workout-screen-and-library-design.md` (incl. "Settled after builder review"). Order: Task 25 → 26 → 27.

### Task 25: Library categories, Warm-up / Cool-down tags and chips

**Files:** Create `tool/gen_routine_phase.dart` (one-off rule generator), `assets/exercises/routine_phase.json`, `lib/domain/routine_phase.dart`; Modify `lib/domain/exercise_filter.dart`, `lib/ui/library/exercise_browser.dart`, `lib/data/providers.dart`, `pubspec.yaml`; Tests `test/domain/routine_phase_test.dart`, `test/domain/exercise_filter_test.dart`, `test/ui/exercise_browser_phase_test.dart`, `test/assets_manifest_test.dart`.

**Interfaces:** `enum RoutinePhase { warmup, cooldown }`; `Set<RoutinePhase> phasesFor(String exerciseId, Map<String, Set<RoutinePhase>> tags)`; `routinePhaseTagsProvider` (asset loader); `ExerciseFilter` gains `Set<RoutinePhase> phases` (empty = off) and default `categories` = all categories; `bool matches(Exercise e, {Map<String, Set<RoutinePhase>> tags})` — phases non-empty ⇒ exercise must have any selected phase, and the category filter is ignored; otherwise unchanged. Category label helper `categoryLabel(String)` ("Strength", "Stretching", "Plyometrics", "Cardio", "Powerlifting", "Olympic weightlifting", "Strongman").

- [ ] **Step 1 failing tests:** default filter shows stretching and cardio; phase chip Warm-up shows all cardio + tagged dynamic moves and hides untagged; both chips = union; chip overrides category deselection; chip ANDs with search/muscle; custom exercises hidden while a chip is on; asset: every id exists in exercises.json, values ⊆ {warmup,cooldown}, every cardio id has warmup, ≥ 80 cooldown entries; row shows "Stretching · Cool-down".
- [ ] **Step 2–4:** RED → generate the tag list with the rule (warm-up keywords: circles, swing, rotation, jumping jack, high knee, march, skip, dynamic, walk, jog, butt kick, inchworm, world's greatest; all cardio → warmup; stretching default → cooldown; SMR/foam → cooldown), hand-check obvious misfits, commit the JSON → implement → GREEN; full suite; debug build.
- [ ] **Step 5:** Commit `feat: library categories and warm-up/cool-down filters`.

### Task 26: How-to card, rest lock, workout clock, persisted rest

**Files:** Modify `lib/ui/workout/active_workout_screen.dart`, `lib/ui/workout/rest_controller.dart`, `lib/ui/workout/controller_input.dart`, `lib/domain/workout_session.dart` (if needed), `lib/data/settings_repo.dart` or workout persistence for rest state; Create `lib/ui/workout/how_to_card.dart`; reuse Library detail pieces (images, instructions, Search on YouTube via `linkOpenerProvider`). Tests `test/ui/rest_lock_test.dart`, `test/ui/how_to_card_test.dart`, `test/ui/rest_controller_test.dart` (extend), controller tests (extend).

**Interfaces:**
- `RestState` exposes `bool isResting(DateTime now)` = active && (paused || endsAt > now); rest ends itself when `now ≥ endsAt` (no tap); evaluated on the 1 s ticker and on app resume.
- Rest persistence: `RestController` saves `{workoutId, endsAt | pausedRemainingMs}` on every change (SettingsRepo key `rest.current`, JSON) and restores it in `resume(workoutId)`; cleared on cancel/skip/finish/discard.
- No rest after the last planned set of the whole workout (show Finish).
- `HowToCard(exercise)` — pictures, instructions, "Search on YouTube"; expanded on the first set of each exercise, collapsed afterwards; manual toggle kept for the rest of the workout (in-memory map exerciseId → expanded).
- Workout clock text `⏱ mm:ss` / `h:mm:ss` from `Workout.startedAt`.
- Controller: Complete set ignored while resting → snackbar "Resting — 1:24 left".

- [ ] **Step 1 failing tests:** after Done the weight/reps fields are disabled and Done is hidden; after rest elapses (fake clock) they're enabled with pre-filled values; Skip unlocks; rest 0 s → no lock; warm-up set locks; last planned set of the workout → no rest, Finish shown; controller A during rest logs nothing and shows "Resting —"; app restart mid-rest (new container, same DB/settings) restores remaining rest and lock; restart after rest end → unlocked; clock shows elapsed from startedAt; How-to card expanded on set 1, collapsed on set 2, toggle persists; YouTube button opens the fake opener; skip/switch exercise still possible during rest.
- [ ] **Step 2–4:** RED → implement → GREEN; full suite; debug build.
- [ ] **Step 5:** Commit `feat: rest lock, workout clock and how-to card`.

### Task 27: Live ticking notification

**Files:** Modify `lib/platform/workout_service.dart` (and/or move to `flutter_local_notifications` foreground service), `lib/ui/workout/rest_controller.dart` / active screen call sites, `android/app/src/main/AndroidManifest.xml` if the service changes; Tests `test/platform/workout_notification_test.dart`.

**Interfaces:** `WorkoutService.show(WorkoutNotice notice)` where `sealed class WorkoutNotice` = `RestCountdown(endsAt, nextLabel)` | `RestPaused(remaining, nextLabel)` | `WorkoutClock(startedAt, label)`; a pure `NotificationContent contentFor(WorkoutNotice n)` (title, body, usesChronometer, countDown, whenEpochMs) unit-tested; called on every rest/set/exercise change; notification id 500, tap opens the workout screen.

- [ ] **Step 1:** Spike: check in the pub cache whether `flutter_foreground_task` can set chronometer/when/countdown on its notification. If not, plan the move to `flutter_local_notifications` `AndroidFlutterLocalNotificationsPlugin.startForegroundService` (foregroundServiceTypes specialUse, ongoing, id 500, same channel) and remove the old service cleanly (manifest entries, permissions kept). Record the decision in the report.
- [ ] **Step 2 failing tests:** `contentFor(RestCountdown)` → usesChronometer true, countDown true, when = endsAt, title "Rest", body "Next: Bench Press · set 3 of 4"; `RestPaused` → no chronometer, body "Rest paused · 0:45 left"; `WorkoutClock` → chronometer count-up from startedAt, body "Bench Press · set 2 of 4"; ad-hoc → "Next: Bench Press"; fake service receives the right notice on rest start, +30 s, pause, skip, set logged, finish (stop).
- [ ] **Step 3–4:** RED → implement → GREEN; full suite; release-style `flutter build apk --debug`; check the merged manifest.
- [ ] **Step 5:** Checklist lines (start rest, switch to YouTube, pull down shade → countdown ticking; lock screen shows it; pause shows static text). Commit `feat: live ticking workout notification`.

---

# Addendum 8 — Exercise queue strip

**Spec:** `docs/superpowers/specs/2026-11-26-exercise-queue-design.md`

### Task 28: Now / Next queue strip + full queue sheet

**Files:** Create `lib/ui/workout/exercise_queue.dart`; Modify `lib/domain/workout_session.dart` (expose `int? nextUnfinishedAfter(WorkoutSessionState s)` used by both advance and the strip), `lib/ui/workout/active_workout_screen.dart`; Tests `test/domain/workout_session_test.dart` (extend), `test/ui/exercise_queue_test.dart`.

- [ ] **Step 1 failing tests:** `nextUnfinishedAfter`: middle → next; skips finished; wraps to earlier unfinished; current is the only unfinished → null; all finished → null. Widget: strip shows Now name + "set 2 of 4" and Next name + "3 sets × 10"; last unfinished → "Last exercise 🏁"; all finished → no strip; tap Next → current exercise changes (also during rest, fields stay locked); expand → sheet lists all exercises with ✓ for finished and tapping a row goes to it.
- [ ] **Step 2–4:** RED → implement (advance logic in the session must use the same function — refactor, existing session tests stay green) → GREEN; full suite; debug build.
- [ ] **Step 5:** Commit `feat: exercise queue on the workout screen`.

---

# Addendum 9 — Big timer notification

**Spec:** `docs/superpowers/specs/2026-11-26-big-timer-notification-design.md`

### Task 29: Custom big-timer workout notification + lock-screen visibility

**Files:** Create `android/app/src/main/kotlin/.../WorkoutNotificationChannel.kt` (+ register in `MainActivity`), `android/app/src/main/res/layout/notification_workout_small.xml`, `notification_workout_big.xml`; Modify `lib/platform/workout_service.dart` (port update → method channel; keep start via plugin), `lib/platform/notifications.dart` (channel lockscreenVisibility public), README (first-run lock-screen step), `docs/device-acceptance-checklist.md`; Tests `test/platform/workout_notification_test.dart` (extend: method-channel payload for countdown / count-up / paused), and a pure Dart `Map<String,Object?> nativePayloadFor(NotificationContent c)` test.

- [ ] **Step 1 failing tests:** `nativePayloadFor` for RestCountdown → `{mode:'countdown', targetEpochMs: endsAt, title, body}`; WorkoutClock → `{mode:'countup', targetEpochMs: startedAt, …}`; RestPaused → `{mode:'static', bigText:'0:45 paused', …}`; update path calls the method channel (mock `TestDefaultBinaryMessenger`) and never startForegroundService; start path unchanged; delayed re-send uses the native update.
- [ ] **Step 2–4:** RED → implement Kotlin (Chronometer base conversion; `setVisibility(VISIBILITY_PUBLIC)`; ongoing; `setOnlyAlertOnce`; small icon same as plugin's; contentIntent launches MainActivity with `FLAG_ACTIVITY_SINGLE_TOP`) → GREEN; full suite; `flutter build apk --debug`; check merged manifest unchanged except as needed.
- [ ] **Step 5:** README + checklist lines (big timer visible in shade and lock screen, ticking while in YouTube, paused shows static). Commit `feat: big timer in the workout notification`.

---

# Addendum 10 — No workout clock in the notification (owner request, small)

### Task 30: Between sets the notification shows "GO" text instead of the workout clock

**Intent:** owner doesn't want total workout time in the notification once rest is over. In-app header clock stays.

**Change:** replace `WorkoutClock` notice with `ReadyForSet(label, setText)` (or repurpose): native payload `mode: 'static'`, big text `GO · Set 3 of 4` (ad-hoc / no planned count: `GO`), line = exercise name (`Bench Press`); no chronometer. Applies whenever not resting (workout start, after rest end, after Skip, between exercises). RestCountdown / RestPaused unchanged.

**Files:** `lib/platform/workout_service.dart`, `lib/ui/workout/workout_notice_sync.dart` (`noticeFor`), Kotlin only if static mode needs it, tests `test/platform/workout_notification_test.dart`, checklist line.

- [ ] **Step 1 failing tests:** `noticeFor` when not resting → ReadyForSet with set text "Set 3 of 4" and label "Bench Press"; ad-hoc → "GO" only; `contentFor`/`nativePayloadFor` → mode static, bigText "GO · Set 3 of 4", line "Bench Press", no chronometer fields; rest end (expireIfDue) switches countdown → ReadyForSet.
- [ ] **Step 2–4:** RED → implement → GREEN; full suite; debug build. **Step 5:** checklist + commit `feat: notification shows next set instead of workout time`.

---

# Addendum 11 — Reliable rest-end alert (owner device reports)

**Owner evidence (2026-11-26, OPPO/ColorOS 16):** "Rest over" appears but (a) no vibration/sound when the phone is unlocked (locked: vibrates), (b) arrives ~15 s late, (c) a new "Rest over" doesn't replace/re-alert when an older one is still shown.
**Root-cause hypotheses:** (a) OS suppresses alerts while in use (ColorOS live/timer handling or Android 16 cooldown) → app-side alert; (b) `exactAllowWhileIdle` still aligned by ColorOS → use `AndroidScheduleMode.alarmClock` (setAlarmClock, never deferred); (c) same id 1 re-posted as an update of a still-visible notification → no fresh alert → cancel the displayed "Rest over" when a new rest starts / a set is logged / rest skipped, and auto-dismiss it after 2 min (`timeoutAfter`).

### Task 31: Rest-end alert: alarm-clock scheduling, fresh notification, in-app vibrate + sound

**Files:** Modify `lib/platform/rest_alarm.dart` (alarmClock mode; `timeoutAfter: 120000`; `clearShown()`), `lib/ui/workout/rest_controller.dart` (on start → clear the shown "Rest over" before scheduling; on rest end detected in-app → trigger in-app alert), active workout screen / Done path (clear shown "Rest over" when a set is logged), Kotlin `WorkoutNotificationChannel.kt` or a new `RestAlertChannel.kt` (method `restEndAlert`: if `!KeyguardManager.isKeyguardLocked` → Vibrator pattern ~[0,400,200,400,200,600] with `VibrationAttributes.USAGE_ALARM` (API 33+; AudioAttributes usage alarm fallback) and play the default alarm/notification sound once via `RingtoneManager` with alarm audio attributes, ≤ 3 s), Dart port `RestEndAlert` + provider (fake in tests). Tests: `test/ui/rest_controller_test.dart` (extend), `test/platform/rest_alarm_test.dart` (schedule mode + details), checklist.

- [ ] **Step 1 failing tests:** rest_alarm schedules with `AndroidScheduleMode.alarmClock` and `timeoutAfter` 120000 (inspect details via a plugin seam/fake); starting a rest calls `clearShown()` before `scheduleAt`; logging a set calls `clearShown()`; skip calls `cancel()` (existing) and `clearShown()`; when the rest ends while the app process runs (expireIfDue/tick) the in-app `RestEndAlert.fire()` is called exactly once per rest (not again on later ticks, not on restore of an already-ended rest, not after Skip); the alert port is never called in tests unless faked.
- [ ] **Step 2–4:** RED → implement (Kotlin compiles in `flutter build apk --debug`; keep the VIBRATE permission; no new permissions) → GREEN; full suite.
- [ ] **Step 5:** README note (alarm-clock icon shows during rest); checklist lines (unlocked rest end → buzz + short sound; locked → notification buzz only; Rest over arrives on time; second rest's Rest over pops up fresh). Commit `fix: on-time rest-end alarm with in-app vibration and sound`.

---

# Addendum 12 — Time-based cardio (owner request, approved 2026-11-27)

**Intent:** cardio exercises were defaulting to weight × reps (rule: everything not plank/hold/assisted/body-only). Log cardio by time; make long durations easy to enter and read. No distance.

### Task 32: Cardio → timed, min/sec entry, duration formatting, migration

**Files:** `lib/domain/set_type.dart` (`defaultSetTypeFor({name, equipment, category})`: category `cardio` → timed, checked first), `lib/data/seed.dart` (pass category), a one-time migration (settings flag `migration.cardioTimed.v1`; library exercises with category cardio AND setType weightReps → timed; never touches custom exercises or other set types), `lib/ui/workout/set_entry.dart` (timed: two fields min / sec + ±30 s; validation 0–59 sec, total > 0), `lib/domain/units.dart` or new `lib/domain/duration_format.dart` (`String formatDuration(int seconds)` → "45 s" below 60, "m:ss" from 60, "h:mm:ss" from 3600), all timed displays (last-time text, history/detail, best-set label "60 s"→ formatDuration, routine summary, queue Next text, notification set text if it shows seconds), routine editor timed target entry (min/sec), `lib/data/routine_repo.dart` addExercise default for cardio: targetSets 1, targetSeconds 600, restSeconds 60; `lib/domain/prefill.dart` progression: no hint for cardio category (planks keep +5 s).
**Tests:** set_type (cardio → timed even with equipment machine), migration (cardio weightReps → timed; cardio bodyweightReps untouched; strength untouched; runs once), formatDuration cases (0? → "0 s", 45 → "45 s", 60 → "1:00", 605 → "10:05", 3725 → "1:02:05"), SetEntry timed min/sec input → seconds and invalid sec 75 rejected, routine add cardio defaults, progression no hint for cardio but hint for plank, display strings updated (existing tests expecting "60 s"-style labels for ≥60 s values updated — list them in the report).
- [ ] RED → implement → GREEN; full suite; debug build; checklist line; commit `feat: time-based cardio with min/sec entry`.

---

# Addendum 13 — Routine colours in the calendar (owner request, approved 2026-11-27)

### Task 33: Per-routine colours; coloured calendar marks; legend; colour dots

**Design (approved):** palette of 8 distinct colours readable in light and dark themes; new routines get the next unused colour (lowest palette index not used by an existing routine; wrap when all used); editable in the routine editor (row of 8 swatches under the name). Stored in SettingsRepo key `routine.color.<routineId>` = palette index (no DB schema change); missing key → auto-assign deterministically (by routine id order) and persist. Calendar marks use the routine's colour: trained = filled circle + ✓; future planned = outline; today planned = outline + dot; missed = outline + red ✗; free skip / moved = greyed (unchanged); trained without a routine (empty workout) = neutral grey filled. Legend under the month lists only routines present in the visible month ("● Push ● Pull ● Legs"). Colour dot next to routine names in the Routines list and in the exercise queue strip. Backup includes the colour settings automatically (settings table).

**Files:** Create `lib/domain/routine_colors.dart` (palette, `int autoColorIndex(Set<int> used)`), `lib/ui/routines/color_swatch_row.dart`; Modify `lib/data/settings_repo.dart` (`routineColorIndex(id)`, `setRoutineColorIndex`, `watchRoutineColors()` → Map<int,int>), `lib/data/routine_repo.dart` (assign colour on create), `lib/ui/workout/calendar_section.dart`, `lib/ui/routines/routines_screen.dart`, `lib/ui/routines/routine_editor_screen.dart`, `lib/ui/workout/exercise_queue.dart`, providers. Calendar needs to know which routine each trained day used — use the workout's routineId (via trainedDayCounts or a small query returning routine ids per day; if several workouts in a day, use the first by start time).
**Tests:** autoColorIndex (lowest unused; wrap); create routine persists a colour; editor swatch change persists; calendar cell for trained day uses routine colour, missed shows red ✗ with routine-colour outline, empty-workout day is grey; legend lists only routines in the month; contrast sanity: palette has 8 unique colours.
- [ ] RED → implement → GREEN; full suite; debug build; checklist line; commit `feat: routine colours in the calendar`.

---

# Addendum 14 — Green completed days (owner request, 2026-11-27)

### Task 34: Completed workouts never grey; colours assigned at startup

**Root cause (controller investigation):** `calendar_section.dart:251` falls back to `neutralMarkColor` (grey) when the trained day's routine has no colour. Colours for pre-existing routines are only auto-assigned in `RoutineRepo._loadAll` (`watchAll`), i.e. when the Routines tab first loads — so on the Workout tab (default) routines created before Task 33 have no colour and their trained days render grey. Empty (routine-less) workouts are grey by design.
**Change:** (1) call the colour auto-assignment once at app start (main.dart after migrations; idempotent, transactional, insertOrIgnore — reuse `_ensureColors` via a public `ensureRoutineColors()`); (2) trained days with no routine colour (empty workouts, deleted routines) use a green success colour (e.g. Material green 600, `trainedFallbackColor`) instead of grey; keep the legend unchanged (empty workouts not listed). Planned/missed fallbacks unchanged.
**Tests:** startup ensure assigns colours to routines lacking them without touching existing; calendar trained cell for an empty workout uses the green fallback; trained cell for a routine created before colours existed shows its auto colour without visiting the Routines screen.
- [ ] RED → implement → GREEN; full suite; commit `fix: completed calendar days are green, colours assigned at startup`.

---

# Addendum 15 — Routine editor thumbnails & picker preview (owner request, 2026-11-29)

### Task 35: Thumbnails in Edit routine; picker opens the exercise page with "Add to routine"

**Change:**
1. Routine editor item rows show the exercise's first image as a leading thumbnail (same size/style as the Library rows, `ExerciseImage` with small cacheWidth; placeholder icon if no image).
2. Exercise picker (routine editor "Add exercise"): tapping a row opens the exercise detail page (reuse the Library `ExerciseDetailScreen` content: images, muscles, equipment, instructions, Search on YouTube, progress chart) in a picker mode whose primary action is a bottom "Add to routine" button that adds to the routine being edited via `RoutineRepo.addExercise` (same defaults). Duplicate in this routine → existing confirm "<Exercise> is already in <Routine>. Add again?". After adding: pop back to the picker list (picker stays open) with snackbar "Added <Exercise>"; the picker's back/close returns to the editor. In picker mode the detail's own generic "Add to routine" (routine chooser sheet) is hidden so there is exactly one add action.
**Files:** `lib/ui/routines/routine_editor_screen.dart`, `lib/ui/routines/exercise_picker.dart`, `lib/ui/library/exercise_detail_screen.dart` (picker mode param), tests `test/ui/routine_editor_thumbnails_test.dart`, `test/ui/exercise_picker_preview_test.dart`; update existing picker tests that assumed tap = immediate add.
**Tests:** editor row shows an `ExerciseImage` for each item; picker tap opens detail (instructions visible) and adds nothing; "Add to routine" adds one item and returns to the picker with the snackbar; duplicate confirm Cancel adds nothing / Add again adds a second; adding two exercises in a row then back → routine has both; generic routine-chooser button absent in picker mode.
- [ ] RED → implement → GREEN; full suite; commit `feat: routine editor thumbnails and exercise preview before adding`.

---

# Addendum 16 — Estimated routine duration (owner request, 2026-11-29)

### Task 36: "≈ 42 min" routine estimate

**Rule:** per routine item: work = targetSets × (timed ? targetSeconds : setSeconds) where setSeconds = Settings "Time per set" (default 30 s, key `estimate.setSeconds`, range 5–300 s); rest = targetSets × restSeconds, except the last set of the last item has no rest. Total rounded to nearest minute; format "≈ 42 min", "≈ 1 h 05 min"; 0 items → no estimate. Warm-ups not counted (routines have none).
**Files:** Create `lib/domain/routine_estimate.dart` (`int estimateRoutineSeconds(List<EstimateItem> items, {required int setSeconds})`, `String formatEstimate(int seconds)`); Modify `lib/data/settings_repo.dart` (setSeconds get/set/watch), routine editor header ("≈ 42 min · 6 exercises · 20 sets", live), routines list subtitle, calendar day sheet planned line ("Push Day · ≈ 42 min"), Settings screen (Time per set: dialog in seconds, validated 5–300).
**Tests:** estimate: example Bench 4×8 rest 120 as only item = 4×30 + 3×120 = 480 s → "≈ 8 min"; two items (4×8 r120, 3×10 r90) = (120+480)+(90+180) = 870 → "≈ 15 min" (rounding 14.5→15); timed 1×600 r60 single = 600; custom setSeconds 45; empty → null; format 3900 s → "≈ 1 h 05 min"; editor header updates when sets change; routines list shows estimate; settings validation.
- [ ] RED → implement → GREEN; full suite; commit `feat: estimated routine duration`.

---

# Addendum 17 — Fitness components radar

**Spec:** `docs/superpowers/specs/2026-11-29-fitness-radar-design.md` (incl. "Settled after builder review"). Order: Task 37 → Task 38.

### Task 37: Body profile, Neck measurement, measurement roles, body fat estimate

**Files:** Create `lib/domain/body_fat.dart` (`double? navyBodyFat({required Sex sex, required double heightCm, required double waistCm, required double neckCm, double? hipCm})`, `enum Sex { male, female }`), `lib/data/body_profile_migration.dart` (one-time, idempotent: map roles from seeded types by name case-insensitively; create "Neck" cm type if none named Neck; settings flag), `lib/ui/settings/body_profile_screen.dart`; Modify `lib/data/settings_repo.dart` (sex, heightCm, role map get/set/watch: keys `profile.sex`, `profile.heightCm`, `measurement.role.waist|hips|neck`), `lib/data/measurement_repo.dart` (`Future<List<(DateTime day, double pct)>> bodyFatSeries({Sex, heightCm, roles})` — per local day with all needed entries, latest per type per day; inactive types included), Progress → Measurements: derived "Body fat (est.)" chart row (read-only), Settings: "Body profile" tile, main.dart startup (bestEffort migration).
**Tests:** navy formula against reference values (male: height 178 cm, waist 86 cm, neck 38 cm → ≈ 17.5 % ±0.5; female: 165/71/34/hip 97 → ≈ 26.6 % ±0.5 — compute precisely in the test from the formula with cm→inch conversion and assert to 0.01), waist ≤ neck → null, clamp 2–60; migration maps roles and creates Neck once, skips if "neck" exists, idempotent; renamed waist type keeps role; bodyFatSeries uses latest per day and skips days missing an input; Body profile screen saves sex/height (height validated 100–250 cm) and role pickers.
- [ ] RED → implement → GREEN; full suite; commit `feat: body profile and estimated body fat`.

### Task 38: Fitness levels engine + radar screen

**Files:** Create `lib/domain/fitness_levels.dart` (pure: `enum FitnessComponent { strength, endurance, cardio, flexibility, bodyFat }`; `class ComponentLevel { int? level; int? daysSinceActivity; bool stale; String? reason }`; `Map<FitnessComponent, ComponentLevel> computeLevels({required DateTime asOf, required List<LoggedSetFull> sets, required List<(DateTime, double)> bodyFat, required Map<String, Set<RoutinePhase>> phaseTags})` implementing the spec's windows, anchor/decay, per-axis metrics and "Not enough data yet"), `lib/ui/progress/fitness_profile_screen.dart` (fl_chart RadarChart: current polygon + faint one-month-ago outline from `computeLevels(asOf: today−30)`; axis labels with level or "—"; ⏳ badges; tap axis → bottom sheet "what counts" + now vs 3 months ago numbers; "Set up body profile" prompt when missing), Progress tab tile "Fitness profile"; a data provider gathering sets (≥ 150 days) via WorkoutRepo + bodyFatSeries.
**Tests (pure, fixed dates):** strength +20 % e1RM → level 60; −50 % → 25; exercise only in one window ignored; endurance weight floor (more reps at lower weight → no improvement), bodyweight reps, plank hold; cardio minutes/week; flexibility incl. cooldown-tagged and rep sets = 30 s; body fat inverse (lower % → >50); not enough data cases; decay: last set 21 days ago → level − 5; 35 days → − 15; anchored windows keep lapsed level (not 50); one-month-ago outline uses asOf − 30; overlap (12-rep heavy set feeds strength and endurance). Widget: radar renders five axes, "Not enough data yet" label, ⏳ badge, body-profile prompt.
- [ ] RED → implement → GREEN; full suite; checklist line; commit `feat: fitness components radar`.

---

# Addendum 18 — Body fat from three sources (owner approved 2026-11-29)

### Task 39: Body fat axis: entered % → Navy estimate → waist proxy

**Rule:** sources in priority order: (1) entered "Body fat %" measurement (new default type, unit '%', added via idempotent migration with role key `measurement.role.bodyfat`, skip if a type named "Body fat %" / "Body fat" exists → map it); (2) Navy estimate (Task 37); (3) waist cm trend (lower waist → higher level). The axis uses the **highest-priority source that has a value in both windows** (now = most recent in last 28 days of asOf; base = most recent in days −118…−90); level = 50 + 50 × (base − now)/base, clamped 0–100; stale ("⏳ measure again") when that source's latest entry is > 14 days old; none available in both windows → "Not enough data yet" (or "Set up body profile" only if no source could ever work: no profile AND no entered % AND no waist). Tile/detail shows the source: "from body fat %", "from tape estimate", "from waist size". Measurements screen shows the entered "Body fat %" as a normal measurement type (editable) alongside the read-only "Body fat (est.)".
**Files:** `lib/domain/fitness_levels.dart` (body-fat input becomes a list of typed series; pure source selection), `lib/ui/progress/fitness_providers.dart`, fitness screen labels, `lib/data/body_profile_migration.dart` or a new migration (v2 flag), `lib/data/measurement_repo.dart` (series by role), settings role key, Body profile screen role picker for body fat %.
**Tests:** source priority; mixed availability (entered % only now → falls back to Navy for both windows); waist-only proxy; stale per source; label; migration idempotent/skip-existing.
- [ ] RED → implement → GREEN; full suite; commit `feat: body fat axis from entered %, tape estimate or waist`.

---

# Addendum 19 — Muscle analysis & achievements

**Spec:** `docs/superpowers/specs/2026-11-29-muscle-analysis-and-achievements-design.md`. Order: Task 40 → 41 → 42 → 43 (after Task 39).

### Task 40: Body map widget (own vector art)
Create `lib/ui/common/body_map.dart`: `BodyMap({required BodySide side, required Map<Muscle, double> intensity /*0..1*/, Muscle? highlight, double height})` drawing a simplified, original front and back human figure with a region per Muscle (front: chest, shoulders, biceps, forearms, abdominals, quadriceps, adductors, abductors(hip), calves(front), neck; back: traps, lats, middle back, lower back, shoulders(rear), triceps, glutes, hamstrings, calves, forearms). `BodySide sideFor(Muscle m)`. Paths in a 100×220 design space scaled to height; base fill from theme; intensity → 5-step accent ramp; highlight → full accent. Golden-free widget tests: each Muscle maps to ≥ 1 region on its side; painting at various sizes doesn't throw; highlight changes paint for that region (inspect via a `regionsFor(side)` data API). Commit `feat: body map figure`.

### Task 41: Overview chart + muscle volume screen
Create `lib/domain/muscle_volume.dart` (pure: per-muscle kg/sets for a period with primary 1 / secondary 0.5, warm-ups excluded; weekly buckets of volume/duration/workouts), `lib/ui/progress/overview_screen.dart` (period 3M/6M/Year/All, metric toggle, fl_chart BarChart, current week highlighted, header, "This week" BodyMap front+back with intensity), `lib/ui/progress/muscle_volume_screen.dart` (period This week / Last 4 weeks / Last 3 months; rows with BodyMap mini (highlight), kg bar + sets bar scaled to top; tap → exercise breakdown), Progress tab tiles. Tests: crediting math, weekly buckets (Monday-start, local), duration from finished workouts, kg in lb unit, list sort, tap breakdown. Commit `feat: training overview and muscle volume`.

### Task 42: Achievements engine
Create `lib/domain/achievements.dart` (catalogue of ids/titles/groups/tiers/thresholds; pure `evaluate(history) → Map<id, (progress 0..1, label, earnedOn DateTime?)>` computing earned dates from history per spec), persistence in SettingsRepo (`achievement.<id>`), `AchievementService.checkAfterWorkout()` returning newly unlocked ids (stores dates; never revokes), first-run backfill. Tests per achievement family with fixed histories, earned-date correctness, never-revoked, body-weight-relative hidden without body weight. Commit `feat: achievements engine`.

### Task 43: Achievements screen + unlock card
Progress → Achievements grid (groups, tier colours, earned date / progress), finish-flow celebration card listing new unlocks (after streak milestone dialog if both), widget tests. Commit `feat: achievements screen`.

---

# Addendum 20 — Grid library & richer exercise charts (owner approved 2026-11-29)

Execution order now: 39 → 40 → 41 → 44 → 45 → 42 → 43.

### Task 44: Grid library, muscle-group icon strip, favourites, animated pictures
- Library and routine picker show a **2-column card grid** (picture via ExerciseImage, name, primary muscle group label, ★ rating, "Used N×"); a top-bar toggle switches grid ↔ list (persisted `library.view`, default grid).
- **Icon strip** at the top: "♥ Favourites" toggle, then one icon per MuscleGroup (BodyMap mini with that group's muscles highlighted, from Task 40) plus Cardio and Stretching icons (category filters); tap selects/deselects (multi-select), same semantics as existing group/category filters; Warm-up/Cool-down chips, search and sort remain.
- **Favourites:** heart on each card (and on exercise detail); stored in settings `favorite.<exerciseId>` = 1 (backup includes it); "♥" filter shows only favourites.
- **Animated pictures:** exercise detail alternates the exercise's images (start ↔ end) every 1 s while visible (pause icon to stop); single-image exercises stay static.
- Tests: grid renders cards with name/group; toggle persists; icon strip filters by group and by cardio/stretching; favourites toggle + filter; detail animation swaps frames on a fake timer and pauses.
- Commit `feat: grid library with muscle icons, favourites and animated pictures`.

### Task 45: Exercise progress charts — four metrics, PR markers, time range
- Exercise detail chart metrics (buttons): **Heaviest weight** (heaviest working set per session), **One rep max** (best e1RM per session), **Best volume** (max weight×reps single working set per session), **# of reps** (total working reps per session). Bodyweight: Most reps / Total reps / Best set (+kg×reps if added weight); Timed: Longest time / Total time; Assisted: Lowest assistance / Reps. Irrelevant buttons hidden.
- **PR markers:** points that beat all earlier points of that metric drawn as gold dots; 🏅 "PR" badge when the latest session is a PR for the selected metric; tap point → tooltip date + value (user unit / formatDuration).
- **Range:** 3M / 6M / Year / All (default 3M; persisted per app `chart.range`).
- Pure metric functions in `lib/domain/best_set.dart` (or new `exercise_metrics.dart`) with tests (each metric, PR detection per metric, range filtering, per set type); widget tests for buttons, PR badge, range.
- Commit `feat: exercise charts with four metrics and PR markers`.

---

# Addendum 21 — Progress tab: Body | Training (owner approved 2026-11-29)

Execution order now: 39 → 40 → 41 → 46 → 44 → 45 → 42 → 43.

### Task 46: Progress tab with Body and Training sub-tabs
- Progress tab gets a segmented control/sub-tab bar **Body | Training** (remember last choice in settings `progress.tab`).
- **Body:** (1) "Progress pictures" row: first and latest **front** photo (fallback: any pose) side by side with dates; "See all" → existing photos grid/compare; empty state with "Take a photo". (2) One measurement chart with **chips** for every active measurement type plus "Body fat (est.)" (read-only) — selected chip persisted (`progress.metric`), default Body weight; range 3M/6M/Year/All shared with other charts. (3) **History** list of the selected metric newest first; 📷 icon when a progress photo exists that day (tap → that photo); tap entry → edit/delete (existing dialogs); derived body-fat entries are read-only. (4) "+" → bottom sheet "Log measurements" / "Take progress photo".
- **Training:** cards for Overview, Muscle volume, Fitness profile, Muscle balance, Achievements (Achievements card shows "Coming soon" until Task 43).
- Existing Measurements/Photos screens remain reachable (See all / Manage types) but are no longer top-level Progress tiles.
- Tests: sub-tab switch persists; chips switch chart+history; 📷 shown on a date with a photo and opens it; first/latest picture selection; empty states; derived body fat read-only; "+" sheet actions.
- Commit `feat: progress tab with body and training views`.

---

# Addendum 22 — Records list, plate calculator, RPE (owner approved 2026-11-29)

Execution order now: 40 → 41 → 46 → 44 → 45 → 47 → 48 → 49 → 42 → 43.

### Task 47: Records section on the exercise page
Exercise detail "Records" card (below the chart): weightReps → Heaviest weight (kg×reps, date), Best est. 1RM (value, from set, date), Best set volume (kg×reps = value, date), Most reps in one set (at weight, date); bodyweightReps → Most reps, best added-weight set; timed → Longest time; assisted → Lowest assistance. Working sets only, finished workouts; ties → earliest date; tap → workout detail. Pure `exerciseRecords(sets)` in domain with tests (each record, ties, warm-ups ignored, unit display). Commit `feat: exercise records`.

### Task 48: Plate calculator
Settings: bar weight (default 20 kg / 45 lb by unit), EZ bar weight (10 kg / 25 lb), plate inventory (kg default 25,20,15,10,5,2.5,1.25 with 4 pairs each; lb default 45,35,25,10,5,2.5 with 4 pairs), stored in settings. Pure `PlateSolution? platesFor(double targetKg, {barKg, inventory, unit})` — greedy largest-first per side within available pairs; if exact impossible → closest achievable (prefer below, report it). Workout set entry: for exercises with equipment barbell / e-z curl bar, a line "🏋 per side: 20 + 5 + 1.25" (or "closest: 81.5 kg — per side: …"; "bar only"; hidden for weight < bar). Tests: exact combos, inventory limits, closest, lb, EZ bar, hidden for non-barbell. Commit `feat: plate calculator`.

### Task 49: RPE per set (first real schema migration)
Drift schemaVersion 1 → 2: add nullable `rpe REAL` to WorkoutSets via `MigrationStrategy.onUpgrade` (`m.addColumn`); keep onCreate for new installs. Migration test with drift's schema verifier or a hand-built v1 database file (create v1 schema SQL, insert rows, open with v2 code, assert data intact and rpe null). Backup: export includes rpe; importing a v1 backup (no rpe key) works (rpe null); importing into the generic restore must map columns by name. Set entry: optional RPE chips 6, 7, 7.5, 8, 8.5, 9, 9.5, 10 and "–" (default none; prefill none); stored with the set; shown as "@ 8.5" in last-time text, workout detail, history; Settings switch "Track RPE" (default on) hides the row. Controller-logged sets have rpe null. Tests: migration, backup old/new, chips save, display, setting hides. Commit `feat: RPE per set`.

---

# Addendum 23 — Workout screen fixes, rest sound, insets, workout lock (owner, 2026-11-29)

Execution order now: 44 → 50 → 51 → 52 → 53 → 45 → 47 → 48 → 49 → 42 → 43.

### Task 50: Workout screen fixes
(a) Order on the active workout screen: header/queue strip → rest panel → **set entry + Done** → logged-sets list → How-to card (How-to moves below Done).
(b) **Carry the previous set's weight:** when the current exercise already has a working set in this workout, prefill weight (and added/assist weight) from that set; reps/seconds keep the existing rule (last session same index → target). Progression suggestion applies only when no set of the exercise is logged yet in this workout. Warm-up sets don't carry over to working sets.
(c) **Edit logged sets during the workout:** list "Sets done" for the current exercise (and expandable for others) under the entry; tap → edit dialog (same fields as SetEntry for the set type, warm-up toggle, Delete with confirm); edits persist via WorkoutRepo.updateSet/deleteSet; session state refreshes; rest lock does not block editing past sets.
Tests: order of widgets; set 2 prefilled with set 1's edited weight; progression only on first set; edit changes the row; delete removes and renumbers display; editing during rest allowed. Commit `fix: workout screen order, carry previous weight, edit logged sets`.

### Task 51: Rest-end sound setting (default off) + headphone routing
Settings switch "Sound at rest end" (default **off**); vibration unchanged (always on). Notification channels: create `rest_timer_silent` (sound null, vibration on, high importance) and `rest_timer_sound_v2` (sound on, **AudioAttributes usage notification/sonification, not alarm**); scheduling picks by setting (alarmClock schedule mode unchanged). In-app alert (RestAlertChannel.kt) plays sound only if enabled and uses `USAGE_NOTIFICATION_EVENT`/sonification attributes (routes to headphones when connected, not both); vibration attributes unchanged. Old `rest_timer` channel deleted on startup (bestEffort). Tests: Dart scheduling picks channel by setting; alert channel payload carries `sound: false` by default; settings toggle persists. Commit `feat: rest-end sound setting, off by default, headphone-friendly`.

### Task 52: System insets everywhere
Every screen respects bottom system insets (gesture bar / 3-button nav): scrollable lists get bottom padding = MediaQuery.viewPadding.bottom (+ FAB clearance where a FAB exists); bottom-positioned buttons (picker-mode Add to routine, set entry Done if bottom-anchored, sheets) wrapped in SafeArea; bottom sheets use `useSafeArea: true`; edge-to-edge kept. Audit all screens under lib/ui. Tests: pump key screens with `MediaQueryData(viewPadding: EdgeInsets.only(bottom: 48))` and assert last list item / bottom button is fully visible (not overlapped). Commit `fix: content no longer hidden behind system navigation`.

### Task 53: Workout lock (screen pinning + biometric unlock)
Native: method channel `record_to_fit/lock_task` in MainActivity: `start()` → `startLockTask()`, `stop()` → `stopLockTask()`, `isLocked()` via ActivityManager.lockTaskModeState, `openPinningSettings()` (try ColorOS/Android security settings intents, fall back to Settings.ACTION_SECURITY_SETTINGS). Dart: `local_auth` (device credential + biometrics allowed) behind a fakeable `Authenticator`; `WorkoutLock` controller: lock(), unlock() (auth → stop), state stream. Setting "Lock phone to app during workouts" (default off) → auto-lock on workout start. Active workout app bar lock button (🔒/🔓): unlock = auth then unpin, workout continues, no auto re-lock on return; lock = pin. "Search on YouTube" while locked: auth → unpin → open → re-pin automatically on next resume. Finish while locked: auth → finish → unpin. Discard likewise requires auth while locked. One-time setup sheet explaining App pinning + "Require password to unpin" with a button to open settings. MainActivity must be FlutterFragmentActivity if local_auth requires it (check plugin README). Tests (fakes): auto-lock on start when enabled; unlock requires successful auth (failed auth → stays locked); YouTube flow re-pins on resume; finish/discard require auth when locked; setup sheet shown when pinning settings unknown/first time. Checklist lines (pin, try Home/Recents, unlock with fingerprint, YouTube round-trip). Commit `feat: workout lock with screen pinning and biometric unlock`.

---

# Addendum 24 — Themes (owner approved 2026-11-29)

Execution order now: 50 → 51 → 52 → 53 → 54 → 45 → 47 → 48 → 49 → 42 → 43.

### Task 54: Appearance settings — mode, accent colour, wallpaper colours
Settings → Appearance: Mode (System default / Light / Dark / Black — Black = dark scheme with surface/background pure #000 and near-black containers); Accent: Teal (default, current seed), Blue, Indigo, Purple, Pink, Red, Orange, Green (ColorScheme.fromSeed per brightness); "Wallpaper colours" option using `dynamic_color` (fallback to chosen accent when unavailable). Stored in settings (`appearance.mode`, `appearance.accent`, `appearance.dynamic`); MaterialApp rebuilds live. Semantic colours unchanged across themes: routine palette, missed red (colorScheme.error stays), trained green fallback, PR gold. Audit for hard-coded colours that break in Black mode (e.g. Colors.white text on surfaces). Tests: settings persist; MaterialApp theme reflects mode/accent; Black mode surface is #000; dynamic falls back when null; routine colours unchanged. Commit `feat: appearance themes`.


---

# Addendum 25 — Bodyweight load, reps/seconds switch, learned estimates, isometric volume, past weeks (owner approved 2026-11-30)

**Spec:** `docs/superpowers/specs/2026-11-30-bodyweight-timed-estimates-overview-design.md` (implementers read it; its "Decided details" and "Settled after builder review" sections are binding).

Execution order now: 49 → 42 → 43 → 55 → 56 → 57 → 58 → 59.

## Addendum 25 Global Constraints
- Load formulas (kg):
  - bodyweightReps: `share × bw + added`
  - assisted: `max(0, share × bw − assist)`
  - non-cardio, non-stretching timed hold: `(share × bw + added) × seconds ÷ 3` as the volume of one set. The hold counts as 1 set.
  - weightReps: unchanged.
- Default share is chosen by keywords on the lowercased name, first match wins:
  - `knee push` 0.50
  - `push-up|pushup|push up` 0.65
  - `pull-up|pullup|pull up|chin-up|chinup|chin up|dip|muscle-up|muscle up` 1.00
  - `inverted row` 0.60
  - `pistol` 0.85
  - `squat|lunge` 0.70
  - `sit-up|situp|crunch` 0.30
  - anything else 0.70
- Share override key: `bw.share.<exerciseId>`, a value from 0–1 in steps of 0.05.
- Body weight is the latest `isBodyWeight` measurement on or before the set's local day. If there is none, use the earliest later one. If there is none at all, load = added only (today's behaviour), and show the hint "Log your body weight to count bodyweight exercises".
- Heaviest weight and One rep max for bodyweight and assisted exercises keep using the logged added/assist weight. Only volume-type numbers use the load.
- Estimate:
  - The base gains 60 s × (exercises − 1).
  - Snapshot key: `estimate.snap.<workoutId>`.
  - Ratio key: `estimate.ratio.<routineId>`, a JSON list of the last 5 ratios, kept only if each is within 0.5–3.
  - Fallback is the pooled median of all stored ratios. Label: "· based on your last N workouts" / "· based on your other workouts".
- Routine line set type: a nullable `routine_exercises.set_type` column. Add it to the v2 migration if Task 49 has not shipped, otherwise a v3 `addColumn`. Old backups without it restore as null.

## Addendum 25 Review Focus
- Body weight logged only *after* old workouts: older sets use the earliest later weight, not 0 → test in Task 55.
- An exercise with both timed and rep sets: charts and records never mix seconds and reps → test in Task 56.
- An overnight-abandoned workout (ratio > 3) or a 2-minute aborted one (ratio < 0.5) does not enter the ratio list → test in Task 58.
- Toggling a routine line to Seconds and back restores the previous reps target → test in Task 57.
- Selecting a past week and then switching the range to one that excludes it falls back to the current week without throwing → test in Task 59.

### Task 55: Bodyweight share and load, isometric volume, muscle volume and Overview
- **Domain:** `lib/domain/bodyweight_load.dart`:
  - `double defaultShareFor(String name)` (keyword table above)
  - `double effectiveLoadKg({required SetType type, required String? category, double? weightKg, int? reps, int? seconds, required double share, double? bodyWeightKg})`, which returns the **set's volume** in kg: load × reps for rep sets, and the hold formula for timed sets. Cardio and stretching timed sets give 0. weightReps returns weight × reps.
  - `double? bodyWeightOn(DateTime day, List<(DateTime, double)> history)`
- **Data:**
  - SettingsRepo: `setShare(String exerciseId, double)` / `watchShares()` returning `Map<String,double>`.
  - A `bodyWeightHistoryProvider` (stream of the isBodyWeight measurements, converted to kg).
  - `MuscleSet` gains `setType`, `category`, `seconds` and `loadKg` (precomputed). `volumeKg` returns `loadKg`.
  - The providers that build MuscleSets (muscle volume, Overview, rangeSets) compute `loadKg` with `effectiveLoadKg`.
- **UI:**
  - On the exercise page, a "Body weight share" row under Set type. It is shown for bodyweightReps, assisted and timed types, and is a dropdown from 0–100 % in steps of 5, showing the default when unset.
  - Overview and the muscle volume screen show the hint when bodyweight-type sets exist in range and the body-weight history is empty.
- **Tests:**
  - `defaultShareFor`:
    - "Knee Push-Up" → 0.5
    - "Push-Ups" → 0.65
    - "Pullups" → 1.0
    - "Pistol Squat" → 0.85 (pistol before squat)
    - "Plank" → 0.7
  - Load:
    - bodyweight 80 kg, share 0.65, 10 reps → 520
    - +10 kg added on a pull-up at share 1 → 900 for 10 reps
    - assisted 80 kg bw, 30 kg assistance, share 1, 5 reps → 250
    - assist above the body weight → 0
    - plank 45 s, share 0.65, 80 kg → 780 (52 × 15)
    - cardio timed → 0
  - `bodyWeightOn`: on/before, earliest-later fallback, empty → null.
  - No body weight → falls back to added weight only.
  - Muscle totals include plank kg on the primary muscle.
  - The share override persists and changes the Overview volume.
  - The hint is shown and hidden correctly.
- Commit `feat: bodyweight share counts body weight in volume, holds included`.

### Task 56: Load in workout totals, exercise charts and records; set-type selector
- **Load:**
  - The workout total volume (summary, workout detail, calendar day sheet) uses the Task 55 load.
  - The exercise chart's "Best volume"/"Best set" metrics and the Records "Best set volume" use load-based volume per set.
  - Heaviest weight and 1RM stay on the logged weight.
- **Set types:**
  - Metrics and records group by each set's own `setType`.
  - When an exercise has sets of more than one type, a chip row (labels via `setTypeLabel`) above the metric chips picks the type. It defaults to the exercise's own type, and its choice is in memory only.
- **Tests:**
  - Workout total with a 10-rep push-up at 80 kg bw → 520 kg included.
  - Mixed plank history (timed 45 s and 20 reps): the timed view shows only seconds, the reps view shows only reps, and records stay separate.
  - The heaviest-weight chart is unchanged for bodyweight.
- Commit `feat: body weight in totals, charts and records; set-type selector`.

### Task 57: Reps | Seconds switch in the routine editor and during workouts
- **Schema:**
  - Add nullable `setType` (textEnum<SetType>) to `RoutineExercises`, as in Global Constraints.
  - Regenerate `db.g.dart`.
  - Write a migration test: an old database with routine rows opens, and `setType` is null.
  - Add a backup round-trip test: an old backup without the key restores.
- **Routine editor:**
  - Each line gets a SegmentedButton "Reps | Seconds".
  - The effective type is `line.setType ?? exercise.setType`. Seconds means timed; Reps means the exercise's type if it is rep-based, otherwise bodyweightReps.
  - Switching keeps the other target on the row (`targetReps`/`targetSeconds` are both kept), so switching back restores it.
  - The estimate uses the effective type.
- **Workout:**
  - The session seeds each queued exercise's set type from the routine line.
  - The set entry gets the same toggle. It changes the in-memory type for that exercise in this workout. Logged sets keep their stored type.
  - The prefill of reps or seconds follows the type.
- **Tests:**
  - Toggle → Seconds → back restores reps 12.
  - Starting the routine logs timed sets for the toggled line.
  - The in-workout toggle switches the entry fields, and the next set is stored as timed.
  - The routine itself is unchanged afterwards.
- Commit `feat: choose reps or seconds per routine line and during workouts`.

### Task 58: Learned duration estimate
- **Domain:** `lib/domain/routine_estimate.dart`:
  - The base adds the 60 s changeover.
  - `enum EstimateSource { own, others, none }`
  - `({int seconds, EstimateSource source, int samples}) learnedEstimate(int baseSeconds, List<double> own, List<double> pooled)`, where median scaling uses own if non-empty, else pooled, else ×1.
  - `List<double> pushRatio(List<double> list, double ratio)`: keeps the last 5 and ignores values outside 0.5–3.
- **Data/session:**
  - On start from a routine, store the snapshot.
  - On finish, compute the ratio, push it, and delete the snapshot.
  - Deleting a routine deletes its ratio key. Discarding a workout deletes the snapshot.
  - A one-time idempotent backfill (settings flag `estimate.backfilled`) seeds each routine's ratios from its last 5 finished workouts, using the current lines as the base.
- **UI:** the routine list and editor show `formatEstimate` + the label ("· based on your last N workouts" / "· based on your other workouts", nothing for none).
- **Tests:**
  - base 7740 s with ratios [1.4, 1.46, 1.5] → 7740 × 1.46.
  - The pooled fallback works.
  - `pushRatio` ignores 3.4 and 0.3 and keeps the last 5.
  - The finish flow stores a ratio, and discard stores none.
  - The backfill runs once.
  - The changeover adds 60 × (n−1).
- Commit `feat: duration estimate learns from your own workouts`.

### Task 59: Overview — tap a past week
- **Behaviour:**
  - Tapping a bar selects `selectedWeekStart`, held as in-memory state on the Overview, and the selected bar is highlighted.
  - The summary numbers, body map and "by muscle" list use that week's sets.
  - The heading reads "Week of d/m", and a "Back to this week" chip appears.
  - "By muscle" opens the muscle volume screen scoped to that week. Add an optional `weekStart` parameter to that screen.
  - A selection outside the current range resets to this week.
- **Tests:**
  - Tapping week 3 shows that week's volume and the heading.
  - The chip returns to this week.
  - Changing the range to one excluding the week resets without error.
  - The muscle volume screen opened from a past week shows that week's totals.
- Commit `feat: overview shows any past week`.


---

# Addendum 26 — Linked routine blocks, auto-move of missed workouts (owner approved 2026-12-01)

**Spec:** `docs/superpowers/specs/2026-12-01-linked-routines-and-auto-move-design.md`. Implementers read it; its "Decided details" and "Settled after builder review" sections are binding.

Execution order: 60 → 61 → 62.

## Addendum 26 Global Constraints
- Schema v4: a new table `RoutineBlocks`:
  - `id` (autoIncrement)
  - `routineId` (references Routines, onDelete cascade)
  - `position` (int)
  - `blockRoutineId` (references Routines, onDelete cascade)
  - a unique key on `{routineId, blockRoutineId}`

  `onUpgrade` gets `if (from < 3)` … `if (from < 4) await m.createTable(routineBlocks);`. Add the frozen v3 DDL to `test/data/frozen_schema.dart`.
- Positions are shared between `routine_exercises.position` and `routine_blocks.position` within a routine, in one ordering.
- Depth is one:
  - A routine with blocks can't be used as a block.
  - A routine used as a block can't gain blocks.
  - No self-links and no duplicates.
- Settings keys:
  - `workout.expansion.<workoutId>`: a JSON list of `{exerciseId, targetSets, targetReps, targetSeconds, targetWeightKg, restSeconds, setType, group}`
  - `automove.enabled`: default true
  - `automove.since`
  - `automove.lastRun`
  - `automove.target.<yyyy-MM-dd>`
- Notice copy: "Push moved to Thu 4/12 (missed Tue 2/12)", or with several moves "N missed workouts moved — see calendar".
- Setting label: "Move missed workouts to the next free day".
- The auto-move window is the last 7 days, and only misses on or after `automove.since`.

## Addendum 26 Review Focus
- An app restart mid-workout after the warm-up routine was edited: the resumed queue still matches the logged sets (snapshot) → test in Task 61.
- Deleting a routine used as a block in two routines: confirm dialog, then both parents lose only that block → test in Task 60.
- The app is not opened for 10 days with 3 misses: only misses within 7 days and on or after `since` move, oldest first, into distinct free days → test in Task 62.
- Today already has a workout logged: it is not a target → test in Task 62.
- A backup from v3 (no blocks table) restores fine, and a v4 backup round-trips its blocks → test in Task 60.

### Task 60: Routine blocks — schema, repo, editor
- **Schema:** add the v4 table and migration as in Global Constraints, and regenerate `db.g.dart`.
  - Migration tests: v3→v4 (frozen v3 DDL, routines intact, the table exists) and v1→v4.
  - Backup tests: an old backup without the table restores, and a v4 backup round-trips blocks.
- **Repo** (`lib/data/routine_repo.dart`):
  - `RoutineWithItems` gains `blocks: List<(RoutineBlock, RoutineWithItems)>`, the linked routines loaded one level deep.
  - New methods:
    - `addBlock(int routineId, int blockRoutineId)`: appends at the end position. It throws `ArgumentError` for a self-link, a duplicate, or a depth violation.
    - `removeBlock(int blockId)`
    - `reorder(int routineId, List<RoutineLine> order)`
    - `parentsOf(int routineId) → List<Routine>`
  - `sealed class RoutineLine { ExerciseLine(RoutineExercise, Exercise) | BlockLine(RoutineBlock, RoutineWithItems) }`, merged by position, via `List<RoutineLine> linesOf(RoutineWithItems)`.
- **Editor:**
  - "Add" offers Exercise or Routine block. The picker lists eligible routines only, and "Routine block" is hidden with the note "Used inside A, B" when the routine is itself used as a block.
  - A block row reads `🔗 <name> · N exercises · ≈ M min`, with drag to reorder, tap to open its editor, and remove.
- **Delete:** deleting a routine with parents shows the confirm "<name> is used in A and B. Delete it and remove it from those routines?" On confirm, cascade removes the blocks.
- **Tests:**
  - `addBlock` throws for each violation.
  - The merged ordering is preserved after reorder.
  - Delete confirm text, then the parents keep their other lines.
  - The editor shows the block row text.
- Commit `feat: link routines inside routines`.

### Task 61: Blocks in workouts, estimates and counts; expansion snapshot
- `List<ExpandedItem> expandRoutine(RoutineWithItems)` (domain, pure) flattens the lines in order. A block contributes its routine's exercise lines with `group = block routine name`. `ExpandedItem` carries the fields of the snapshot JSON.
- **Session:**
  - `startFromRoutine` uses `expandRoutine`, stores the snapshot in settings, and seeds the queue from it, including the effective set type (Task 57) per item.
  - `resume()` uses the snapshot when present, otherwise today's path.
  - Finish and discard delete the key.
- **UI:** the queue/exercise strip shows a small group label above the first exercise of each group.
- **Estimates and counts:**
  - `routineBaseSeconds` and the "N exercises" counts use the expanded list. The changeover counts all expanded exercises.
  - The estimate snapshot (Task 58) uses the expanded base.
- **Tests:**
  - Expanding Warm-up(2) + Bench + Cool-down(1) gives 4 items in order with groups.
  - The estimate includes the block's sets.
  - Resume after editing the warm-up mid-workout still matches the logged sets to the original items.
  - Discard removes the snapshot.
  - The group label is shown.
- Commit `feat: linked blocks expand into workouts`.

### Task 62: Auto-move missed workouts
- **Domain** (`lib/domain/auto_move.dart`, pure): `List<(DateTime from, DateTime to, int routineId)> planAutoMoves({required List<DayPlan> days, required List<Workout> workouts, required DateTime today, required DateTime since, required Set<DateTime> autoTargets})`.
  - It processes misses oldest first: `DayMark.missed` from the existing streak/mark logic, in `[max(since, today−7), today)`, excluding `autoTargets` and routine-less days.
  - After each move it recomputes the marks.
  - The target is the first free day ≥ today (spec item 7).
- **Data:**
  - `PlanRepo.autoMove(from, to)` is like `moveDay` but allows a past source. It runs in one transaction and writes `automove.target.<to>`.
  - A manual `moveDay` of an auto target carries the marker. `clearOverride` on a target removes it.
- **Runner:**
  - `AutoMoveService.runIfDue()` runs on app start and on resume. It does nothing if disabled or if `lastRun == today`.
  - It sets `since` on first enable, applies the moves, sets `lastRun`, rebuilds reminders, and returns the moves for the notice.
  - Concurrent runs are serialised.
- **UI:**
  - A SnackBar with the notice copy.
  - A Settings switch.
  - Add a device checklist line.
- **Tests:**
  - A simple miss moves to today when today is free, or to the next free day.
  - Grace covered: no move.
  - Today with a workout logged is not a target.
  - A missed auto-target is not moved again.
  - The 10-day absence case (Review Focus).
  - `since` excludes pre-install misses.
  - Disabled: no moves, and `lastRun` is not written.
  - Idempotent on a second run.
  - A manual re-move carries the marker.
  - The streak stays unbroken after an auto-move.
- Commit `feat: missed workouts move to the next free day`.
