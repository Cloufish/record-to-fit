import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/fitness_levels.dart';
import 'measurement_providers.dart';

typedef Levels = Map<FitnessComponent, ComponentLevel>;

/// Levels now and as of one month ago.
class FitnessProfile {
  const FitnessProfile({required this.now, required this.monthAgo});
  final Levels now;
  final Levels monthAgo;
}

/// Sets are fetched this far back: a lapsed component anchors at its last
/// qualifying set (its level reaches 0 after about 154 days) and then looks
/// 118 days further back.
/// Beyond this limit a lapsed component finds no windows, so its label turns
/// into "Not enough data yet" even though its level is already 0.
const _historyDays = 400;

final fitnessProfileProvider = FutureProvider.autoDispose<FitnessProfile>((
  ref,
) async {
  final asOf = ref.watch(workoutClockProvider)();
  final tags = await ref.watch(routinePhaseTagsProvider.future);
  final bodyFat = await ref.watch(bodyFatSourcesProvider.future);
  final raw = await ref
      .watch(workoutRepoProvider)
      .setsBetween(
        DateTime(asOf.year, asOf.month, asOf.day - _historyDays),
        DateTime(asOf.year, asOf.month, asOf.day + 1),
      );
  final sets = [for (final (s, e) in raw) LoggedSetFull.from(s, e)];
  Levels at(DateTime d) =>
      computeLevels(asOf: d, sets: sets, bodyFat: bodyFat, phaseTags: tags);
  return FitnessProfile(
    now: at(asOf),
    monthAgo: at(DateTime(asOf.year, asOf.month, asOf.day - 30, 12)),
  );
});
