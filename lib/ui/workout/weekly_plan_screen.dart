import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/routine_repo.dart';
import '../../domain/plan.dart';
import '../../platform/reminder_scheduler.dart';
import '../routines/routines_screen.dart';
import '../common/insets.dart';

const _dayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _rest = -1;
const _genericWorkout = -2;

/// Seven rows (Mon-Sun), each "Rest" or a routine. Saves on every change.
class WeeklyPlanScreen extends ConsumerStatefulWidget {
  const WeeklyPlanScreen({super.key});

  @override
  ConsumerState<WeeklyPlanScreen> createState() => _State();
}

class _State extends ConsumerState<WeeklyPlanScreen> {
  Map<int, PatternDay>? _pattern;

  @override
  void initState() {
    super.initState();
    ref.read(planRepoProvider).currentPattern().then((p) {
      if (mounted) setState(() => _pattern = p);
    });
  }

  Future<void> _set(int weekday, int value) async {
    final next = {..._pattern!};
    next[weekday] = switch (value) {
      _rest => const PatternDay(planned: false),
      _genericWorkout => const PatternDay(planned: true),
      _ => PatternDay(planned: true, routineId: value),
    };
    setState(() => _pattern = next);
    await ref.read(planRepoProvider).setWeeklyPattern(next);
    if (mounted) requestReminderRebuildFromUi(ref);
  }

  @override
  Widget build(BuildContext context) {
    final pattern = _pattern;
    final routines = ref.watch(routinesProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly plan')),
      body: pattern == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: withBottomInset(context, EdgeInsets.zero),
              children: [
                for (var w = DateTime.monday; w <= DateTime.sunday; w++)
                  _row(w, pattern[w]!, routines),
              ],
            ),
    );
  }

  Widget _row(int weekday, PatternDay day, List<RoutineWithItems> routines) {
    final ids = {for (final r in routines) r.routine.id};
    final value = !day.planned
        ? _rest
        : (day.routineId != null && ids.contains(day.routineId)
              ? day.routineId!
              : _genericWorkout);
    return ListTile(
      title: Text(_dayNames[weekday - 1]),
      trailing: DropdownButton<int>(
        key: Key('plan-day-$weekday'),
        value: value,
        items: [
          const DropdownMenuItem(value: _rest, child: Text('Rest')),
          if (value == _genericWorkout)
            const DropdownMenuItem(
              value: _genericWorkout,
              child: Text('Workout'),
            ),
          for (final r in routines)
            DropdownMenuItem(value: r.routine.id, child: Text(r.routine.name)),
        ],
        onChanged: (v) {
          if (v != null) _set(weekday, v);
        },
      ),
    );
  }
}
