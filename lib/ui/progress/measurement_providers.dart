import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../domain/body_fat.dart';
import '../../domain/fitness_levels.dart';

final activeMeasurementTypesProvider = StreamProvider<List<MeasurementType>>(
  (ref) => ref.watch(measurementRepoProvider).watchActiveTypes(),
);

final allMeasurementTypesProvider = StreamProvider<List<MeasurementType>>(
  (ref) => ref.watch(measurementRepoProvider).watchAllTypes(),
);

final latestMeasurementsProvider = StreamProvider<Map<int, Measurement?>>(
  (ref) => ref.watch(measurementRepoProvider).watchLatestPerType(),
);

final bodyProfileProvider = StreamProvider<BodyProfile>(
  (ref) => ref.watch(settingsRepoProvider).watchBodyProfile(),
);

final measurementRolesProvider = StreamProvider<MeasurementRoles>(
  (ref) => ref.watch(settingsRepoProvider).watchMeasurementRoles(),
);

/// Derived body fat estimates; empty until sex, height and roles are set.
final bodyFatSeriesProvider = StreamProvider<List<(DateTime, double)>>((ref) {
  final profile = ref.watch(bodyProfileProvider).value;
  final roles = ref.watch(measurementRolesProvider).value;
  final sex = profile?.sex;
  final height = profile?.heightCm;
  if (sex == null || height == null || roles == null) {
    return Stream.value(const []);
  }
  return ref
      .watch(measurementRepoProvider)
      .watchBodyFatSeries(sex: sex, heightCm: height, roles: roles);
});

final measurementHistoryProvider =
    StreamProvider.family<List<Measurement>, int>(
      (ref, typeId) => ref.watch(measurementRepoProvider).watchHistory(typeId),
    );

/// Every body fat source with readings: the entered body fat %, the tape
/// estimate and the waist size. Sources without readings are left out.
final bodyFatSourcesProvider = StreamProvider<List<BodyFatSeries>>((
  ref,
) async* {
  final roles = ref.watch(measurementRolesProvider).value;
  final tape = ref.watch(bodyFatSeriesProvider).value ?? const [];
  if (roles == null) {
    yield const [];
    return;
  }
  final repo = ref.watch(measurementRepoProvider);
  await for (final _ in repo.watchChanges()) {
    final entered = await repo.valueSeries(roles.bodyFat);
    final waist = await repo.valueSeries(roles.waist);
    yield [
      if (entered.isNotEmpty) BodyFatSeries(BodyFatSource.entered, entered),
      if (tape.isNotEmpty) BodyFatSeries(BodyFatSource.tape, tape),
      if (waist.isNotEmpty) BodyFatSeries(BodyFatSource.waist, waist),
    ];
  }
});
