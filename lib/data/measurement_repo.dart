import 'package:drift/drift.dart';

import '../domain/body_fat.dart';
import 'db.dart';

class MeasurementRepo {
  MeasurementRepo(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$MeasurementTypesTable, MeasurementType> _types() =>
      _db.select(_db.measurementTypes)..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.id),
      ]);

  Stream<List<MeasurementType>> watchActiveTypes() =>
      (_types()..where((t) => t.active.equals(true))).watch();

  /// Active and hidden types (for the manage screen).
  Stream<List<MeasurementType>> watchAllTypes() => _types().watch();

  Future<int> addType(String name, {String unit = 'cm'}) async {
    final maxOrder = _db.measurementTypes.sortOrder.max();
    final row = await (_db.selectOnly(
      _db.measurementTypes,
    )..addColumns([maxOrder])).getSingle();
    final next = (row.read(maxOrder) ?? -1) + 1;
    return _db
        .into(_db.measurementTypes)
        .insert(
          MeasurementTypesCompanion.insert(
            name: name,
            unit: unit,
            sortOrder: next,
          ),
        );
  }

  /// Removing a type deactivates it; its history is kept.
  Future<void> setActive(int typeId, bool active) =>
      (_db.update(_db.measurementTypes)..where((t) => t.id.equals(typeId)))
          .write(MeasurementTypesCompanion(active: Value(active)));

  Future<void> reorderTypes(List<int> orderedIds) => _db.transaction(() async {
    for (var i = 0; i < orderedIds.length; i++) {
      await (_db.update(_db.measurementTypes)
            ..where((t) => t.id.equals(orderedIds[i])))
          .write(MeasurementTypesCompanion(sortOrder: Value(i)));
    }
  });

  /// [value] is in the type's storage unit (kg for body weight, else cm).
  Future<void> record(int typeId, double value, DateTime at) => _db
      .into(_db.measurements)
      .insert(
        MeasurementsCompanion.insert(typeId: typeId, value: value, takenAt: at),
      );

  /// Records several values (typeId -> stored value) at once, atomically.
  Future<void> recordMany(Map<int, double> values, DateTime at) =>
      _db.transaction(() async {
        for (final e in values.entries) {
          await record(e.key, e.value, at);
        }
      });

  Future<void> updateEntry(int id, {double? value, DateTime? at}) =>
      (_db.update(_db.measurements)..where((m) => m.id.equals(id))).write(
        MeasurementsCompanion(
          value: value == null ? const Value.absent() : Value(value),
          takenAt: at == null ? const Value.absent() : Value(at),
        ),
      );

  Future<void> deleteEntry(int id) =>
      (_db.delete(_db.measurements)..where((m) => m.id.equals(id))).go();

  /// Oldest first.
  Stream<List<Measurement>> watchHistory(int typeId) =>
      (_db.select(_db.measurements)
            ..where((m) => m.typeId.equals(typeId))
            ..orderBy([
              (m) => OrderingTerm.asc(m.takenAt),
              (m) => OrderingTerm.asc(m.id),
            ]))
          .watch();

  Future<Map<int, Measurement?>> latestPerType() async {
    final types = await _db.select(_db.measurementTypes).get();
    final all =
        await (_db.select(_db.measurements)..orderBy([
              (m) => OrderingTerm.asc(m.takenAt),
              (m) => OrderingTerm.asc(m.id),
            ]))
            .get();
    final result = <int, Measurement?>{for (final t in types) t.id: null};
    for (final m in all) {
      result[m.typeId] = m; // ascending, so the last one wins
    }
    return result;
  }

  /// Estimated body fat per local day on which every needed measurement was
  /// logged (hips only for [Sex.female]), oldest first. The latest entry of a
  /// type that day wins; hidden types still count. Days with no valid estimate
  /// are left out.
  Future<List<(DateTime day, double pct)>> bodyFatSeries({
    required Sex sex,
    required double heightCm,
    required MeasurementRoles roles,
  }) async {
    final waistId = roles.waist;
    final neckId = roles.neck;
    final hipsId = sex == Sex.female ? roles.hips : null;
    if (waistId == null || neckId == null) return const [];
    if (sex == Sex.female && hipsId == null) return const [];
    final ids = {waistId, neckId, ?hipsId};
    final rows =
        await (_db.select(_db.measurements)
              ..where((m) => m.typeId.isIn(ids))
              ..orderBy([
                (m) => OrderingTerm.asc(m.takenAt),
                (m) => OrderingTerm.asc(m.id),
              ]))
            .get();
    // day -> typeId -> value; ascending rows, so the latest overwrites.
    final byDay = <DateTime, Map<int, double>>{};
    for (final m in rows) {
      final t = m.takenAt.toLocal();
      byDay.putIfAbsent(DateTime(t.year, t.month, t.day), () => {})[m.typeId] =
          m.value;
    }
    final out = <(DateTime, double)>[];
    for (final e in byDay.entries) {
      final v = e.value;
      final waist = v[waistId];
      final neck = v[neckId];
      if (waist == null || neck == null) continue;
      final pct = navyBodyFat(
        sex: sex,
        heightCm: heightCm,
        waistCm: waist,
        neckCm: neck,
        hipCm: hipsId == null ? null : v[hipsId],
      );
      if (pct != null) out.add((e.key, pct));
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out;
  }

  /// [bodyFatSeries], re-emitted whenever any measurement changes.
  Stream<List<(DateTime day, double pct)>> watchBodyFatSeries({
    required Sex sex,
    required double heightCm,
    required MeasurementRoles roles,
  }) => _db
      .customSelect('SELECT 1', readsFrom: {_db.measurements})
      .watch()
      .asyncMap(
        (_) => bodyFatSeries(sex: sex, heightCm: heightCm, roles: roles),
      );

  /// The latest value of [typeId] per local day, oldest first. Empty for a
  /// null type.
  Future<List<(DateTime day, double value)>> valueSeries(int? typeId) async {
    if (typeId == null) return const [];
    final rows =
        await (_db.select(_db.measurements)
              ..where((m) => m.typeId.equals(typeId))
              ..orderBy([
                (m) => OrderingTerm.asc(m.takenAt),
                (m) => OrderingTerm.asc(m.id),
              ]))
            .get();
    final byDay = <DateTime, double>{};
    for (final m in rows) {
      final t = m.takenAt.toLocal();
      byDay[DateTime(t.year, t.month, t.day)] = m.value;
    }
    return [for (final e in byDay.entries) (e.key, e.value)]
      ..sort((a, b) => a.$1.compareTo(b.$1));
  }

  /// Emits (immediately, then) whenever any measurement changes.
  Stream<void> watchChanges() =>
      _db.customSelect('SELECT 1', readsFrom: {_db.measurements}).watch();

  /// Emits whenever any measurement changes.
  Stream<Map<int, Measurement?>> watchLatestPerType() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {_db.measurements, _db.measurementTypes},
      )
      .watch()
      .asyncMap((_) => latestPerType());
}
