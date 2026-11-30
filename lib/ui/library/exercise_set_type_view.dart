import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../domain/best_set.dart';
import '../../domain/bodyweight_load.dart';
import '../../domain/set_type.dart';
import '../common/labels.dart';
import 'exercise_detail_screen.dart' show exerciseProvider;

/// Volume of one set of an exercise with body weight counted, using the
/// owner's share and the body weight on the set's day.
final exerciseLoadProvider = Provider.autoDispose.family<SetLoad, String>((
  ref,
  exerciseId,
) {
  final exercise = ref.watch(exerciseProvider(exerciseId)).value;
  final shares = ref.watch(bodyWeightSharesProvider).value ?? const {};
  final history = ref.watch(bodyWeightHistoryProvider).value ?? const [];
  return (WorkoutSet s) => setLoadKg(
    s,
    name: exercise?.name ?? exerciseId,
    category: exercise?.category,
    share: shares[exerciseId],
    history: history,
  );
});

/// The set type picked on each exercise's page this session (memory only).
class ExerciseSetTypeChoice extends Notifier<Map<String, SetType>> {
  @override
  Map<String, SetType> build() => const {};

  void choose(String exerciseId, SetType type) =>
      state = {...state, exerciseId: type};
}

final exerciseSetTypeChoiceProvider =
    NotifierProvider<ExerciseSetTypeChoice, Map<String, SetType>>(
      ExerciseSetTypeChoice.new,
    );

/// Chips to pick which set type the charts and records show. Nothing when the
/// history has a single type.
class SetTypeChips extends ConsumerWidget {
  const SetTypeChips({
    required this.exerciseId,
    required this.types,
    required this.selected,
    super.key,
  });

  final String exerciseId;
  final List<SetType> types;
  final SetType selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (types.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (final t in types)
            ChoiceChip(
              key: ValueKey('set-type-${t.name}'),
              label: Text(setTypeLabel(t)),
              selected: t == selected,
              onSelected: (_) => ref
                  .read(exerciseSetTypeChoiceProvider.notifier)
                  .choose(exerciseId, t),
            ),
        ],
      ),
    );
  }
}
