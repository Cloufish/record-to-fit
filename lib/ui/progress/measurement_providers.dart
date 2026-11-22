import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../data/providers.dart';

final activeMeasurementTypesProvider = StreamProvider<List<MeasurementType>>(
  (ref) => ref.watch(measurementRepoProvider).watchActiveTypes(),
);

final allMeasurementTypesProvider = StreamProvider<List<MeasurementType>>(
  (ref) => ref.watch(measurementRepoProvider).watchAllTypes(),
);

final latestMeasurementsProvider = StreamProvider<Map<int, Measurement?>>(
  (ref) => ref.watch(measurementRepoProvider).watchLatestPerType(),
);

final measurementHistoryProvider =
    StreamProvider.family<List<Measurement>, int>(
      (ref, typeId) => ref.watch(measurementRepoProvider).watchHistory(typeId),
    );
