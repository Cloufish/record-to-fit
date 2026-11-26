import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/rest_timer.dart';
import '../../domain/workout_session.dart';
import '../../platform/rest_alarm.dart';
import '../../platform/rest_end_alert.dart';

/// Snapshot of the rest timer, published so widgets (and later the live
/// notification) rebuild on changes. Remaining time is read from the
/// controller (it follows the wall clock).
class RestState {
  const RestState({this.endsAt, this.pausedRemaining});

  final DateTime? endsAt;
  final Duration? pausedRemaining;

  bool get isPaused => pausedRemaining != null;
  bool get isActive => endsAt != null || pausedRemaining != null;

  /// Whether set entry is locked at [now]: a paused rest, or a running one
  /// whose end is still ahead. A rest whose end has passed is over even if
  /// nobody tapped anything.
  bool isResting(DateTime now) =>
      isActive && (isPaused || endsAt!.isAfter(now));
}

/// Owns the rest timer, keeps the exact alarm in sync with it and persists it
/// (settings key `rest.current`) so a process kill mid-rest is survivable. All
/// rest changes go through here; listen to the provider for the state.
class RestController extends Notifier<RestState> {
  late RestTimer _timer;
  String _exerciseName = '';
  int? _workoutId;

  @override
  RestState build() {
    _timer = RestTimer(clock: ref.read(workoutClockProvider));
    return const RestState();
  }

  Duration get remaining => _timer.remaining;

  RestAlarmScheduler get _alarm => ref.read(restAlarmProvider);

  /// A rest that ended longer ago than this is not buzzed for (the app was
  /// in the background; the notification already did the job).
  RestEndAlert get _endAlert => ref.read(restEndAlertProvider);

  static const _alertGrace = Duration(seconds: 10);

  void _publish() => state = RestState(
    endsAt: _timer.endsAt,
    pausedRemaining: _timer.isPaused ? _timer.remaining : null,
  );

  /// Best effort: a failing write must not break the in-app rest.
  Future<void> _persist() async {
    try {
      final repo = ref.read(settingsRepoProvider);
      final id = _workoutId;
      if (id == null || !state.isActive) {
        await repo.clearRestCurrent();
        return;
      }
      await repo.setRestCurrent(
        jsonEncode({
          'workoutId': id,
          'exercise': _exerciseName,
          if (_timer.isPaused)
            'pausedRemainingMs': _timer.remaining.inMilliseconds
          else
            'endsAt': _timer.endsAt!.toIso8601String(),
        }),
      );
    } catch (_) {}
  }

  Future<void> start(
    Duration d, {
    required String exerciseName,
    int? workoutId,
  }) async {
    _exerciseName = exerciseName;
    _workoutId = workoutId ?? ref.read(workoutSessionProvider).workoutId;
    _timer.start(d);
    _publish();
    await _persist();
    // Drop the previous "Rest over" so the new one pops up fresh.
    await _alarm.clearShown();
    await _alarm.scheduleAt(_timer.endsAt!, exerciseName: exerciseName);
  }

  Future<void> addSeconds(int s) async {
    _timer.addSeconds(s);
    _publish();
    await _persist();
    final end = _timer.endsAt;
    if (end != null) await _alarm.scheduleAt(end, exerciseName: _exerciseName);
  }

  Future<void> pause() async {
    if (_timer.endsAt == null) return;
    _timer.pause();
    _publish();
    await _persist();
    await _alarm.cancel();
  }

  Future<void> resume() async {
    if (!_timer.isPaused) return;
    _timer.resume();
    _publish();
    await _persist();
    await _alarm.scheduleAt(_timer.endsAt!, exerciseName: _exerciseName);
  }

  /// Skip rest, finish or discard.
  Future<void> cancel() async {
    _timer.cancel();
    _publish();
    await _persist();
    await _alarm.cancel();
    await _alarm.clearShown();
  }

  /// Ends a rest whose time has passed (called on every tick and on app
  /// resume). The alarm is left alone: it is ringing or has rung. A rest
  /// that ends while the app is running also buzzes in-app, once: the timer is
  /// cleared first, so later ticks (and Skip) find no rest to end.
  Future<void> expireIfDue() async {
    final end = _timer.endsAt;
    final now = ref.read(workoutClockProvider)();
    if (end == null || end.isAfter(now)) return;
    _timer.cancel();
    _publish();
    if (now.difference(end) <= _alertGrace) {
      unawaited(_endAlert.fire().catchError((_) {}));
    }
    await _persist();
  }

  /// Restores the rest saved for [workoutId] after an app restart: still
  /// running, paused, or (if it already ended or belongs to another workout)
  /// dropped. The alarm is only re-armed for a rest still in the future.
  Future<void> restore(int workoutId) async {
    try {
      final raw = await ref.read(settingsRepoProvider).restCurrent();
      if (raw == null) return;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final now = ref.read(workoutClockProvider)();
      final paused = json['pausedRemainingMs'] as int?;
      final endsAt = DateTime.tryParse('${json['endsAt']}');
      final stale =
          json['workoutId'] != workoutId ||
          (paused == null && (endsAt == null || !endsAt.isAfter(now)));
      if (stale) {
        _timer.cancel();
        _publish();
        _workoutId = null;
        // The other workout's rest may still have its alarm armed.
        final otherWorkout = json['workoutId'] != workoutId;
        final stillRunning =
            paused == null && endsAt != null && endsAt.isAfter(now);
        if (otherWorkout && stillRunning) {
          await _alarm.cancel();
        }
        await ref.read(settingsRepoProvider).clearRestCurrent();
        return;
      }
      _workoutId = workoutId;
      _exerciseName = '${json['exercise'] ?? ''}';
      _timer.restore(
        endsAt: endsAt,
        pausedRemaining: paused == null ? null : Duration(milliseconds: paused),
      );
      _publish();
      if (paused == null) {
        await _alarm.scheduleAt(endsAt!, exerciseName: _exerciseName);
      }
    } catch (_) {
      // Unreadable saved rest: start with none.
    }
  }
}

final restControllerProvider = NotifierProvider<RestController, RestState>(
  RestController.new,
);
