import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/muscles.dart';
import '../../domain/plan.dart';
import '../../domain/recovery.dart';
import '../common/body_map.dart';
import '../progress/muscle_volume_providers.dart';
import '../type.dart';

/// Recovery per muscle group from the last three days of sets, live.
final recoveryProvider =
    Provider.autoDispose<AsyncValue<Map<MuscleGroup, GroupRecovery>>>((ref) {
      final now = ref.watch(workoutClockProvider)();
      final today = dayOf(now);
      // Three whole days back cover the longest recovery time (72 h).
      final sets = ref.watch(
        rangeSetsProvider((addDays(today, -3), addDays(today, 1))),
      );
      return sets.whenData((s) => muscleRecovery(s, now));
    });

/// "in 5 h", "in 20 h", "in 2 days": when a group will be fresh.
String freshInText(DateTime freshAt, DateTime now) {
  final hours = (freshAt.difference(now).inMinutes / 60).ceil();
  if (hours <= 24) return 'in ${hours < 1 ? 1 : hours} h';
  final days = (hours / 24).round();
  return days == 1 ? 'in 1 day' : 'in $days days';
}

/// The Workout tab's muscle recovery: the figure shaded by recent fatigue,
/// what needs rest, what is still recovering and when it will be fresh.
class RecoveryCard extends ConsumerWidget {
  const RecoveryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recovery = ref.watch(recoveryProvider).value;
    if (recovery == null) return const SizedBox.shrink();
    final now = ref.read(workoutClockProvider)();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;

    List<GroupRecovery> inState(RecoveryState s) => [
      for (final g in MuscleGroup.values)
        if (recovery[g]!.state == s && g != MuscleGroup.neck) recovery[g]!,
    ]..sort((a, b) => b.fatigue.compareTo(a.fatigue));
    final rest = inState(RecoveryState.needsRest);
    final recovering = inState(RecoveryState.recovering);
    final allFresh = rest.isEmpty && recovering.isEmpty;
    final shade = recoveryIntensity(recovery);

    Widget section(String label, List<GroupRecovery> groups) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: labelQuiet(theme.textTheme.labelLarge, color: muted),
          ),
          const SizedBox(height: 2),
          for (final g in groups)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    g.group.label,
                    style: vary(theme.textTheme.bodyLarge, weight: 620),
                  ),
                ),
                if (g.freshAt != null)
                  Text(
                    'fresh ${freshInText(g.freshAt!, now)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
              ],
            ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: DecoratedBox(
        key: const Key('recovery-card'),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Muscle recovery',
                style: vary(theme.textTheme.titleMedium, weight: 680),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BodyMap(side: BodySide.front, intensity: shade, height: 132),
                  const SizedBox(width: 4),
                  BodyMap(side: BodySide.back, intensity: shade, height: 132),
                  const SizedBox(width: 16),
                  Expanded(
                    child: allFresh
                        ? Text(
                            'Everything is fresh. Nothing trained hard in '
                            'the last three days.',
                            key: const Key('recovery-all-fresh'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (rest.isNotEmpty) section('Needs rest', rest),
                              if (recovering.isNotEmpty)
                                section('Recovering', recovering),
                              Text(
                                'The rest is fresh.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
