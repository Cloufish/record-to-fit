import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/plan.dart';
import 'package:record_to_fit/domain/reminder_messages.dart';
import 'package:record_to_fit/domain/reminder_schedule.dart';

List<DayPlan> plan28(DateTime from, {required Set<DateTime> planned}) => [
  for (var i = 0; i < 28; i++)
    DayPlan(
      date: addDays(from, i),
      planned: planned.contains(addDays(from, i)),
    ),
];

void main() {
  test('three slots on planned days only, past slots dropped', () {
    final s = buildSchedule(
      now: DateTime(2026, 11, 4, 12),
      days: plan28(
        DateTime(2026, 11, 4),
        planned: {DateTime(2026, 11, 4), DateTime(2026, 11, 6)},
      ),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 11, 3),
      workoutStartedToday: false,
    );
    expect(
      s.where((r) => r.forDate == DateTime(2026, 11, 4)).map((r) => r.at.hour),
      [15, 18],
    );
    expect(
      s.where((r) => r.forDate == DateTime(2026, 11, 6)).map((r) => r.at.hour),
      [11, 15, 18],
    );
    expect(s.where((r) => r.forDate == DateTime(2026, 11, 5)), isEmpty);
  });

  test('slots map to morning, afternoon, evening and are sorted', () {
    final s = buildSchedule(
      now: DateTime(2026, 11, 4, 8),
      days: plan28(
        DateTime(2026, 11, 4),
        planned: {DateTime(2026, 11, 4), DateTime(2026, 11, 5)},
      ),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 11, 3),
      workoutStartedToday: false,
    );
    expect(s.take(3).map((r) => r.slot), [
      ReminderSlot.morning,
      ReminderSlot.afternoon,
      ReminderSlot.evening,
    ]);
    for (var i = 1; i < s.length; i++) {
      expect(s[i].at.isAfter(s[i - 1].at), isTrue);
    }
  });

  test('discarded workout restores todays reminders', () {
    List<PlannedReminder> b(bool started) => buildSchedule(
      now: DateTime(2026, 11, 4, 12),
      days: plan28(DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 4)}),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 11, 3),
      workoutStartedToday: started,
    );
    expect(b(true).where((r) => r.forDate == DateTime(2026, 11, 4)), isEmpty);
    expect(b(false).where((r) => r.forDate == DateTime(2026, 11, 4)).length, 2);
  });

  test('long absence schedules gap nudges', () {
    final s = buildSchedule(
      now: DateTime(2026, 11, 4, 8),
      days: plan28(DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 8)}),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 11, 1),
      workoutStartedToday: false,
    );
    final nudges = s.where((r) => r.slot == ReminderSlot.gapNudge);
    // Day 7 (Nov 8) is planned, so no nudge there.
    expect(nudges.map((r) => r.forDate.day), [5, 15, 22, 29]);
    expect(nudges.every((r) => r.at.hour == 11), isTrue);
  });

  test('no gap nudges without any workout on record', () {
    final s = buildSchedule(
      now: DateTime(2026, 11, 4, 8),
      days: plan28(DateTime(2026, 11, 4), planned: {}),
      settings: ReminderSettings.defaults,
      lastTrainedDate: null,
      workoutStartedToday: false,
    );
    expect(s, isEmpty);
  });

  test('a gap nudge today is dropped once a workout was started today', () {
    List<PlannedReminder> b(bool started) => buildSchedule(
      now: DateTime(2026, 11, 5, 8),
      days: plan28(DateTime(2026, 11, 5), planned: {}),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 11, 1),
      workoutStartedToday: started,
    );
    expect(b(false).first.forDate, DateTime(2026, 11, 5));
    expect(b(true).any((r) => r.forDate == DateTime(2026, 11, 5)), isFalse);
  });

  test('disabled gives an empty schedule', () {
    expect(
      buildSchedule(
        now: DateTime(2026, 11, 4, 8),
        days: plan28(DateTime(2026, 11, 4), planned: {DateTime(2026, 11, 4)}),
        settings: const ReminderSettings(
          enabled: false,
          minutesOfDay: [660, 900, 1080],
        ),
        lastTrainedDate: null,
        workoutStartedToday: false,
      ),
      isEmpty,
    );
  });

  test('gap nudge days are 4, 7, then weekly beyond 28', () {
    expect(
      [
        for (var d = 4; d <= 60; d++)
          if (isGapNudgeDay(d)) d,
      ],
      [4, 7, 14, 21, 28, 35, 42, 49, 56],
    );
    final s = buildSchedule(
      now: DateTime(2026, 11, 4, 8),
      days: plan28(DateTime(2026, 11, 4), planned: {}),
      settings: ReminderSettings.defaults,
      lastTrainedDate: DateTime(2026, 10, 14),
      workoutStartedToday: false,
    );
    expect(s.map((r) => r.forDate.day), [4, 11, 18, 25]);
  });
}
