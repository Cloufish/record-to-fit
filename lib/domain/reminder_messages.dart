/// Offline reminder wording: template pools per slot and the picker.
///
/// Tone: morning is a friendly plan, afternoon a nudge, evening a last call
/// (cheeky when the streak is worth teasing, firm and friendly otherwise), gap
/// nudges are warm. Jokes target the streak and the equipment, never the
/// person; nothing mentions the body, weight loss or appearance.
library;

import 'dart:math';

enum ReminderSlot { morning, afternoon, evening, gapNudge }

/// What a template may ask for. A template is only eligible when every fact it
/// declares is present, so its body can use them without null checks.
enum Fact {
  routineName,
  lastBestSet,
  streak,
  streakAtRisk,
  recentPr,
  neglectedGroup,
  daysSinceLastWorkout,
}

class ReminderFacts {
  const ReminderFacts({
    this.routineName,
    this.lastBestSet,
    required this.streak,
    required this.nextMilestone,
    required this.streakAtRisk,
    this.recentPr,
    this.neglectedGroup,
    this.neglectedDays,
    this.daysSinceLastWorkout,
  });

  /// The planned routine's name; null on unplanned days and for a planned day
  /// without a (surviving) routine, which is shown as "Workout".
  final String? routineName;

  /// e.g. "Bench Press 80 kg × 8".
  final String? lastBestSet;
  final int streak;
  final int nextMilestone;
  final bool streakAtRisk;

  /// e.g. "Squat 100 kg × 5".
  final String? recentPr;

  /// Muscle group label, always set together with [neglectedDays].
  final String? neglectedGroup;
  final int? neglectedDays;
  final int? daysSinceLastWorkout;

  bool has(Fact f) => switch (f) {
    Fact.routineName => routineName != null,
    Fact.lastBestSet => lastBestSet != null,
    Fact.streak => streak > 0,
    Fact.streakAtRisk => streakAtRisk,
    Fact.recentPr => recentPr != null,
    Fact.neglectedGroup => neglectedGroup != null && neglectedDays != null,
    Fact.daysSinceLastWorkout => daysSinceLastWorkout != null,
  };
}

class ReminderTemplate {
  const ReminderTemplate({
    required this.id,
    required this.slot,
    this.needs = const {},
    this.cheeky = false,
    required this.title,
    required this.body,
  });

  final String id;
  final ReminderSlot slot;
  final Set<Fact> needs;

  /// Only eligible when the streak is >= 3 or at risk.
  final bool cheeky;
  final String title;
  final String Function(ReminderFacts) body;
}

class ReminderMessage {
  const ReminderMessage({
    required this.templateId,
    required this.title,
    required this.body,
  });

  final String templateId;
  final String title;
  final String body;
}

String _days(int n) => n == 1 ? '1 day' : '$n days';

String _more(int n) => n == 1 ? '1 more workout' : '$n more workouts';

/// "haven't" for plural group labels (Hamstrings), "hasn't" for the rest.
String _haveNot(String group) => group.endsWith('s') ? "haven't" : "hasn't";

final List<ReminderTemplate> reminderTemplates = [
  // Morning: friendly plan.
  ReminderTemplate(
    id: 'am-last-best',
    slot: ReminderSlot.morning,
    needs: {Fact.routineName, Fact.lastBestSet},
    title: 'Workout day 💪',
    body: (f) =>
        '${f.routineName} today 💪 Last time: ${f.lastBestSet}. One more rep?',
  ),
  ReminderTemplate(
    id: 'am-routine',
    slot: ReminderSlot.morning,
    needs: {Fact.routineName},
    title: 'On the plan today',
    body: (f) =>
        '${f.routineName} is on the plan today. Future you says '
        'thanks 🙌',
  ),
  const ReminderTemplate(
    id: 'am-plain',
    slot: ReminderSlot.morning,
    title: 'Training day',
    body: _amPlain,
  ),
  ReminderTemplate(
    id: 'am-streak',
    slot: ReminderSlot.morning,
    needs: {Fact.streak},
    title: 'Keep it rolling',
    body: (f) => 'Streak at ${f.streak} and counting 🔥 Today keeps it going.',
  ),
  ReminderTemplate(
    id: 'am-milestone',
    slot: ReminderSlot.morning,
    needs: {Fact.streak},
    title: 'Next milestone',
    body: (f) =>
        '${_more(f.nextMilestone - f.streak)} to reach streak '
        '${f.nextMilestone}. Today counts as one 🎯',
  ),
  ReminderTemplate(
    id: 'am-pr',
    slot: ReminderSlot.morning,
    needs: {Fact.recentPr},
    title: 'Still warm',
    body: (f) =>
        'Your PR is still warm: ${f.recentPr} 🏆 Let\'s see what today brings.',
  ),
  ReminderTemplate(
    id: 'am-beat-best',
    slot: ReminderSlot.morning,
    needs: {Fact.lastBestSet},
    title: 'Beat your last one',
    body: (f) => 'Good day to beat ${f.lastBestSet}. Just saying 💪',
  ),
  ReminderTemplate(
    id: 'am-days-since',
    slot: ReminderSlot.morning,
    needs: {Fact.daysSinceLastWorkout},
    title: 'Back at it',
    body: (f) =>
        "It's been ${_days(f.daysSinceLastWorkout!)} since your last "
        'session. Today is a great day for the next one.',
  ),
  ReminderTemplate(
    id: 'am-neglected',
    slot: ReminderSlot.morning,
    needs: {Fact.routineName, Fact.neglectedGroup},
    title: 'Plan for today',
    body: (f) =>
        '${f.routineName} today, and ${f.neglectedGroup} ${_haveNot(f.neglectedGroup!)} '
        'had a turn in ${_days(f.neglectedDays!)} 👋',
  ),

  // Afternoon: a nudge.
  ReminderTemplate(
    id: 'pm-neglected',
    slot: ReminderSlot.afternoon,
    needs: {Fact.routineName, Fact.neglectedGroup},
    title: 'Still on for today?',
    body: (f) =>
        'Still on for ${f.routineName}? ${f.neglectedGroup} '
        "${_haveNot(f.neglectedGroup!)} seen you in ${_days(f.neglectedDays!)}.",
  ),
  const ReminderTemplate(
    id: 'pm-short',
    slot: ReminderSlot.afternoon,
    title: 'Quick reminder',
    body: _pmShort,
  ),
  ReminderTemplate(
    id: 'pm-routine',
    slot: ReminderSlot.afternoon,
    needs: {Fact.routineName},
    title: 'Not yet today',
    body: (f) =>
        '${f.routineName} still hasn\'t happened today. Got 30 '
        'minutes? ⏱️',
  ),
  ReminderTemplate(
    id: 'pm-last-best',
    slot: ReminderSlot.afternoon,
    needs: {Fact.lastBestSet},
    title: 'Afternoon check-in',
    body: (f) => 'Last time was ${f.lastBestSet}. Feels beatable? 👀',
  ),
  ReminderTemplate(
    id: 'pm-streak',
    slot: ReminderSlot.afternoon,
    needs: {Fact.streak},
    title: 'Your streak says hi',
    body: (f) =>
        'Your streak is at ${f.streak}. Today\'s session adds one more 🔥',
  ),
  const ReminderTemplate(
    id: 'pm-bag',
    slot: ReminderSlot.afternoon,
    title: 'Gym bag check',
    body: _pmBag,
  ),
  ReminderTemplate(
    id: 'pm-pr',
    slot: ReminderSlot.afternoon,
    needs: {Fact.recentPr},
    title: 'Still riding that PR?',
    body: (f) => '${f.recentPr} was a PR. Back it up today?',
  ),
  ReminderTemplate(
    id: 'pm-days-since',
    slot: ReminderSlot.afternoon,
    needs: {Fact.daysSinceLastWorkout},
    title: 'Reset the clock',
    body: (f) =>
        '${_days(f.daysSinceLastWorkout!)} since your last workout. A '
        'session today resets the clock ⏱️',
  ),
  ReminderTemplate(
    id: 'pm-at-risk',
    slot: ReminderSlot.afternoon,
    needs: {Fact.streak, Fact.streakAtRisk},
    title: 'Streak needs you today',
    body: (f) =>
        'Heads up: your ${f.streak}-workout streak needs a session today '
        'to stay alive.',
  ),

  // Evening: last call. Cheeky ones only when the streak earns the joke.
  ReminderTemplate(
    id: 'eve-nervous',
    slot: ReminderSlot.evening,
    needs: {Fact.streak},
    cheeky: true,
    title: 'Last call',
    body: (f) =>
        'Your ${f.streak}-workout streak is looking nervous 👀 '
        "There's still time.",
  ),
  ReminderTemplate(
    id: 'eve-thread',
    slot: ReminderSlot.evening,
    needs: {Fact.streak, Fact.streakAtRisk},
    cheeky: true,
    title: 'Streak on a thread',
    body: (f) =>
        'Your ${f.streak}-workout streak is hanging by a thread 🧵 '
        'One session keeps it alive.',
  ),
  const ReminderTemplate(
    id: 'eve-barbell',
    slot: ReminderSlot.evening,
    cheeky: true,
    title: 'Last call',
    body: _eveBarbell,
  ),
  const ReminderTemplate(
    id: 'eve-dumbbells',
    slot: ReminderSlot.evening,
    cheeky: true,
    title: 'Missing persons',
    body: _eveDumbbells,
  ),
  ReminderTemplate(
    id: 'eve-trainers',
    slot: ReminderSlot.evening,
    needs: {Fact.routineName},
    cheeky: true,
    title: 'Trainers by the door',
    body: (f) =>
        'Your trainers are by the door, giving you the look 👟 '
        '${f.routineName} is still open.',
  ),
  const ReminderTemplate(
    id: 'eve-plain',
    slot: ReminderSlot.evening,
    title: 'Last call',
    body: _evePlain,
  ),
  ReminderTemplate(
    id: 'eve-routine',
    slot: ReminderSlot.evening,
    needs: {Fact.routineName},
    title: 'Still waiting',
    body: (f) =>
        '${f.routineName} is still waiting. Twenty minutes is enough to '
        'keep the plan.',
  ),
  ReminderTemplate(
    id: 'eve-last-best',
    slot: ReminderSlot.evening,
    needs: {Fact.lastBestSet},
    title: 'Evening session?',
    body: (f) =>
        'Evening session? Last time: ${f.lastBestSet}. Same again, or one '
        'more rep?',
  ),
  ReminderTemplate(
    id: 'eve-streak',
    slot: ReminderSlot.evening,
    needs: {Fact.streak},
    title: 'Streak check',
    body: (f) =>
        'Streak check: ${f.streak} planned '
        '${f.streak == 1 ? 'workout' : 'workouts'} in a row. '
        'Let\'s make it ${f.streak + 1}.',
  ),
  ReminderTemplate(
    id: 'eve-neglected',
    slot: ReminderSlot.evening,
    needs: {Fact.neglectedGroup},
    title: 'Evening idea',
    body: (f) =>
        '${f.neglectedGroup} ${_haveNot(f.neglectedGroup!)} had attention in '
        '${_days(f.neglectedDays!)}. A short session tonight?',
  ),
  ReminderTemplate(
    id: 'eve-pr',
    slot: ReminderSlot.evening,
    needs: {Fact.recentPr},
    title: 'Keep the momentum',
    body: (f) =>
        'Recent PR: ${f.recentPr} 🏆 Keep that momentum going tonight.',
  ),

  // Gap nudges: warm, never guilt-heavy.
  const ReminderTemplate(
    id: 'gap-miss-you',
    slot: ReminderSlot.gapNudge,
    title: 'We miss you 💙',
    body: _gapMissYou,
  ),
  ReminderTemplate(
    id: 'gap-ease-back',
    slot: ReminderSlot.gapNudge,
    needs: {Fact.daysSinceLastWorkout},
    title: 'Ease back in',
    body: (f) =>
        "It's been ${_days(f.daysSinceLastWorkout!)} since your last workout. "
        'Ease back in with something short?',
  ),
  const ReminderTemplate(
    id: 'gap-weights',
    slot: ReminderSlot.gapNudge,
    title: 'Ready when you are',
    body: _gapWeights,
  ),
  const ReminderTemplate(
    id: 'gap-door',
    slot: ReminderSlot.gapNudge,
    title: 'Door is open',
    body: _gapDoor,
  ),
  ReminderTemplate(
    id: 'gap-one-set',
    slot: ReminderSlot.gapNudge,
    needs: {Fact.daysSinceLastWorkout},
    title: 'Just one set',
    body: (f) =>
        '${_days(f.daysSinceLastWorkout!)} is nothing. Starting again takes '
        'one set 💪',
  ),
  ReminderTemplate(
    id: 'gap-neglected',
    slot: ReminderSlot.gapNudge,
    needs: {Fact.neglectedGroup},
    title: 'Easy session?',
    body: (f) =>
        '${f.neglectedGroup} ${_haveNot(f.neglectedGroup!)} had a turn in '
        '${_days(f.neglectedDays!)}. Ready for an easy session?',
  ),
  const ReminderTemplate(
    id: 'gap-fresh-start',
    slot: ReminderSlot.gapNudge,
    title: 'Fresh start',
    body: _gapFreshStart,
  ),
];

String _amPlain(ReminderFacts f) =>
    'Training day! Pick a time that works and put it in the diary 📅';
String _pmShort(ReminderFacts f) =>
    'Quick reminder: today is a training day. A short session beats a '
    'skipped one ⏱️';
String _pmBag(ReminderFacts f) =>
    'Your gym bag is feeling neglected 🎒 Today is the day.';
String _eveBarbell(ReminderFacts f) =>
    'The barbell has asked about you twice. Awkward 🏋️';
String _eveDumbbells(ReminderFacts f) =>
    'Your dumbbells filed a missing-person report 🕵️ Quick session before '
    'bed?';
String _evePlain(ReminderFacts f) =>
    "Last call for today's workout. Even a short one counts ⏰";
String _gapMissYou(ReminderFacts f) =>
    'We miss you 💙 No pressure, even 15 minutes counts.';
String _gapWeights(ReminderFacts f) =>
    'The weights are still here, ready when you are 🏋️';
String _gapDoor(ReminderFacts f) =>
    'A short workout is all it takes to get going again. The door is open 🚪';
String _gapFreshStart(ReminderFacts f) =>
    'A fresh start is always one workout away 🌱';

/// Picks a template for [slot]: the slot matches, every need is present, and
/// cheeky ones only appear when the streak is >= 3 or at risk. Ids in
/// [recentIds] are avoided when an alternative exists.
ReminderMessage compose(
  ReminderSlot slot,
  ReminderFacts facts, {
  required List<String> recentIds,
  required Random rng,
}) {
  final cheekyOk = facts.streak >= 3 || facts.streakAtRisk;
  final eligible = [
    for (final t in reminderTemplates)
      if (t.slot == slot && (cheekyOk || !t.cheeky) && t.needs.every(facts.has))
        t,
  ];
  final fresh = [
    for (final t in eligible)
      if (!recentIds.contains(t.id)) t,
  ];
  final pool = fresh.isNotEmpty ? fresh : eligible;
  final t = pool[rng.nextInt(pool.length)];
  return ReminderMessage(templateId: t.id, title: t.title, body: t.body(facts));
}
