import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../domain/plan.dart';
import '../../platform/reminder_scheduler.dart';
import '../common/labels.dart';
import '../routines/routines_screen.dart';
import '../../domain/units.dart';
import 'workout_detail_screen.dart';
import 'workout_providers.dart';

/// The sheet's request to start a workout; the caller (which outlives the
/// sheet) performs the start. [routineId] null means an empty workout.
class DayStartRequest {
  const DayStartRequest({this.routineId});
  final int? routineId;
}

/// Bottom sheet for a tapped calendar day. [routineName] is the planned
/// routine's name (null for a deleted routine or an unnamed "Workout").
/// Resolves to a [DayStartRequest] when the user chose to start a workout.
Future<DayStartRequest?> showDaySheet(
  BuildContext context,
  WidgetRef ref,
  DayPlan day, {
  required String? routineName,
}) {
  final today = dayOf(ref.read(workoutClockProvider)());
  return showModalBottomSheet<DayStartRequest>(
    context: context,
    showDragHandle: true,
    builder: (_) => DaySheet(day: day, today: today, routineName: routineName),
  );
}

class DaySheet extends ConsumerWidget {
  const DaySheet({
    super.key,
    required this.day,
    required this.today,
    required this.routineName,
  });

  final DayPlan day;
  final DateTime today;
  final String? routineName;

  /// "Push Day" or "Push Day · ≈ 42 min" once the routine's items are known.
  String _label(WidgetRef ref) {
    final name = routineName ?? 'Workout';
    final id = day.routineId;
    if (id == null) return name;
    final routine = ref
        .watch(routinesProvider)
        .value
        ?.where((r) => r.routine.id == id)
        .firstOrNull;
    if (routine == null) return name;
    final estimate = routineEstimateText(
      routine,
      ref.watch(setSecondsProvider).value ?? SettingsRepo.defaultSetSeconds,
      ref.watch(estimateRatiosProvider).value ?? const {},
    );
    return estimate == null ? name : '$name · $estimate';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = day.date;
    final Widget body;
    if (date.isBefore(today)) {
      body = _PastDay(day: day);
    } else if (date == today) {
      body = _today(context, ref);
    } else if (day.planned) {
      body = _futurePlanned(context, ref);
    } else {
      body = _futureRest(context, ref);
    }
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  formatDate(date),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              body,
            ],
          ),
        ),
      ),
    );
  }

  Widget _today(BuildContext context, WidgetRef ref) {
    void start({int? routineId}) =>
        Navigator.of(context).pop(DayStartRequest(routineId: routineId));

    return Column(
      children: [
        if (day.planned)
          ListTile(
            leading: const Icon(Icons.fitness_center),
            title: Text('Planned: ${_label(ref)}'),
            trailing: FilledButton(
              key: const Key('day-start-planned'),
              onPressed: () => start(routineId: day.routineId),
              child: const Text('Start'),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: const Text('Start empty workout'),
          onTap: () => start(),
        ),
      ],
    );
  }

  Widget _futurePlanned(BuildContext context, WidgetRef ref) => Column(
    children: [
      ListTile(
        leading: const Icon(Icons.fitness_center),
        title: Text('Planned: ${_label(ref)}'),
      ),
      ListTile(
        key: const Key('day-move'),
        leading: const Icon(Icons.event),
        title: const Text('Move to…'),
        onTap: () => _move(context, ref),
      ),
      ListTile(
        key: const Key('day-skip'),
        leading: const Icon(Icons.skip_next),
        title: const Text('Skip'),
        onTap: () => _skip(context, ref),
      ),
    ],
  );

  Widget _futureRest(BuildContext context, WidgetRef ref) => Column(
    children: [
      if (day.skipped)
        ListTile(
          leading: const Icon(Icons.undo),
          title: Text(
            day.neutral ? 'Skipped (undo)' : 'Skipped, counts as missed (undo)',
          ),
          onTap: () async {
            final nav = Navigator.of(context);
            await ref.read(planRepoProvider).clearOverride(day.date);
            requestReminderRebuildFromUi(ref);
            nav.pop();
          },
        ),
      ListTile(
        key: const Key('day-plan-here'),
        leading: const Icon(Icons.add_task),
        title: const Text('Plan a routine here'),
        onTap: () => _planHere(context, ref),
      ),
    ],
  );

  Future<void> _move(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(planRepoProvider);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final planned = {
      for (final p in await repo.planBetween(today, addDays(today, 365)))
        if (p.planned) p.date,
    };
    if (!context.mounted) return;
    final last = addDays(today, 365);
    DateTime? initial;
    for (var d = today; !d.isAfter(last); d = addDays(d, 1)) {
      if (!planned.contains(d)) {
        initial = d;
        break;
      }
    }
    if (initial == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No free day to move to')),
      );
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: last,
      selectableDayPredicate: (d) => !planned.contains(dayOf(d)),
    );
    if (picked == null) return;
    try {
      await repo.moveDay(day.date, picked);
      requestReminderRebuildFromUi(ref);
      nav.pop();
    } on ArgumentError catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text("Couldn't move: ${e.message}")),
      );
    }
  }

  Future<void> _skip(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(planRepoProvider);
    final nav = Navigator.of(context);
    final left = await repo.freeSkipsLeft(day.date);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Skip this day?'),
        content: Text(
          left > 0
              ? 'Use a free skip ($left of 2 left this quarter)'
              : 'No free skips left — this will count as missed',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('confirm-skip'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await repo.skip(day.date);
    requestReminderRebuildFromUi(ref);
    nav.pop();
  }

  Future<void> _planHere(BuildContext context, WidgetRef ref) async {
    final routines = ref.read(routinesProvider).value ?? const [];
    if (routines.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Create a routine first')));
      return;
    }
    final repo = ref.read(planRepoProvider);
    final nav = Navigator.of(context);
    final id = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Plan a routine'),
        children: [
          for (final r in routines)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(r.routine.id),
              child: Text(r.routine.name),
            ),
        ],
      ),
    );
    if (id == null) return;
    await repo.planOn(day.date, id);
    requestReminderRebuildFromUi(ref);
    nav.pop();
  }
}

class _PastDay extends ConsumerWidget {
  const _PastDay({required this.day});

  final DayPlan day;

  String _subtitle(WidgetRef ref, Workout w) {
    final kg = ref.watch(workoutVolumeKgProvider(w.id)).value ?? 0;
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    return [
      formatDateTime(w.startedAt),
      if (kg > 0) formatVolume(kg, unit),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<Workout>>(
      future: ref.read(workoutRepoProvider).workoutsOn(day.date),
      builder: (context, snap) {
        final workouts = snap.data;
        if (workouts == null) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          );
        }
        if (workouts.isEmpty) {
          return const ListTile(title: Text('No workouts this day'));
        }
        return Column(
          children: [
            for (final w in workouts)
              ListTile(
                leading: const Icon(Icons.fitness_center),
                title: Text(w.routineName ?? 'Workout'),
                subtitle: Text(_subtitle(ref, w)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(
                    MaterialPageRoute<void>(
                      builder: (_) => WorkoutDetailScreen(workoutId: w.id),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
