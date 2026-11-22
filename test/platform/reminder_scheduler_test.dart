import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/plan_repo.dart';
import 'package:record_to_fit/data/routine_repo.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/data/workout_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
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
  }) async =>
      scheduled.add(Scheduled(id, at, title, body, channelId, exact, payload));

  @override
  Future<bool> canScheduleExact() async => exact;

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
}
