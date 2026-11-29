import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../domain/body_fat.dart';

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
