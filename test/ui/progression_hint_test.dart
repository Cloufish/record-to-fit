import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/units.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/screen_awake.dart';
import 'package:record_to_fit/platform/workout_service.dart';

class _Alarm implements RestAlarmScheduler {
  final calls = <String>[];
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      calls.add('schedule');
  @override
  Future<void> cancel() async => calls.add('cancel');
}

class _Service implements WorkoutService {
  @override
  Future<void> start(String title) async {}
  @override
  Future<void> update(String text) async {}
  @override
  Future<void> stop() async {}
}

class _Granted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

class _Awake implements ScreenAwake {
  final calls = <String>[];
  @override
  Future<void> enable() async => calls.add('enable');
  @override
  Future<void> disable() async => calls.add('disable');
}

void main() {
  late AppDatabase db;
  var now = DateTime(2026, 3, 1, 10);
  final keyA = LogicalKeyboardKey.gameButtonA;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  /// A finished session of 3 sets: [reps] each at 80 kg.
  Future<void> seedHistory(List<int> reps) async {
    final repo = WorkoutRepo(db, now: () => DateTime(2026, 2, 20, 10));
    final id = await repo.start();
    for (var i = 0; i < reps.length; i++) {
      await repo.logSet(
        WorkoutSetsCompanion.insert(
          workoutId: id,
          exerciseId: 'a',
          exerciseOrder: 0,
          setIndex: i,
          setType: SetType.weightReps,
          weightKg: const Value(80),
          reps: Value(reps[i]),
          completedAt: DateTime(2026, 2, 20, 10, i),
        ),
      );
    }
    await repo.finish(id);
  }

  setUp(() async {
    now = DateTime(2026, 3, 1, 10);
    db = AppDatabase.forTesting();
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'a',
            name: 'Bench Press',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    final routines = RoutineRepo(db);
    final id = await routines.create('Push Day');
    await routines.addExercise(id, 'a');
  });

  Future<void> pumpShell(WidgetTester t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          workoutClockProvider.overrideWithValue(() => now),
          restAlarmProvider.overrideWithValue(_Alarm()),
          workoutServiceProvider.overrideWithValue(_Service()),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          screenAwakeProvider.overrideWithValue(_Awake()),
        ],
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start'));
    await settle(t);
  }

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('hint shown, fields prefilled, controller A logs 82.5', (
    t,
  ) async {
    await t.runAsync(() => seedHistory([10, 10, 10]));
    await pumpShell(t);

    expect(find.text('↑ +2.5 kg — you hit 3 × 10 last time'), findsOneWidget);
    expect(
      t
          .widget<TextField>(find.byKey(const Key('weight-field')))
          .controller!
          .text,
      '82.5',
    );

    await t.sendKeyDownEvent(keyA);
    await t.sendKeyUpEvent(keyA);
    await settle(t);
    final rows = (await t.runAsync(() => db.select(db.workoutSets).get()))!;
    final logged = rows.where((r) => r.workoutId != 1).single;
    expect(logged.weightKg, 82.5);
    await teardown(t);
  });

  testWidgets('a missed rep shows no hint and keeps last weight', (t) async {
    await t.runAsync(() => seedHistory([10, 9, 10]));
    await pumpShell(t);

    expect(find.byKey(const Key('progression-hint')), findsNothing);
    expect(
      t
          .widget<TextField>(find.byKey(const Key('weight-field')))
          .controller!
          .text,
      '80',
    );
    await teardown(t);
  });

  testWidgets('hint shows the step in lb for lb users', (t) async {
    await t.runAsync(() async {
      await seedHistory([10, 10, 10]);
      await SettingsRepo(db).setWeightUnit(WeightUnit.lb);
    });
    await pumpShell(t);

    expect(find.text('↑ +5 lb — you hit 3 × 10 last time'), findsOneWidget);
    await teardown(t);
  });

  testWidgets('disabling progression hides the hint', (t) async {
    await t.runAsync(() async {
      await seedHistory([10, 10, 10]);
      await SettingsRepo(db).setProgressionSettings(
        const ProgressionSettings(enabled: false, weightStepKg: 2.5),
      );
    });
    await pumpShell(t);

    expect(find.byKey(const Key('progression-hint')), findsNothing);
    await teardown(t);
  });
}
