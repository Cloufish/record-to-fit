import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/permissions.dart';
import 'package:record_to_fit/platform/rest_alarm.dart';
import 'package:record_to_fit/platform/workout_lock.dart';
import 'package:record_to_fit/platform/workout_service.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/library/youtube_link.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';
import 'package:record_to_fit/ui/workout/workout_tab.dart';

import 'fake_lock.dart';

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

class _AllGranted implements PermissionChecker {
  @override
  Future<Map<PermissionItem, bool>> checkAll() async => {
    for (final p in PermissionItem.values) p: true,
  };
  @override
  Future<void> request(PermissionItem item) async {}
  @override
  Future<void> acknowledgeColorOs() async {}
}

class _Opener implements LinkOpener {
  _Opener(this.result);
  final bool result;
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return result;
  }
}

void main() {
  late AppDatabase db;
  late FakeLockTask task;
  late FakeAuth auth;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  // The first finished workout unlocks an achievement; wait for its card.
  Future<void> dismissUnlockCard(WidgetTester t) async {
    final card = find.byKey(const Key('achievement-unlock-card'));
    for (var i = 0; i < 20 && card.evaluate().isEmpty; i++) {
      await settle(t);
    }
    expect(card, findsOneWidget);
    await t.tap(find.text('Nice'));
    await settle(t);
  }

  setUp(() async {
    task = FakeLockTask();
    auth = FakeAuth();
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

  List<Override> overrides({LinkOpener? opener, bool slowPoll = false}) => [
    databaseProvider.overrideWithValue(db),
    routinePhaseTagsProvider.overrideWith((ref) async => const {}),
    restAlarmProvider.overrideWithValue(_Alarm()),
    workoutServiceProvider.overrideWithValue(_Service()),
    permissionCheckerProvider.overrideWithValue(_AllGranted()),
    lockTaskPlatformProvider.overrideWithValue(task),
    authenticatorProvider.overrideWithValue(auth),
    lockPollProvider.overrideWithValue((
      interval: slowPoll ? const Duration(milliseconds: 10) : Duration.zero,
      timeout: slowPoll ? const Duration(milliseconds: 200) : Duration.zero,
    )),
    if (opener != null) linkOpenerProvider.overrideWithValue(opener),
  ];

  Future<void> teardown(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  Future<void> startWorkout(
    WidgetTester t, {
    required bool lockOn,
    bool slowPoll = false,
  }) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    if (lockOn) {
      await t.runAsync(() => SettingsRepo(db).setWorkoutLockEnabled(true));
    }
    await t.pumpWidget(
      ProviderScope(
        overrides: overrides(slowPoll: slowPoll),
        child: const MaterialApp(home: WorkoutTab()),
      ),
    );
    await settle(t);
    await t.tap(find.text('Start'));
    await settle(t);
  }

  IconData? lockIcon(WidgetTester t) => t
      .widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('lock-toggle')),
          matching: find.byType(Icon),
        ),
      )
      .icon;

  group('active workout', () {
    testWidgets('auto-locks on start when the setting is on', (t) async {
      await startWorkout(t, lockOn: true);
      expect(task.calls, contains('start'));
      expect(lockIcon(t), Icons.lock);
      await teardown(t);
    });

    testWidgets('does not lock when the setting is off', (t) async {
      await startWorkout(t, lockOn: false);
      expect(task.calls, isEmpty);
      expect(lockIcon(t), Icons.lock_open);
      await teardown(t);
    });

    testWidgets(
      'failed auth keeps it locked; good auth unlocks; re-lock works',
      (t) async {
        await startWorkout(t, lockOn: true);
        auth.result = false;
        await t.tap(find.byKey(const Key('lock-toggle')));
        await settle(t);
        expect(task.locked, isTrue);
        expect(lockIcon(t), Icons.lock);

        auth.result = true;
        await t.tap(find.byKey(const Key('lock-toggle')));
        await settle(t);
        expect(task.locked, isFalse);
        expect(lockIcon(t), Icons.lock_open);

        await t.tap(find.byKey(const Key('lock-toggle')));
        await settle(t);
        expect(task.locked, isTrue);
        await teardown(t);
      },
    );

    testWidgets('finish while locked needs auth, then unpins', (t) async {
      await startWorkout(t, lockOn: true);
      await t.tap(find.byKey(const Key('set-done')));
      await settle(t);
      auth.result = false;
      await t.tap(find.byKey(const Key('finish-workout')));
      await settle(t);
      expect(find.byKey(const Key('finish-workout')), findsOneWidget);
      expect(task.locked, isTrue);

      auth.result = true;
      await t.tap(find.byKey(const Key('finish-workout')));
      await settle(t);
      await dismissUnlockCard(t);
      expect(find.byKey(const Key('finish-workout')), findsNothing);
      expect(task.locked, isFalse);
      await teardown(t);
    });

    testWidgets('discard while locked needs auth, then unpins', (t) async {
      await startWorkout(t, lockOn: true);
      Future<void> discard() async {
        await t.tap(find.byKey(const Key('workout-menu')));
        await settle(t);
        await t.tap(find.text('Discard workout'));
        await settle(t);
      }

      auth.result = false;
      await discard();
      expect(find.text('Discard workout?'), findsNothing);
      expect(task.locked, isTrue);

      auth.result = true;
      await discard();
      await t.tap(find.widgetWithText(FilledButton, 'Discard'));
      await settle(t);
      expect(find.byKey(const Key('finish-workout')), findsNothing);
      expect(task.locked, isFalse);
      await teardown(t);
    });

    testWidgets('slow pin confirmation: no setup sheet, ends locked', (
      t,
    ) async {
      task.confirmAfterChecks = 3;
      await startWorkout(t, lockOn: true, slowPoll: true);
      expect(find.byKey(const Key('lock-setup-sheet')), findsNothing);
      expect(lockIcon(t), Icons.lock);
      expect(task.locked, isTrue);
      await teardown(t);
    });

    testWidgets('finish asks the system, not a stale state, and unpins', (
      t,
    ) async {
      await startWorkout(t, lockOn: false);
      await t.tap(find.byKey(const Key('set-done')));
      await settle(t);
      // Pinned by the system while the app's cached state says unlocked.
      task.locked = true;
      auth.result = false;
      await t.tap(find.byKey(const Key('finish-workout')));
      await settle(t);
      expect(find.byKey(const Key('finish-workout')), findsOneWidget);
      expect(auth.asked, greaterThan(0));

      auth.result = true;
      await t.tap(find.byKey(const Key('finish-workout')));
      await settle(t);
      await dismissUnlockCard(t);
      expect(find.byKey(const Key('finish-workout')), findsNothing);
      expect(task.calls, contains('stop'));
      expect(task.locked, isFalse);
      await teardown(t);
    });

    testWidgets('back is blocked while locked', (t) async {
      await startWorkout(t, lockOn: true);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.byKey(const Key('finish-workout')), findsOneWidget);
      await teardown(t);
    });

    testWidgets('shows the pinning setup sheet when pinning did not take', (
      t,
    ) async {
      task.pinningWorks = false;
      await startWorkout(t, lockOn: true);
      expect(find.byKey(const Key('lock-setup-sheet')), findsOneWidget);
      await t.tap(find.byKey(const Key('lock-open-settings')));
      await settle(t);
      expect(task.calls, contains('settings'));
      await teardown(t);
    });
  });

  group('settings', () {
    testWidgets('off by default; first enable shows the setup sheet once', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 3000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: overrides(),
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await settle(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('workout-lock')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      final tile = find.byKey(const Key('workout-lock'));
      expect(find.text('Lock phone to app during workouts'), findsOneWidget);
      expect(t.widget<SwitchListTile>(tile).value, isFalse);

      await t.ensureVisible(tile);
      await t.pump();
      await t.tap(tile);
      await settle(t);
      expect(t.widget<SwitchListTile>(tile).value, isTrue);
      expect(find.byKey(const Key('lock-setup-sheet')), findsOneWidget);
      await t.tap(find.byKey(const Key('lock-setup-done')));
      await settle(t);
      expect(find.byKey(const Key('lock-setup-sheet')), findsNothing);

      await t.tap(tile);
      await settle(t);
      await t.tap(tile);
      await settle(t);
      expect(t.widget<SwitchListTile>(tile).value, isTrue);
      expect(find.byKey(const Key('lock-setup-sheet')), findsNothing);
      await teardown(t);
    });
  });

  group('YouTube while locked', () {
    Future<void> pumpDetail(WidgetTester t, _Opener opener) async {
      t.view.physicalSize = const Size(800, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            ...overrides(opener: opener),
            appDocsDirProvider.overrideWithValue(Directory.systemTemp),
          ],
          child: const MaterialApp(home: ExerciseDetailScreen(exerciseId: 'a')),
        ),
      );
      await settle(t);
      final c = ProviderScope.containerOf(
        t.element(find.byType(ExerciseDetailScreen)),
      );
      await t.runAsync(() => c.read(workoutLockProvider.notifier).lock());
      await t.ensureVisible(find.text('Search on YouTube'));
    }

    testWidgets('auth, unpin, open, re-pin on resume', (t) async {
      final opener = _Opener(true);
      await pumpDetail(t, opener);
      await t.tap(find.text('Search on YouTube'));
      await settle(t);
      expect(opener.opened, [youtubeSearchUri('Bench Press')]);
      expect(task.locked, isFalse);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(t);
      expect(task.locked, isTrue);
      await teardown(t);
    });

    testWidgets('failed auth does not open or unpin', (t) async {
      final opener = _Opener(true);
      await pumpDetail(t, opener);
      auth.result = false;
      await t.tap(find.text('Search on YouTube'));
      await settle(t);
      expect(opener.opened, isEmpty);
      expect(task.locked, isTrue);
      await teardown(t);
    });
  });
}
