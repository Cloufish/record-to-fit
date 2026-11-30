import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/units.dart';
import 'workout_detail_screen.dart';
import 'workout_providers.dart';
import '../common/labels.dart';
import '../common/insets.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(workoutHistoryProvider);
    final unit = ref.watch(weightUnitProvider).value ?? WeightUnit.kg;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('No workouts yet'));
          }
          return ListView.builder(
            padding: withBottomInset(context, EdgeInsets.zero),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final w = list[i];
              final mins = w.finishedAt?.difference(w.startedAt).inMinutes;
              final sets = ref.watch(workoutSetCountProvider(w.id)).value;
              final kg = ref.watch(workoutVolumeKgProvider(w.id)).value ?? 0;
              return ListTile(
                title: Text(w.routineName ?? 'Workout'),
                subtitle: Text(
                  [
                    formatDateTime(w.startedAt),
                    if (mins != null) '$mins min',
                    if (sets != null) '$sets ${sets == 1 ? 'set' : 'sets'}',
                    if (kg > 0) formatVolume(kg, unit),
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => WorkoutDetailScreen(workoutId: w.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
