import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/data/achievement_service.dart';
import 'package:record_to_fit/domain/achievements.dart';
import 'package:record_to_fit/ui/common/hold_to_confirm_button.dart';
import 'package:record_to_fit/ui/workout/active_workout_screen.dart'
    show ActiveWorkoutScreen, showFinishCelebrations;

import 'unlock_card_helper.dart';
import 'hold_helper.dart';

class _ThrowingAlarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async =>
      throw StateError('alarm boom');
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
}

class _Service implements WorkoutService {
  final calls = <String>[];
  @override
  Future<void> show(WorkoutNotice notice) async => calls.add('show');
  @override
  Future<void> stop() async => calls.add('stop');
}

class _Alarm implements RestAlarmScheduler {
  @override
  Future<void> scheduleAt(DateTime at, {required String exerciseName}) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> clearShown() async {}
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

void main() {
  late AppDatabase db;
  late _Service service;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  setUp(() async {
    service = _Service();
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

  Future<void> pumpShell(
    WidgetTester t,
    RestAlarmScheduler alarm, {
    List<Override> extra = const [],
  }) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          routinePhaseTagsProvider.overrideWith((ref) async => const {}),
          restAlarmProvider.overrideWithValue(alarm),
          workoutServiceProvider.overrideWithValue(service),
          permissionCheckerProvider.overrideWithValue(_Granted()),
          ...extra,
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

  testWidgets('a failing rest alarm is reported as such, set saved once', (
    t,
  ) async {
    await pumpShell(t, _ThrowingAlarm());
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);

    final rows = await t.runAsync(() => db.select(db.workoutSets).get());
    expect(rows, hasLength(1));
    expect(find.textContaining("Rest alarm couldn't be set"), findsOneWidget);
    expect(find.textContaining("Couldn't save the set"), findsNothing);
    await teardown(t);
  });

  testWidgets('a stray tap on Finish only hints; the workout goes on', (
    t,
  ) async {
    await pumpShell(t, _Alarm());
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);

    await t.tap(find.byKey(const Key('finish-workout')));
    await settle(t);

    expect(find.byKey(const Key('hold-finish-hint')), findsOneWidget);
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
    final rows = await t.runAsync(() => db.select(db.workouts).get());
    expect(rows!.single.finishedAt, isNull);
    await teardown(t);
  });

  testWidgets('double tap on Finish finishes once and keeps the home route', (
    t,
  ) async {
    await pumpShell(t, _Alarm());
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);

    final finish = t.widget<HoldToConfirmButton>(
      find.byKey(const Key('finish-workout')),
    );
    finish.onConfirmed!();
    finish.onConfirmed!();
    await settle(t);

    await dismissUnlockCard(t, settle);
    await closeSummary(t, settle);

    expect(find.byType(AppShell), findsOneWidget);
    // One stop on the first sync, one when the workout finishes.
    expect(service.calls.where((c) => c == 'stop'), hasLength(2));
    final rows = await t.runAsync(() => db.select(db.workouts).get());
    expect(rows!.single.finishedAt, isNotNull);
    await teardown(t);
  });

  testWidgets('a failing achievements check still finishes and leaves', (
    t,
  ) async {
    await pumpShell(
      t,
      _Alarm(),
      extra: [
        achievementServiceProvider.overrideWithValue(
          _FakeService(throws: true),
        ),
      ],
    );
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    await holdFinish(t);
    await settle(t);
    expect(find.byKey(const Key('achievement-unlock-card')), findsNothing);
    expect(find.byKey(const Key('finish-workout')), findsNothing);
    await closeSummary(t, settle);
    expect(find.byType(AppShell), findsOneWidget);
    await teardown(t);
  });

  testWidgets('a hanging achievements check is abandoned after 3 s', (t) async {
    await pumpShell(
      t,
      _Alarm(),
      extra: [achievementServiceProvider.overrideWithValue(_FakeService())],
    );
    await t.tap(find.byKey(const Key('set-done')));
    await settle(t);
    await holdFinish(t);
    await settle(t);
    // Still waiting on the check, so the screen has not left yet.
    expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await settle(t);
    expect(find.byKey(const Key('finish-workout')), findsNothing);
    expect(find.byKey(const Key('achievement-unlock-card')), findsNothing);
    await closeSummary(t, settle);
    expect(find.byType(AppShell), findsOneWidget);
    await teardown(t);
  });

  testWidgets('milestone dialog comes first, then the unlock card', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showFinishCelebrations(
              ctx,
              milestone: 5,
              unlocked: [achievementById('workouts_1')!],
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('milestone-dialog')), findsOneWidget);
    expect(find.byKey(const Key('achievement-unlock-card')), findsNothing);
    await t.tap(find.text('Nice'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('milestone-dialog')), findsNothing);
    expect(find.byKey(const Key('achievement-unlock-card')), findsOneWidget);
  });

  testWidgets('finishing with nothing logged offers to discard', (t) async {
    await pumpShell(t, _Alarm());
    await holdFinish(t);
    await settle(t);
    expect(find.text('Nothing logged — discard this workout?'), findsOneWidget);

    await t.tap(find.text('Keep logging'));
    await settle(t);
    expect(find.byKey(const Key('set-done')), findsOneWidget);
    expect(await t.runAsync(() => db.select(db.workouts).get()), hasLength(1));

    await holdFinish(t);
    await settle(t);
    await t.tap(find.text('Discard'));
    await settle(t);
    expect(await t.runAsync(() => db.select(db.workouts).get()), isEmpty);
    expect(find.byType(AppShell), findsOneWidget);
    await teardown(t);
  });
}

/// Stands in for the achievements service: throws, or never answers.
class _FakeService implements AchievementService {
  _FakeService({this.throws = false});
  final bool throws;

  @override
  Future<void> backfillIfNeeded() async {}

  @override
  Future<List<String>> checkAfterWorkout() => throws
      ? Future.error(StateError('boom'))
      : Completer<List<String>>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
