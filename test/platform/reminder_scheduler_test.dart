import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/platform/notifications.dart';
import 'package:record_to_fit/platform/reminder_scheduler.dart';

class Scheduled {
  Scheduled(
    this.id,
    this.at,
    this.title,
    this.body,
    this.channelId,
    this.exact,
    this.payload,
  );

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final String channelId;
  final bool exact;
  final String? payload;
}

class FakePort implements NotificationsPort {
  FakePort({this.pending = const [], this.exact = true});

  /// Makes the permission check fail, i.e. a failure while computing.
  bool failCheck = false;

  /// Exact scheduling of this id throws, like a revoked permission.
  int? failExactId;

  List<int> pending;
  bool exact;
  final cancelled = <int>[];
  final scheduled = <Scheduled>[];

  @override
  Future<List<int>> pendingIds() async => pending;

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> schedule(
    int id,
    DateTime at,
    String title,
    String body, {
    required String channelId,
    required bool exact,
    String? payload,
  }) async {
    if (exact && id == failExactId) throw StateError("exact refused");
    scheduled.add(Scheduled(id, at, title, body, channelId, exact, payload));
  }

  @override
  Future<bool> canScheduleExact() async {
    if (failCheck) throw StateError("check failed");
    return exact;
  }

  @override
  Future<String> localTimezone() async => 'Europe/Warsaw';
}

void main() {
  late AppDatabase db;
  late SettingsRepo settings;
  late WorkoutRepo workouts;
  final now = DateTime(2026, 11, 4, 8);

  setUp(() async {
    db = AppDatabase.forTesting();
    settings = SettingsRepo(db);
    workouts = WorkoutRepo(db, now: () => now);
    // Every day planned, so each of the 28 days gets three reminders.
    await PlanRepo(db, () => now).setWeeklyPattern({
      for (var w = DateTime.monday; w <= DateTime.sunday; w++)
        w: const PatternDay(planned: true),
    });
  });
  tearDown(() => db.close());

  ReminderScheduler make(FakePort port) => ReminderScheduler(
    port,
    settings: settings,
    plan: PlanRepo(db, () => now),
    workouts: workouts,
    routines: RoutineRepo(db),
    now: () => now,
    rng: Random(7),
  );

  test('rebuild only cancels reminder id range', () async {
    final port = FakePort(pending: [1, 1003, 1500, 2001]);
    await make(port).rebuild();
    expect(port.cancelled, [1003, 1500]);
  });

  test(
    'rebuild schedules ids from 1000, exact when allowed, inexact otherwise',
    () async {
      final port = FakePort();
      await make(port).rebuild();
      expect(port.scheduled.length, 84);
      expect(port.scheduled.first.id, 1000);
      expect(port.scheduled.last.id, 1083);
      expect(port.scheduled.every((s) => s.exact), isTrue);
      expect(
        port.scheduled.every((s) => s.channelId == 'workout_reminders'),
        isTrue,
      );
      expect(port.scheduled.every((s) => s.payload == 'open:workout'), isTrue);
      expect(
        port.scheduled.every((s) => s.title.isNotEmpty && s.body.isNotEmpty),
        isTrue,
      );
      expect(port.scheduled.first.at, DateTime(2026, 11, 4, 11));

      final inexact = FakePort(exact: false);
      await make(inexact).rebuild();
      expect(inexact.scheduled.every((s) => !s.exact), isTrue);
    },
  );

  test('a workout started today removes todays reminders', () async {
    await workouts.start();
    final port = FakePort();
    await make(port).rebuild();
    expect(port.scheduled.length, 81);
    expect(port.scheduled.first.at, DateTime(2026, 11, 5, 11));
  });

  test(
    'a stale finished workout with no sets does not silence reminders',
    () async {
      final base = FakePort();
      await make(base).rebuild();
      final id = await workouts.start();
      await workouts.finish(id);
      final port = FakePort();
      await make(port).rebuild();
      expect(port.scheduled.length, base.scheduled.length);
      expect(port.scheduled.first.at, base.scheduled.first.at);
    },
  );

  test('disabled reminders cancel and schedule nothing', () async {
    await settings.setReminderSettings(
      const ReminderSettings(enabled: false, minutesOfDay: [660, 900, 1080]),
    );
    final port = FakePort(pending: [1000, 1001, 1]);
    await make(port).rebuild();
    expect(port.cancelled, [1000, 1001]);
    expect(port.scheduled, isEmpty);
  });

  test('recent template ids persisted after rebuild (max 10)', () async {
    await make(FakePort()).rebuild();
    final recent = await settings.recentTemplateIds();
    expect(recent.length, 10);
  });

  test('the device timezone is stored on rebuild', () async {
    await make(FakePort()).rebuild();
    expect(await settings.storedTimezone(), 'Europe/Warsaw');
  });

  test('overlapping rebuilds run one after another', () async {
    final port = FakePort();
    final s = make(port);
    await Future.wait([s.rebuild(), s.rebuild()]);
    // Two full passes, never interleaved: ids restart at 1000 for each.
    final starts = [
      for (var i = 0; i < port.scheduled.length; i++)
        if (port.scheduled[i].id == 1000) i,
    ];
    expect(starts, [0, 84]);
  });

  test(
    'a failure while computing leaves pending reminders untouched',
    () async {
      final port = FakePort(pending: [1000, 1001])..failCheck = true;
      await expectLater(make(port).rebuild(), throwsStateError);
      expect(port.cancelled, isEmpty);
      expect(port.scheduled, isEmpty);
    },
  );

  test(
    'a refused exact alarm is retried inexact, others still scheduled',
    () async {
      final port = FakePort()..failExactId = 1005;
      await make(port).rebuild();
      expect(port.scheduled.length, 84);
      final retried = port.scheduled.singleWhere((s) => s.id == 1005);
      expect(retried.exact, isFalse);
      expect(
        port.scheduled.where((s) => s.id != 1005).every((s) => s.exact),
        isTrue,
      );
    },
  );

  test('a long absence schedules gap nudges at the first slot time', () async {
    // No planned days; last workout 21 days before now.
    await PlanRepo(db, () => now).setWeeklyPattern({});
    final last = DateTime(2026, 10, 14, 10);
    final id = await db
        .into(db.workouts)
        .insert(WorkoutsCompanion.insert(startedAt: last));
    await db
        .into(db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: 'x',
            name: 'X',
            category: 'strength',
            primaryMuscles: const ['chest'],
            secondaryMuscles: const [],
            instructions: const [],
            images: const [],
            setType: SetType.weightReps,
            isCustom: false,
          ),
        );
    await db
        .into(db.workoutSets)
        .insert(
          WorkoutSetsCompanion.insert(
            workoutId: id,
            exerciseId: 'x',
            exerciseOrder: 0,
            setIndex: 0,
            setType: SetType.weightReps,
            completedAt: last,
          ),
        );
    final port = FakePort();
    await make(port).rebuild();
    expect(port.scheduled.map((s) => s.at), [
      DateTime(2026, 11, 4, 11),
      DateTime(2026, 11, 11, 11),
      DateTime(2026, 11, 18, 11),
      DateTime(2026, 11, 25, 11),
    ]);
  });
}
