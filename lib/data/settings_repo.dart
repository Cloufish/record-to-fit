import 'dart:convert';

import 'package:drift/drift.dart' show StringExpressionOperators;
import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;

import '../domain/webhook.dart';
import '../domain/appearance.dart';
import '../domain/body_fat.dart';
import '../domain/controller_actions.dart';
import '../domain/muscles.dart';
import '../domain/plates.dart';
import '../domain/popularity.dart';
import '../domain/prefill.dart' show ProgressionSettings;
import '../domain/units.dart';
import 'db.dart';

export '../domain/prefill.dart' show ProgressionSettings;

/// Workout reminder preferences: master switch plus the morning, afternoon and
/// evening times as minutes after local midnight.
class ReminderSettings {
  const ReminderSettings({required this.enabled, required this.minutesOfDay});

  final bool enabled;
  final List<int> minutesOfDay;

  static const defaults = ReminderSettings(
    enabled: true,
    minutesOfDay: [660, 900, 1080],
  );

  /// No reminder may fire from 22:00 until 07:00.
  static const earliestMinute = 420;
  static const latestMinuteExclusive = 1320;

  /// Null when [minutes] is a valid set of times, else the reason it is not.
  static String? validate(List<int> minutes) {
    if (minutes.length != 3) return 'Exactly three reminder times are needed';
    if (minutes.any((m) => m < earliestMinute || m >= latestMinuteExclusive)) {
      return "Reminders can't be set between 22:00 and 07:00";
    }
    for (var i = 1; i < minutes.length; i++) {
      if (minutes[i] <= minutes[i - 1]) return 'Times must be in order';
    }
    return null;
  }

  ReminderSettings copyWith({bool? enabled, List<int>? minutesOfDay}) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        minutesOfDay: minutesOfDay ?? this.minutesOfDay,
      );

  @override
  bool operator ==(Object other) =>
      other is ReminderSettings &&
      other.enabled == enabled &&
      listEquals(other.minutesOfDay, minutesOfDay);

  @override
  int get hashCode => Object.hash(enabled, Object.hashAll(minutesOfDay));

  @override
  String toString() => 'ReminderSettings($enabled, $minutesOfDay)';
}

/// How the library and routine picker lay out exercises.
enum LibraryView { grid, list }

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
  static const _none = 'none';
  static String _thresholdKey(MuscleGroup g) => 'threshold.${g.name}';

  static Map<String, String> _toMap(List<Setting> rows) => {
    for (final r in rows) r.key: r.value,
  };

  Future<Map<String, String>> _all() async =>
      _toMap(await _db.select(_db.settings).get());

  Future<void> _put(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  /// Several keys in one atomic write.
  Future<void> _putAll(Map<String, String> values) => _db.batch(
    (b) => b.insertAllOnConflictUpdate(_db.settings, [
      for (final e in values.entries)
        SettingsCompanion.insert(key: e.key, value: e.value),
    ]),
  );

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

  static const _restKey = 'rest.current';

  /// The persisted rest (JSON), or null when none is running.
  Future<String?> restCurrent() async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(_restKey))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setRestCurrent(String json) => _put(_restKey, json);

  Future<void> clearRestCurrent() =>
      (_db.delete(_db.settings)..where((s) => s.key.equals(_restKey))).go();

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

  static const _remindersEnabledKey = 'reminders.enabled';
  static const _remindersTimesKey = 'reminders.times';
  static const _remindersRecentKey = 'reminders.recent';
  static const _remindersTzKey = 'reminders.tz';
  static const _recentLimit = 10;

  static ReminderSettings _remindersFrom(Map<String, String> m) {
    final enabled = m[_remindersEnabledKey] != 'false';
    final raw = m[_remindersTimesKey];
    var times = ReminderSettings.defaults.minutesOfDay;
    if (raw != null) {
      final parsed = [for (final p in raw.split(',')) int.tryParse(p)];
      if (!parsed.contains(null) &&
          ReminderSettings.validate(parsed.cast<int>()) == null) {
        times = parsed.cast<int>();
      }
    }
    return ReminderSettings(enabled: enabled, minutesOfDay: times);
  }

  Future<ReminderSettings> reminderSettings() async =>
      _remindersFrom(await _all());

  /// Throws [ArgumentError] unless there are three strictly ascending times
  /// between 07:00 (inclusive) and 22:00 (exclusive).
  Future<void> setReminderSettings(ReminderSettings s) async {
    final problem = ReminderSettings.validate(s.minutesOfDay);
    if (problem != null) throw ArgumentError(problem);
    await _db.transaction(() async {
      await _put(_remindersEnabledKey, '${s.enabled}');
      await _put(_remindersTimesKey, s.minutesOfDay.join(','));
    });
  }

  Stream<ReminderSettings> watchReminderSettings() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _remindersFrom(_toMap(rows)))
      .distinct();

  Future<List<String>> recentTemplateIds() async {
    final raw = (await _all())[_remindersRecentKey];
    if (raw == null || raw.isEmpty) return [];
    return raw.split(',');
  }

  /// Remembers only the last 10 ids.
  Future<void> setRecentTemplateIds(List<String> ids) {
    final kept = ids.length > _recentLimit
        ? ids.sublist(ids.length - _recentLimit)
        : ids;
    return _put(_remindersRecentKey, kept.join(','));
  }

  Future<String?> storedTimezone() async => (await _all())[_remindersTzKey];

  Future<void> setStoredTimezone(String name) => _put(_remindersTzKey, name);

  static String _controllerKey(ControllerAction a) => 'controller.${a.name}';

  static ControllerMapping _controllerFrom(Map<String, String> m) {
    final keys = <ControllerAction, int>{};
    for (final a in ControllerAction.values) {
      final raw = m[_controllerKey(a)];
      if (raw == null) {
        final d = ControllerMapping.defaults.keys[a];
        if (d != null) keys[a] = d;
      } else if (raw != _none) {
        final id = int.tryParse(raw);
        if (id != null) keys[a] = id;
      }
    }
    return ControllerMapping(keys);
  }

  Future<ControllerMapping> controllerMapping() async =>
      _controllerFrom(await _all());

  /// Writes every action, so a cleared one stays cleared (stored as `none`)
  /// instead of falling back to its default.
  Future<void> setControllerMapping(ControllerMapping m) =>
      _db.transaction(() async {
        for (final a in ControllerAction.values) {
          final id = m.keys[a];
          await _put(_controllerKey(a), id == null ? _none : '$id');
        }
      });

  Stream<ControllerMapping> watchControllerMapping() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _controllerFrom(_toMap(rows)))
      .distinct();

  static const _whEnabledKey = 'webhook.enabled';
  static const _whUrlKey = 'webhook.url';
  static const _whSecretKey = 'webhook.secret';
  static const _whPendingKey = 'webhook.pending';
  static const _whLastSentKey = 'webhook.lastSent';
  static const _whLastErrorKey = 'webhook.lastError';
  static const _whLastReplyKey = 'webhook.lastReply';

  static String? _blankNull(String? v) => v == null || v.isEmpty ? null : v;

  static WebhookSettings _webhookFrom(Map<String, String> m) => WebhookSettings(
    enabled: m[_whEnabledKey] == 'true',
    url: _blankNull(m[_whUrlKey]),
    secret: _blankNull(m[_whSecretKey]),
    pending: [
      for (final p in (m[_whPendingKey] ?? '').split(',')) ?int.tryParse(p),
    ],
    lastSentAt: DateTime.tryParse(m[_whLastSentKey] ?? '')?.toLocal(),
    lastError: _blankNull(m[_whLastErrorKey]),
    lastReply: _blankNull(m[_whLastReplyKey]),
  );

  Future<WebhookSettings> webhook() async => _webhookFrom(await _all());

  Stream<WebhookSettings> watchWebhook() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _webhookFrom(_toMap(rows)))
      .distinct();

  Future<void> setWebhookEnabled(bool on) => _put(_whEnabledKey, '$on');

  /// A new address or secret also clears the previous failure.
  Future<void> setWebhookTarget({
    required String url,
    required String secret,
  }) => _putAll({
    _whUrlKey: url.trim(),
    _whSecretKey: secret.trim(),
    _whLastErrorKey: '',
  });

  Future<void> setWebhookPending(List<int> ids) =>
      _put(_whPendingKey, ids.join(','));

  Future<void> recordWebhookSuccess(DateTime at, String? reply) => _putAll({
    _whLastSentKey: at.toUtc().toIso8601String(),
    _whLastErrorKey: '',
    _whLastReplyKey: reply ?? '',
  });

  Future<void> recordWebhookError(String message) =>
      _put(_whLastErrorKey, message);

  static const _abEnabledKey = 'autobackup.enabled';
  static const _abTreeUriKey = 'autobackup.treeUri';
  static const _abLastSuccessKey = 'autobackup.lastSuccess';
  static const _abLastErrorKey = 'autobackup.lastError';

  static AutoBackupSettings _autoBackupFrom(Map<String, String> m) {
    final err = m[_abLastErrorKey];
    final uri = m[_abTreeUriKey];
    return AutoBackupSettings(
      enabled: m[_abEnabledKey] == 'true',
      treeUri: uri == null || uri.isEmpty ? null : uri,
      lastSuccess: DateTime.tryParse(m[_abLastSuccessKey] ?? '')?.toLocal(),
      lastError: err == null || err.isEmpty ? null : err,
    );
  }

  Future<AutoBackupSettings> autoBackup() async =>
      _autoBackupFrom(await _all());

  Stream<AutoBackupSettings> watchAutoBackup() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _autoBackupFrom(_toMap(rows)))
      .distinct();

  Future<void> setAutoBackupEnabled(bool on) => _put(_abEnabledKey, '$on');

  /// Choosing a (new) folder also clears the previous failure.
  Future<void> setAutoBackupFolder(String treeUri) =>
      _putAll({_abTreeUriKey: treeUri, _abLastErrorKey: ''});

  Future<void> recordAutoBackupSuccess(DateTime at) => _putAll({
    _abLastSuccessKey: at.toUtc().toIso8601String(),
    _abLastErrorKey: '',
  });

  Future<void> recordAutoBackupError(String message) =>
      _put(_abLastErrorKey, message);

  static const _progEnabledKey = 'progression.enabled';
  static const _progStepKey = 'progression.stepKg';

  static ProgressionSettings _progressionFrom(Map<String, String> m) {
    final step = double.tryParse(m[_progStepKey] ?? '');
    final valid =
        step != null && ProgressionSettings.validateStepKg(step) == null;
    return ProgressionSettings(
      enabled: m[_progEnabledKey] != 'false',
      weightStepKg: valid
          ? step
          : _unitFrom(m) == WeightUnit.lb
          ? ProgressionSettings.defaultLbStepKg
          : ProgressionSettings.defaults.weightStepKg,
    );
  }

  /// Until a step is chosen, lb users get 5 lb and kg users 2.5 kg.
  Future<ProgressionSettings> progressionSettings() async =>
      _progressionFrom(await _all());

  /// Throws [ArgumentError] unless the step is above 0 and at most 20 kg.
  Future<void> setProgressionSettings(ProgressionSettings s) {
    final problem = ProgressionSettings.validateStepKg(s.weightStepKg);
    if (problem != null) throw ArgumentError(problem);
    return _putAll({
      _progEnabledKey: '${s.enabled}',
      _progStepKey: '${s.weightStepKg}',
    });
  }

  Stream<ProgressionSettings> watchProgressionSettings() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _progressionFrom(_toMap(rows)))
      .distinct();

  static const _routineColorPrefix = 'routine.color.';

  /// Settings key holding the palette index of routine [id].
  static String routineColorKey(int id) => '$_routineColorPrefix$id';

  static Map<int, int> _routineColorsFrom(Map<String, String> m) {
    final out = <int, int>{};
    for (final e in m.entries) {
      if (!e.key.startsWith(_routineColorPrefix)) continue;
      final id = int.tryParse(e.key.substring(_routineColorPrefix.length));
      final index = int.tryParse(e.value);
      if (id != null && index != null) out[id] = index;
    }
    return out;
  }

  Future<int?> routineColorIndex(int routineId) async {
    final raw = (await _all())[routineColorKey(routineId)];
    return raw == null ? null : int.tryParse(raw);
  }

  Future<void> setRoutineColorIndex(int routineId, int index) =>
      _put(routineColorKey(routineId), '$index');

  /// Palette index per routine id.
  Stream<Map<int, int>> watchRoutineColors() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _routineColorsFrom(_toMap(rows)))
      .distinct(mapEquals);

  static const _restSoundKey = 'rest.sound';

  static bool _restSoundFrom(Map<String, String> m) =>
      m[_restSoundKey] == 'true';

  /// Whether a rest end plays a sound (default off; vibration is always on).
  Future<bool> restSoundEnabled() async => _restSoundFrom(await _all());

  Future<void> setRestSoundEnabled(bool on) => _put(_restSoundKey, '$on');

  Stream<bool> watchRestSoundEnabled() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _restSoundFrom(_toMap(rows)))
      .distinct();

  static const _trackRpeKey = 'rpe.track';

  static bool _trackRpeFrom(Map<String, String> m) =>
      m[_trackRpeKey] != 'false';

  /// Whether the set entry offers an RPE row (default on).
  Future<bool> trackRpe() async => _trackRpeFrom(await _all());

  Future<void> setTrackRpe(bool on) => _put(_trackRpeKey, '$on');

  Stream<bool> watchTrackRpe() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _trackRpeFrom(_toMap(rows)))
      .distinct();

  static const _sharePrefix = 'bw.share.';

  static Map<String, double> _sharesFrom(Map<String, String> m) => {
    for (final e in m.entries)
      if (e.key.startsWith(_sharePrefix))
        if (double.tryParse(e.value) case final v?)
          e.key.substring(_sharePrefix.length): v.clamp(0.0, 1.0),
  };

  /// Body weight share (0-1) per exercise id, for the ones the owner set.
  Future<Map<String, double>> shares() async => _sharesFrom(await _all());

  Future<void> setShare(String exerciseId, double share) =>
      _put('$_sharePrefix$exerciseId', '${share.clamp(0.0, 1.0)}');

  Stream<Map<String, double>> watchShares() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _sharesFrom(_toMap(rows)))
      .distinct(mapEquals);

  static const _modeKey = 'appearance.mode';
  static const _accentKey = 'appearance.accent';
  static const _dynamicKey = 'appearance.dynamic';

  static Appearance _appearanceFrom(Map<String, String> m) => Appearance(
    mode: AppearanceMode.values.firstWhere(
      (v) => v.name == m[_modeKey],
      orElse: () => Appearance.defaults.mode,
    ),
    accent: AppAccent.values.firstWhere(
      (v) => v.name == m[_accentKey],
      orElse: () => Appearance.defaults.accent,
    ),
    dynamic: m[_dynamicKey] == 'true',
  );

  Future<Appearance> appearance() async => _appearanceFrom(await _all());

  Future<void> setAppearanceMode(AppearanceMode m) => _put(_modeKey, m.name);

  Future<void> setAppAccent(AppAccent a) => _put(_accentKey, a.name);

  Future<void> setDynamicColor(bool on) => _put(_dynamicKey, '$on');

  Stream<Appearance> watchAppearance() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _appearanceFrom(_toMap(rows)))
      .distinct();

  static const _lockKey = 'lock.enabled';
  static const _lockSetupKey = 'lock.setupSeen';

  static bool _lockFrom(Map<String, String> m) => m[_lockKey] == 'true';

  /// Whether starting a workout pins the phone to the app (default off).
  Future<bool> workoutLockEnabled() async => _lockFrom(await _all());

  Future<void> setWorkoutLockEnabled(bool on) => _put(_lockKey, '$on');

  Stream<bool> watchWorkoutLockEnabled() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _lockFrom(_toMap(rows)))
      .distinct();

  /// Whether the App pinning setup sheet has been shown from Settings.
  Future<bool> lockSetupSeen() async => (await _all())[_lockSetupKey] == 'true';

  Future<void> setLockSetupSeen() => _put(_lockSetupKey, 'true');

  static const _achievementPrefix = 'achievement.';
  static const _achievementsBackfilledKey = 'achievements_backfilled';

  /// Earned dates by achievement id; each is stored under `achievement.<id>`
  /// as an ISO date and never removed.
  Future<Map<String, DateTime>> achievementDates() async {
    final out = <String, DateTime>{};
    for (final e in (await _all()).entries) {
      if (!e.key.startsWith(_achievementPrefix)) continue;
      final d = DateTime.tryParse(e.value);
      if (d != null) out[e.key.substring(_achievementPrefix.length)] = d;
    }
    return out;
  }

  Future<void> setAchievementDates(Map<String, DateTime> dates) => _putAll({
    for (final e in dates.entries)
      '$_achievementPrefix${e.key}': _isoDate(e.value),
  });

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Number of stored earned dates (`achievement.<id>` keys); cheap enough to
  /// watch from a screen that stays alive.
  Stream<int> watchEarnedAchievementCount() => _db
      .select(_db.settings)
      .watch()
      .map(
        (rows) =>
            rows.where((r) => r.key.startsWith(_achievementPrefix)).length,
      )
      .distinct();

  /// Whether the one-time achievement backfill has run.
  Future<bool> achievementsBackfilled() async =>
      (await _all())[_achievementsBackfilledKey] == 'true';

  Future<void> setAchievementsBackfilled() =>
      _put(_achievementsBackfilledKey, 'true');

  static const _setSecondsKey = 'estimate.setSeconds';
  static const defaultSetSeconds = 30;
  static const minSetSeconds = 5;
  static const maxSetSeconds = 300;

  static int _setSecondsFrom(Map<String, String> m) {
    final v = int.tryParse(m[_setSecondsKey] ?? '');
    return v != null && v >= minSetSeconds && v <= maxSetSeconds
        ? v
        : defaultSetSeconds;
  }

  /// Assumed seconds per rep-based set when estimating a routine's length.
  Future<int> setSeconds() async => _setSecondsFrom(await _all());

  /// Throws [ArgumentError] outside 5-300 seconds.
  Future<void> setSetSeconds(int seconds) {
    if (seconds < minSetSeconds || seconds > maxSetSeconds) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'must be $minSetSeconds-$maxSetSeconds',
      );
    }
    return _put(_setSecondsKey, '$seconds');
  }

  Stream<int> watchSetSeconds() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _setSecondsFrom(_toMap(rows)))
      .distinct();

  /// The expanded exercise list a workout started with (JSON), kept until the
  /// workout finishes or is discarded.
  static String expansionKey(int workoutId) => 'workout.expansion.$workoutId';

  Future<String?> expansionFor(int workoutId) async =>
      (await (_db.select(_db.settings)
                ..where((s) => s.key.equals(expansionKey(workoutId))))
              .getSingleOrNull())
          ?.value;

  Future<void> setExpansion(int workoutId, String json) =>
      _put(expansionKey(workoutId), json);

  Future<void> clearExpansion(int workoutId) => (_db.delete(
    _db.settings,
  )..where((s) => s.key.equals(expansionKey(workoutId)))).go();

  static const _ratioPrefix = 'estimate.ratio.';

  /// Base estimate (seconds) of a workout started from a routine, kept until
  /// the workout finishes or is discarded.
  static String estimateSnapKey(int workoutId) => 'estimate.snap.$workoutId';

  /// JSON list of the last actual/base duration ratios of routine [id].
  static String estimateRatioKey(int id) => '$_ratioPrefix$id';

  /// Set once the learned estimate was seeded from existing history.
  static const estimateBackfilledKey = 'estimate.backfilled';

  /// The ratios in a stored JSON list; anything malformed reads as empty.
  static List<double> parseRatios(String? raw) {
    if (raw == null) return const [];
    try {
      final v = jsonDecode(raw);
      if (v is! List) return const [];
      return [
        for (final e in v)
          if (e is num) e.toDouble(),
      ];
    } on FormatException {
      return const [];
    }
  }

  static String encodeRatios(List<double> ratios) => jsonEncode(ratios);

  static Map<int, List<double>> _ratiosFrom(Map<String, String> m) {
    final out = <int, List<double>>{};
    for (final e in m.entries) {
      if (!e.key.startsWith(_ratioPrefix)) continue;
      final id = int.tryParse(e.key.substring(_ratioPrefix.length));
      if (id != null) out[id] = parseRatios(e.value);
    }
    return out;
  }

  /// Stored duration ratios per routine id.
  Stream<Map<int, List<double>>> watchEstimateRatios() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _ratiosFrom(_toMap(rows)))
      .distinct(
        (a, b) =>
            jsonEncode(_sortedForCompare(a)) ==
            jsonEncode(_sortedForCompare(b)),
      );

  static Map<String, List<double>> _sortedForCompare(
    Map<int, List<double>> m,
  ) => {for (final k in (m.keys.toList()..sort())) '$k': m[k]!};

  static const _sexKey = 'profile.sex';
  static const _heightKey = 'profile.heightCm';
  static const _roleWaistKey = 'measurement.role.waist';
  static const _roleHipsKey = 'measurement.role.hips';
  static const _roleNeckKey = 'measurement.role.neck';
  static const _roleBodyFatKey = 'measurement.role.bodyfat';

  static BodyProfile _bodyProfileFrom(Map<String, String> m) {
    Sex? sex;
    for (final s in Sex.values) {
      if (s.name == m[_sexKey]) sex = s;
    }
    return BodyProfile(
      sex: sex,
      heightCm: double.tryParse(m[_heightKey] ?? ''),
    );
  }

  static MeasurementRoles _rolesFrom(Map<String, String> m) => MeasurementRoles(
    waist: int.tryParse(m[_roleWaistKey] ?? ''),
    hips: int.tryParse(m[_roleHipsKey] ?? ''),
    neck: int.tryParse(m[_roleNeckKey] ?? ''),
    bodyFat: int.tryParse(m[_roleBodyFatKey] ?? ''),
  );

  Future<BodyProfile> bodyProfile() async => _bodyProfileFrom(await _all());

  /// A null argument leaves that stored value unchanged.
  Future<void> setBodyProfile({Sex? sex, double? heightCm}) => _putAll({
    if (sex != null) _sexKey: sex.name,
    if (heightCm != null) _heightKey: '$heightCm',
  });

  Stream<BodyProfile> watchBodyProfile() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _bodyProfileFrom(_toMap(rows)))
      .distinct();

  Future<MeasurementRoles> measurementRoles() async => _rolesFrom(await _all());

  /// Writes all four roles; an unassigned one is removed.
  Future<void> setMeasurementRoles(MeasurementRoles r) =>
      _db.transaction(() async {
        for (final e in {
          _roleWaistKey: r.waist,
          _roleHipsKey: r.hips,
          _roleNeckKey: r.neck,
          _roleBodyFatKey: r.bodyFat,
        }.entries) {
          if (e.value == null) {
            await (_db.delete(
              _db.settings,
            )..where((s) => s.key.equals(e.key))).go();
          } else {
            await _put(e.key, '${e.value}');
          }
        }
      });

  Stream<MeasurementRoles> watchMeasurementRoles() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _rolesFrom(_toMap(rows)))
      .distinct();

  static const _librarySortKey = 'library.sort';

  static LibrarySort _librarySortFrom(Map<String, String> m) {
    for (final s in LibrarySort.values) {
      if (s.name == m[_librarySortKey]) return s;
    }
    return LibrarySort.popular;
  }

  Future<LibrarySort> librarySort() async => _librarySortFrom(await _all());

  Future<void> setLibrarySort(LibrarySort s) => _put(_librarySortKey, s.name);

  Stream<LibrarySort> watchLibrarySort() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _librarySortFrom(_toMap(rows)))
      .distinct();

  static const _libraryViewKey = 'library.view';
  static const _favoritePrefix = 'favorite.';

  Future<void> setLibraryView(LibraryView v) => _put(_libraryViewKey, v.name);

  Stream<LibraryView> watchLibraryView() => _db
      .select(_db.settings)
      .watch()
      .map(
        (rows) => _toMap(rows)[_libraryViewKey] == LibraryView.list.name
            ? LibraryView.list
            : LibraryView.grid,
      )
      .distinct();

  /// Exercise ids are kept as one key each, `<prefix><id>`.
  Future<void> _setMarked(String prefix, String exerciseId, bool on) => on
      ? _put('$prefix$exerciseId', '1')
      : (_db.delete(
          _db.settings,
        )..where((t) => t.key.equals('$prefix$exerciseId'))).go();

  Stream<Set<String>> _watchMarked(String prefix) => _db
      .select(_db.settings)
      .watch()
      .map(
        (rows) => {
          for (final r in rows)
            if (r.key.startsWith(prefix) && r.value == '1')
              r.key.substring(prefix.length),
        },
      )
      .distinct(setEquals);

  Future<void> setFavorite(String exerciseId, bool on) =>
      _setMarked(_favoritePrefix, exerciseId, on);

  Stream<Set<String>> watchFavorites() => _watchMarked(_favoritePrefix);

  static const _howToHiddenPrefix = 'howto.hidden.';

  /// Exercises whose "How to" the owner closed during a workout.
  Future<void> setHowToHidden(String exerciseId, bool hidden) =>
      _setMarked(_howToHiddenPrefix, exerciseId, hidden);

  Stream<Set<String>> watchHowToHidden() => _watchMarked(_howToHiddenPrefix);

  static const _progressTabKey = 'progress.tab';
  static const _progressMetricKey = 'progress.metric';
  static const _progressRangeKey = 'progress.range';

  static ProgressPrefs _progressFrom(Map<String, String> m) => ProgressPrefs(
    tab: m[_progressTabKey],
    metric: m[_progressMetricKey],
    range: m[_progressRangeKey],
  );

  Future<ProgressPrefs> progressPrefs() async => _progressFrom(await _all());

  Future<void> setProgressTab(String tab) => _put(_progressTabKey, tab);

  Future<void> setProgressMetric(String metric) =>
      _put(_progressMetricKey, metric);

  Future<void> setProgressRange(String range) => _put(_progressRangeKey, range);

  Stream<ProgressPrefs> watchProgressPrefs() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _progressFrom(_toMap(rows)))
      .distinct();

  static const _chartRangeKey = 'chart.range';

  /// Range of the exercise detail charts (an OverviewPeriod name) or null.
  Future<void> setChartRange(String range) => _put(_chartRangeKey, range);

  Stream<String?> watchChartRange() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _toMap(rows)[_chartRangeKey])
      .distinct();

  static String _plateBarKey(WeightUnit u) => 'plates.bar.${u.name}';
  static String _plateEzKey(WeightUnit u) => 'plates.ez.${u.name}';
  static String _plateInvKey(WeightUnit u) => 'plates.inv.${u.name}';

  static PlateConfig _plateConfigFrom(Map<String, String> m, WeightUnit u) {
    final d = PlateConfig.defaults(u);
    double? positive(String key) {
      final v = double.tryParse(m[key] ?? '');
      return v != null && v.isFinite && v > 0 ? v : null;
    }

    final rawInv = m[_plateInvKey(u)];
    return PlateConfig(
      barWeight: positive(_plateBarKey(u)) ?? d.barWeight,
      ezBarWeight: positive(_plateEzKey(u)) ?? d.ezBarWeight,
      inventory: rawInv == null
          ? d.inventory
          : PlateConfig.decodeInventory(rawInv) ?? d.inventory,
    );
  }

  /// Bar weights and plate stock for [unit], in that unit (defaults if unset).
  Future<PlateConfig> plateConfig(WeightUnit unit) async =>
      _plateConfigFrom(await _all(), unit);

  Stream<PlateConfig> watchPlateConfig(WeightUnit unit) => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _plateConfigFrom(_toMap(rows), unit))
      .distinct();

  /// Throws [ArgumentError] for a bar weight, plate size or pair count out of range.
  Future<void> setPlateConfig(WeightUnit unit, PlateConfig c) {
    final problem = PlateConfig.validate(c);
    if (problem != null) throw ArgumentError(problem);
    return _putAll({
      _plateBarKey(unit): '${c.barWeight}',
      _plateEzKey(unit): '${c.ezBarWeight}',
      _plateInvKey(unit): PlateConfig.encodeInventory(c.inventory),
    });
  }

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

/// Sex and height for the body fat estimate; null until the owner sets them.
class BodyProfile {
  const BodyProfile({this.sex, this.heightCm});

  final Sex? sex;
  final double? heightCm;

  @override
  bool operator ==(Object other) =>
      other is BodyProfile && other.sex == sex && other.heightCm == heightCm;

  @override
  int get hashCode => Object.hash(sex, heightCm);
}

/// Automatic backup preferences and the outcome of the last attempt.
class AutoBackupSettings {
  const AutoBackupSettings({
    required this.enabled,
    required this.treeUri,
    required this.lastSuccess,
    required this.lastError,
  });

  final bool enabled;
  final String? treeUri;
  final DateTime? lastSuccess;
  final String? lastError;

  @override
  bool operator ==(Object other) =>
      other is AutoBackupSettings &&
      other.enabled == enabled &&
      other.treeUri == treeUri &&
      other.lastSuccess == lastSuccess &&
      other.lastError == lastError;

  @override
  int get hashCode => Object.hash(enabled, treeUri, lastSuccess, lastError);
}

/// Last-used Progress tab choices as stored strings (null until chosen).
class ProgressPrefs {
  const ProgressPrefs({this.tab, this.metric, this.range});

  /// 'body' or 'training'.
  final String? tab;

  /// `type:ID` (a measurement type id) or `bodyfat`.
  final String? metric;

  /// An OverviewPeriod name: threeMonths, sixMonths, year or all.
  final String? range;

  @override
  bool operator ==(Object other) =>
      other is ProgressPrefs &&
      other.tab == tab &&
      other.metric == metric &&
      other.range == range;

  @override
  int get hashCode => Object.hash(tab, metric, range);
}

/// Auto-move of missed workouts (see `domain/auto_move.dart`).
extension AutoMoveSettings on SettingsRepo {
  static const enabledKey = 'automove.enabled';
  static const sinceKey = 'automove.since';
  static const lastRunKey = 'automove.lastRun';
  static const routinePrefix = 'automove.routine.';

  static String routineKey(int id) => '$routinePrefix$id';

  Future<bool> autoMoveEnabled() async => (await _all())[enabledKey] != 'false';

  /// Turning it on restarts the window, so misses from the off period
  /// never move.
  Future<void> setAutoMoveEnabled(bool on) => _db.transaction(() async {
    await _put(enabledKey, '$on');
    if (on) {
      await (_db.delete(
        _db.settings,
      )..where((s) => s.key.equals(sinceKey))).go();
    }
  });

  Stream<bool> watchAutoMoveEnabled() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => SettingsRepo._toMap(rows)[enabledKey] != 'false')
      .distinct();

  Future<DateTime?> autoMoveSince() async =>
      DateTime.tryParse((await _all())[sinceKey] ?? '');

  Future<void> setAutoMoveSince(DateTime d) =>
      _put(sinceKey, SettingsRepo._isoDate(d));

  Future<DateTime?> autoMoveLastRun() async =>
      DateTime.tryParse((await _all())[lastRunKey] ?? '');

  Future<void> setAutoMoveLastRun(DateTime d) =>
      _put(lastRunKey, SettingsRepo._isoDate(d));

  /// Routines the owner switched off ('false'); absent means included.
  Future<Set<int>> autoMoveExcludedRoutines() async =>
      _excludedFrom(SettingsRepo._toMap(await _db.select(_db.settings).get()));

  Future<void> setRoutineAutoMove(int routineId, bool on) =>
      _put(routineKey(routineId), '$on');

  Stream<Set<int>> watchAutoMoveExcluded() => _db
      .select(_db.settings)
      .watch()
      .map((rows) => _excludedFrom(SettingsRepo._toMap(rows)))
      .distinct(setEquals);

  Future<void> pruneRoutineAutoMove(Iterable<int> existingIds) async {
    final keep = existingIds.toSet();
    final stale = _excludedFrom(
      SettingsRepo._toMap(await _db.select(_db.settings).get()),
    ).where((id) => !keep.contains(id));
    for (final id in stale) {
      await (_db.delete(
        _db.settings,
      )..where((s) => s.key.equals(routineKey(id)))).go();
    }
  }

  static Set<int> _excludedFrom(Map<String, String> m) => {
    for (final e in m.entries)
      if (e.key.startsWith(routinePrefix) && e.value == 'false')
        ?int.tryParse(e.key.substring(routinePrefix.length)),
  };
}
