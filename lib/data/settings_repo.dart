import 'package:drift/drift.dart' show StringExpressionOperators;
import 'package:flutter/foundation.dart' show mapEquals;

import '../domain/muscles.dart';
import '../domain/units.dart';
import 'db.dart';

/// Key/value app settings backed by the `Settings` table.
///
/// A missing key means "use the default"; a threshold stored as `off` means
/// warnings are explicitly disabled for that group.
class SettingsRepo {
  SettingsRepo(this._db);

  final AppDatabase _db;

  static const _unitKey = 'weightUnit';
  static const _colorOsAckKey = 'coloros_ack';
  static const _off = 'off';
  static String _thresholdKey(MuscleGroup g) => 'threshold.${g.name}';

  static Map<String, String> _toMap(List<Setting> rows) => {
    for (final r in rows) r.key: r.value,
  };

  Future<Map<String, String>> _all() async =>
      _toMap(await _db.select(_db.settings).get());

  Future<void> _put(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  static WeightUnit _unitFrom(Map<String, String> m) {
    final v = m[_unitKey];
    for (final u in WeightUnit.values) {
      if (u.name == v) return u;
    }
    return WeightUnit.kg;
  }

  static Map<MuscleGroup, int?> _thresholdsFrom(Map<String, String> m) {
    final result = <MuscleGroup, int?>{};
    for (final g in MuscleGroup.values) {
      final raw = m[_thresholdKey(g)];
      if (raw == null) {
        result[g] = defaultThresholds[g];
      } else if (raw == _off) {
        result[g] = null;
      } else {
        result[g] = int.tryParse(raw) ?? defaultThresholds[g];
      }
    }
    return result;
  }

  Future<WeightUnit> weightUnit() async => _unitFrom(await _all());

  Future<void> setWeightUnit(WeightUnit u) => _put(_unitKey, u.name);

  Future<Map<MuscleGroup, int?>> thresholds() async =>
      _thresholdsFrom(await _all());

  /// [sets] null turns warnings off for the group; otherwise it must be >= 1.
  Future<void> setThreshold(MuscleGroup g, int? sets) {
    if (sets != null && sets < 1) {
      throw ArgumentError.value(sets, 'sets', 'must be at least 1');
    }
    return _put(_thresholdKey(g), sets == null ? _off : '$sets');
  }

  /// Drops every stored threshold so the defaults apply again.
  Future<void> resetThresholds() =>
      (_db.delete(_db.settings)..where((s) => s.key.like('threshold.%'))).go();

  Future<bool> colorOsAck() async => (await _all())[_colorOsAckKey] == 'true';

  Future<void> setColorOsAck(bool done) =>
      _put(_colorOsAckKey, done ? 'true' : 'false');

  Stream<WeightUnit> watchWeightUnit() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _unitFrom(_toMap(rows)))
      .distinct();

  Stream<Map<MuscleGroup, int?>> watchThresholds() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _thresholdsFrom(_toMap(rows)))
      .distinct(mapEquals);
}
