import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/reminder_messages.dart';

const fullFacts = ReminderFacts(
  routineName: 'Push Day',
  lastBestSet: 'Bench Press 80 kg × 8',
  streak: 12,
  nextMilestone: 25,
  streakAtRisk: true,
  recentPr: 'Squat 100 kg × 5',
  neglectedGroup: 'Hamstrings',
  neglectedDays: 9,
  daysSinceLastWorkout: 6,
);

ReminderFacts factsWith({required int streak, required bool atRisk}) =>
    ReminderFacts(
      routineName: 'Push Day',
      lastBestSet: 'Bench Press 80 kg × 8',
      streak: streak,
      nextMilestone: 5,
      streakAtRisk: atRisk,
      recentPr: 'Squat 100 kg × 5',
      neglectedGroup: 'Hamstrings',
      neglectedDays: 9,
      daysSinceLastWorkout: 6,
    );

/// Facts carrying only what [needs] declares; everything else absent.
ReminderFacts onlyNeeded(Set<Fact> needs) => ReminderFacts(
  routineName: needs.contains(Fact.routineName) ? 'Push Day' : null,
  lastBestSet: needs.contains(Fact.lastBestSet)
      ? 'Bench Press 80 kg × 8'
      : null,
  streak: needs.contains(Fact.streak) ? 12 : 0,
  nextMilestone: needs.contains(Fact.streak) ? 25 : 5,
  streakAtRisk: needs.contains(Fact.streakAtRisk),
  recentPr: needs.contains(Fact.recentPr) ? 'Squat 100 kg × 5' : null,
  neglectedGroup: needs.contains(Fact.neglectedGroup) ? 'Hamstrings' : null,
  neglectedDays: needs.contains(Fact.neglectedGroup) ? 9 : null,
  daysSinceLastWorkout: needs.contains(Fact.daysSinceLastWorkout) ? 6 : null,
);

void main() {
  test('template pool sizes and safety', () {
    int n(ReminderSlot s) => reminderTemplates.where((t) => t.slot == s).length;
    expect(
      [
        n(ReminderSlot.morning),
        n(ReminderSlot.afternoon),
        n(ReminderSlot.evening),
      ].every((x) => x >= 8),
      isTrue,
    );
    expect(n(ReminderSlot.gapNudge), greaterThanOrEqualTo(6));
    final evening = reminderTemplates.where(
      (t) => t.slot == ReminderSlot.evening,
    );
    expect(evening.where((t) => t.cheeky).length, greaterThanOrEqualTo(3));
    expect(evening.where((t) => !t.cheeky).length, greaterThanOrEqualTo(3));
    for (final s in ReminderSlot.values) {
      expect(
        reminderTemplates.any(
          (t) => t.slot == s && t.needs.isEmpty && !t.cheeky,
        ),
        isTrue,
        reason: '$s needs a fact-free, non-cheeky fallback',
      );
    }
    expect(
      reminderTemplates.map((t) => t.id).toSet().length,
      reminderTemplates.length,
    );
    final banned = RegExp(
      r'\b(fat|belly|flabby|lazy|ugly|skinny|weight loss|lose weight|body)\b',
      caseSensitive: false,
    );
    for (final t in reminderTemplates) {
      expect(
        banned.hasMatch('${t.title} ${t.body(fullFacts)}'),
        isFalse,
        reason: t.id,
      );
    }
  });

  test(
    'every template renders without null, with all facts or only its needs',
    () {
      for (final t in reminderTemplates) {
        for (final facts in [fullFacts, onlyNeeded(t.needs)]) {
          final text = '${t.title} ${t.body(facts)}';
          expect(text.contains('null'), isFalse, reason: '${t.id}: $text');
          expect(t.body(facts).trim(), isNotEmpty, reason: t.id);
        }
      }
    },
  );

  test('the three agreed example lines exist', () {
    final bodies = reminderTemplates.map((t) => t.body(fullFacts)).toList();
    expect(
      bodies.any(
        (b) => b.contains(
          'Push Day today 💪 Last time: Bench Press 80 kg × 8. One more rep?',
        ),
      ),
      isTrue,
    );
    expect(
      bodies.any(
        (b) => b.contains(
          "Still on for Push Day? Hamstrings haven't seen you in 9 days.",
        ),
      ),
      isTrue,
    );
    expect(
      bodies.any(
        (b) => b.contains(
          "Your 12-workout streak is looking nervous 👀 There's still time.",
        ),
      ),
      isTrue,
    );
  });

  test('cheeky only when streak >= 3 or at risk', () {
    for (var i = 0; i < 50; i++) {
      final m = compose(
        ReminderSlot.evening,
        factsWith(streak: 1, atRisk: false),
        recentIds: const [],
        rng: Random(i),
      );
      expect(
        reminderTemplates.firstWhere((t) => t.id == m.templateId).cheeky,
        isFalse,
      );
    }
    var sawCheeky = false;
    for (var i = 0; i < 100; i++) {
      final m = compose(
        ReminderSlot.evening,
        factsWith(streak: 5, atRisk: false),
        recentIds: const [],
        rng: Random(i),
      );
      sawCheeky |= reminderTemplates
          .firstWhere((t) => t.id == m.templateId)
          .cheeky;
    }
    expect(sawCheeky, isTrue);
  });

  test('needs respected and recent ids avoided', () {
    final m = compose(
      ReminderSlot.morning,
      const ReminderFacts(streak: 0, nextMilestone: 5, streakAtRisk: false),
      recentIds: const [],
      rng: Random(1),
    );
    expect(
      reminderTemplates.firstWhere((t) => t.id == m.templateId).needs,
      isEmpty,
    );
    final ids = <String>[];
    for (var i = 0; i < 8; i++) {
      ids.add(
        compose(
          ReminderSlot.morning,
          fullFacts,
          recentIds: ids,
          rng: Random(i),
        ).templateId,
      );
    }
    expect(ids.toSet().length, 8);
  });

  test('falls back to a recent id when nothing else is eligible', () {
    const bare = ReminderFacts(
      streak: 0,
      nextMilestone: 5,
      streakAtRisk: false,
    );
    final only = reminderTemplates
        .where((t) => t.slot == ReminderSlot.morning && t.needs.isEmpty)
        .map((t) => t.id)
        .toList();
    final m = compose(
      ReminderSlot.morning,
      bare,
      recentIds: only,
      rng: Random(3),
    );
    expect(only, contains(m.templateId));
  });
}
