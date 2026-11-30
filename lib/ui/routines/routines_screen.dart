import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/routine_repo.dart';
import '../../data/settings_repo.dart';
import '../../domain/routine_colors.dart';
import '../../domain/routine_estimate.dart';
import '../../domain/routine_set_type.dart';
import '../../domain/set_type.dart';
import '../workout/start_workout.dart';
import 'color_swatch_row.dart';
import 'routine_editor_screen.dart';
import 'routine_name_dialog.dart';
import '../common/insets.dart';

final routinesProvider = StreamProvider<List<RoutineWithItems>>(
  (ref) => ref.watch(routineRepoProvider).watchAll(),
);

/// "≈ 42 min" for [data], or null for a routine without exercises.
String? routineEstimateText(RoutineWithItems data, int setSeconds) {
  final seconds = estimateRoutineSeconds([
    for (final (item, exercise) in data.items)
      EstimateItem(
        sets: item.targetSets,
        timedSeconds: effectiveLineType(item, exercise) == SetType.timed
            ? (item.targetSeconds ?? 30)
            : null,
        restSeconds: item.restSeconds,
      ),
  ], setSeconds: setSeconds);
  return seconds == null ? null : formatEstimate(seconds);
}

class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await showRoutineNameDialog(context);
    if (name == null || !context.mounted) return;
    final id = await ref.read(routineRepoProvider).create(name);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RoutineEditorScreen(routineId: id),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Routines')),
      floatingActionButton: FloatingActionButton(
        heroTag: null, // both tabs live in the shell's IndexedStack
        tooltip: 'New routine',
        onPressed: () => _create(context, ref),
        child: const Icon(Icons.add),
      ),
      body: routines.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('No routines yet'));
          }
          return ListView.builder(
            padding: withBottomInset(
              context,
              const EdgeInsets.only(bottom: 88),
            ),
            itemCount: list.length,
            itemBuilder: (context, i) => _RoutineCard(list[i]),
          );
        },
      ),
    );
  }
}

class _RoutineCard extends ConsumerWidget {
  const _RoutineCard(this.data);

  final RoutineWithItems data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = data.routine;
    final n = data.items.length;
    final colorIndex = ref.watch(routineColorsProvider).value?[r.id];
    final estimate = routineEstimateText(
      data,
      ref.watch(setSecondsProvider).value ?? SettingsRepo.defaultSetSeconds,
    );
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: colorIndex == null
            ? null
            : RoutineColorDot(
                key: Key('routine-dot-${r.id}'),
                color: routineColorAt(colorIndex),
                size: 14,
              ),
        title: Text(r.name),
        subtitle: Text(
          '$n ${n == 1 ? 'exercise' : 'exercises'} · ${r.timesPerWeek}x per week'
          '${estimate == null ? '' : ' · $estimate'}',
        ),
        trailing: FilledButton.tonal(
          onPressed: () => startWorkout(context, ref, routineId: r.id),
          child: const Text('Start'),
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RoutineEditorScreen(routineId: r.id),
          ),
        ),
      ),
    );
  }
}
