import 'package:drift/drift.dart';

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

  /// Emits whenever any measurement changes.
  Stream<Map<int, Measurement?>> watchLatestPerType() => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {_db.measurements, _db.measurementTypes},
      )
      .watch()
      .asyncMap((_) => latestPerType());
}
