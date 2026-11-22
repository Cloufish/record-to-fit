/// Pure scheduling: which reminders fire when, before wording is chosen.
library;

import '../data/settings_repo.dart' show ReminderSettings;
import 'plan.dart';
import 'reminder_messages.dart';

/// Days after the last workout on which a gap nudge is sent.
const gapNudgeDays = [4, 7, 14, 21, 28];

class PlannedReminder {
  const PlannedReminder({
    required this.at,
    required this.slot,
    required this.forDate,
  });

  final DateTime at;
  final ReminderSlot slot;

  /// Local midnight of the day the reminder belongs to.
  final DateTime forDate;
}

DateTime _at(DateTime day, int minutes) =>
    DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);

/// Reminders after [now], sorted by time. [days] covers today onwards;
/// planned days get three slots, other days may get a gap nudge at the first
/// slot time when [lastTrainedDate] is 4, 7, 14, 21 or 28 days back. Nothing
/// is scheduled for today once [workoutStartedToday].
List<PlannedReminder> buildSchedule({
  required DateTime now,
  required List<DayPlan> days,
  required ReminderSettings settings,
  required DateTime? lastTrainedDate,
  required bool workoutStartedToday,
}) {
  if (!settings.enabled) return const [];
  final today = dayOf(now);
  final times = settings.minutesOfDay;
  const slots = [
    ReminderSlot.morning,
    ReminderSlot.afternoon,
    ReminderSlot.evening,
  ];
  final last = lastTrainedDate == null ? null : dayOf(lastTrainedDate);
  final nudgeDates = last == null
      ? const <DateTime>{}
      : {for (final n in gapNudgeDays) addDays(last, n)};

  final out = <PlannedReminder>[];
  for (final d in days) {
    final date = dayOf(d.date);
    if (date.isBefore(today)) continue;
    if (date == today && workoutStartedToday) continue;
    if (d.planned) {
      for (var i = 0; i < slots.length; i++) {
        out.add(
          PlannedReminder(
            at: _at(date, times[i]),
            slot: slots[i],
            forDate: date,
          ),
        );
      }
    } else if (nudgeDates.contains(date)) {
      out.add(
        PlannedReminder(
          at: _at(date, times[0]),
          slot: ReminderSlot.gapNudge,
          forDate: date,
        ),
      );
    }
  }
  return [
    for (final r in out)
      if (r.at.isAfter(now)) r,
  ]..sort((a, b) => a.at.compareTo(b.at));
}
