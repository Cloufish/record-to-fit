import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/muscle_volume.dart';

/// Asks for a body weight when bodyweight sets are in [sets] but none is
/// logged, so their volume is counted without body weight.
class BodyWeightHint extends ConsumerWidget {
  const BodyWeightHint({super.key, required this.sets});

  final List<MuscleSet> sets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(bodyWeightHistoryProvider);
    if (!history.hasValue || history.value!.isNotEmpty) {
      return const SizedBox.shrink();
    }
    if (!sets.any((s) => !s.isWarmup && s.usesBodyWeight)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        key: const Key('bodyweight-hint'),
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Log your body weight to count bodyweight exercises',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
