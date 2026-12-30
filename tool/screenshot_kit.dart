/// Shared by the screenshot tools in this folder: made-up training data and
/// [shot], which renders a real screen into docs/images/screen-NAME.png.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/measurement_repo.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/seed.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/appearance.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/routine_phase.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/app_theme.dart';
import 'package:drift/drift.dart' show Value;

/// A Wednesday evening: pull day.
final now = DateTime(2026, 12, 16, 17, 40);
var _clock = now;
const _size = Size(400, 860);

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _Service implements WorkoutService {
  @override
  Future<void> show(WorkoutNotice notice) async {}
  @override
  Future<void> stop() async {}
}

class _Permissions implements PermissionChecker {
  const _Permissions(this.missing);

  final Set<PermissionItem> missing;

  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: !missing.contains(p),
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

/// Exercise id, sets, reps, starting weight, weekly gain, rest.
typedef _Line = (String, int, int, double?, double, int);

const _days = <(String, int, List<_Line>)>[
  (
    'Push day',
    DateTime.monday,
    [
      ('Barbell_Bench_Press_-_Medium_Grip', 4, 6, 62.5, 1.1, 150),
      ('Standing_Military_Press', 3, 8, 37.5, 0.6, 120),
      ('Incline_Dumbbell_Press', 3, 10, 20, 0.4, 90),
      ('Side_Lateral_Raise', 3, 15, 8, 0.1, 60),
      ('Triceps_Pushdown', 3, 12, 22.5, 0.5, 60),
    ],
  ),
  (
    'Pull day',
    DateTime.wednesday,
    [
      ('Bent_Over_Barbell_Row', 4, 8, 55, 0.95, 120),
      ('Pullups', 4, 8, null, 0, 120),
      ('Seated_Cable_Rows', 3, 10, 45, 0.7, 90),
      ('Face_Pull', 3, 15, 15, 0.3, 60),
      ('Barbell_Curl', 3, 10, 25, 0.35, 60),
    ],
  ),
  (
    'Leg day',
    DateTime.friday,
    [
      ('Barbell_Squat', 4, 6, 80, 1.7, 180),
      ('Romanian_Deadlift', 3, 8, 70, 1.3, 120),
      ('Leg_Press', 3, 10, 120, 2.6, 120),
      ('Lying_Leg_Curls', 3, 12, 30, 0.5, 60),
      ('Standing_Calf_Raises', 4, 15, 50, 1, 60),
    ],
  ),
];

Future<void> _seed(AppDatabase db) async {
  await seedLibrary(
    db,
    File('assets/exercises/exercises.json').readAsStringSync(),
  );
  await SettingsRepo(db).setProgressTab('training');
  final bodyWeight = await (db.select(
    db.measurementTypes,
  )..where((m) => m.isBodyWeight)).getSingle();
  for (var i = 0; i < 27; i++) {
    await MeasurementRepo(db).record(
      bodyWeight.id,
      78 + i ~/ 6 * 0.5,
      DateTime(2026, 12, 14 - 7 * i, 7),
    );
  }

  const weeks = 26;
  final monday = DateTime(2026, 12, 14 - 7 * weeks);
  final routines = RoutineRepo(db);
  final ids = <String, int>{};
  double load(_Line l, int week) =>
      l.$4 == null ? 0 : ((l.$4! + l.$5 * week) / 2.5).floor() * 2.5;
  for (final (name, _, lines) in _days) {
    final id = ids[name] = await routines.create(name);
    for (final l in lines) {
      final item = await routines.addExercise(id, l.$1);
      await routines.updateItem(
        RoutineExercisesCompanion(
          id: Value(item),
          targetSets: Value(l.$2),
          targetReps: Value(l.$3),
          targetWeightKg: Value(l.$4 == null ? null : load(l, weeks - 1)),
          restSeconds: Value(l.$6),
        ),
      );
    }
  }
  await PlanRepo(db, () => monday).setWeeklyPattern({
    for (final (name, weekday, _) in _days)
      weekday: PatternDay(planned: true, routineId: ids[name]),
  });

  final types = {
    for (final e in await db.select(db.exercises).get()) e.id: e.setType,
  };
  final random = Random(7);
  await db.transaction(() async {
    for (var week = 0; week <= weeks; week++) {
      for (final (name, weekday, lines) in _days) {
        final day = DateTime(
          monday.year,
          monday.month,
          monday.day + 7 * week + weekday - 1,
          17,
          30,
        );
        // Nothing from today on, and a week off in the autumn.
        if (!day.isBefore(DateTime(2026, 12, 16)) || week == 12) continue;
        var at = day;
        final workout = await db
            .into(db.workouts)
            .insert(
              WorkoutsCompanion.insert(
                startedAt: day,
                finishedAt: Value(day.add(const Duration(minutes: 58))),
                routineId: Value(ids[name]),
                routineName: Value(name),
              ),
            );
        for (final (order, l) in lines.indexed) {
          for (var i = 0; i < l.$2; i++) {
            at = at.add(Duration(seconds: 40 + l.$6 ~/ 2));
            final tired = i == l.$2 - 1 && week < 25 && random.nextInt(3) == 0;
            await db
                .into(db.workoutSets)
                .insert(
                  WorkoutSetsCompanion.insert(
                    workoutId: workout,
                    exerciseId: l.$1,
                    exerciseOrder: order,
                    setIndex: i,
                    setType: types[l.$1] ?? SetType.weightReps,
                    weightKg: Value(l.$4 == null ? null : load(l, week)),
                    reps: Value(l.$3 - (tired ? 1 : 0)),
                    rpe: Value(7.0 + min(i, 2)),
                    completedAt: at,
                  ),
                );
          }
        }
      }
    }
  });
}

Map<String, dynamic> _asset(String name) =>
    jsonDecode(File('assets/exercises/$name').readAsStringSync())
        as Map<String, dynamic>;

/// The first emoji font this computer has; without one, emoji show as boxes.
const _emojiFonts = [
  'C:/Windows/Fonts/seguiemj.ttf',
  '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
  '/System/Library/Fonts/Apple Color Emoji.ttc',
];

Future<void> _font(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

ThemeData _theme(Brightness brightness) {
  final theme = buildTheme(Appearance.defaults, brightness);
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamilyFallback: ['Emoji']),
  );
}

final _boundary = GlobalKey();
final _work = Directory.systemTemp.createTempSync('rtf_screenshots');
final _seeded = '${_work.path}/seeded.db';

/// Call first in main.
void setUpScreenshots() {
  setUpAll(() async {
    // Seeding is slow, so it happens once and every picture gets a copy.
    final db = AppDatabase.forTesting();
    await _seed(db);
    await db.customStatement('VACUUM INTO ?', [_seeded]);
    await db.close();
    WidgetsApp.debugAllowBannerOverride = false;
    await _font('Archivo', 'assets/fonts/Archivo.ttf');
    await _font(
      'MaterialIcons',
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
          'material_fonts/materialicons-regular.otf',
    );
    for (final path in _emojiFonts) {
      if (File(path).existsSync()) {
        await _font('Emoji', path);
        break;
      }
    }
  });
  tearDownAll(() => _work.deleteSync(recursive: true));
}

Future<void> settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await t.pump(const Duration(milliseconds: 60));
  }
}

void shot(
  String name,
  Widget home, {
  Brightness brightness = Brightness.light,
  Set<PermissionItem> missing = const {},
  Future<void> Function(AppDatabase db)? seed,
  Future<void> Function(WidgetTester t)? act,
}) => testWidgets(name, (t) async {
  _clock = now;
  // Tests draw shadows as black outlines unless told otherwise.
  debugDisableShadows = false;
  final db = AppDatabase(
    NativeDatabase(File(_seeded).copySync('${_work.path}/$name.db')),
  );
  await t.runAsync(() async => seed?.call(db));
  t.view.physicalSize = _size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            appDocsDirProvider.overrideWithValue(Directory.systemTemp),
            workoutClockProvider.overrideWithValue(() => _clock),
            // Asset futures do not finish across tests, so read the files.
            routinePhaseTagsProvider.overrideWith(
              (_) => parseRoutinePhaseTags(_asset('routine_phase.json')),
            ),
            curatedPopularityProvider.overrideWith(
              (_) => {
                for (final e in _asset('popularity.json').entries)
                  if (e.value case final int v) e.key: v,
              },
            ),
            restAlarmProvider.overrideWithValue(_Alarm()),
            workoutServiceProvider.overrideWithValue(_Service()),
            permissionCheckerProvider.overrideWithValue(_Permissions(missing)),
          ],
          child: MaterialApp(theme: _theme(brightness), home: home),
        ),
      ),
    ),
  );
  await settle(t);
  await act?.call(t);
  await settle(t);
  await t.runAsync(() async {
    final render =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('docs/images/screen-$name.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
  });
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 1));
  await t.runAsync(db.close);
  debugDisableShadows = true;
});

/// Moves the app's clock on and lets its one-second ticker notice.
Future<void> wait(WidgetTester t, Duration d) async {
  _clock = _clock.add(d);
  await t.pump(const Duration(seconds: 1));
}

Future<void> start(WidgetTester t) async {
  await t.tap(find.text('Start').first);
  await settle(t);
  await wait(t, const Duration(minutes: 1, seconds: 24));
}

Future<void> openTab(WidgetTester t, String tab) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)),
  );
  await settle(t);
}

/// Scrolls the page until [f] is at the top.
Future<void> toTop(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(
    f,
    250,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await Scrollable.ensureVisible(t.element(f.first));
  await settle(t, 3);
}
