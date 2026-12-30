import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/rest_timer.dart';
import '../../platform/rest_alarm.dart';

/// Snapshot of the timer of the timed set being done.
class SetTimerState {
  const SetTimerState({this.setKey, this.endsAt, this.pausedRemaining});

  /// The set this timer belongs to; it is dropped when another set comes up.
  final String? setKey;
  final DateTime? endsAt;
  final Duration? pausedRemaining;

  bool get isPaused => pausedRemaining != null;
  bool get isActive => endsAt != null || pausedRemaining != null;
}

/// Counts down a timed set and keeps its alarm in sync. The workout screen
/// decides when it starts and logs the set when it ends.
///
/// Changes are published before the first await, so callers can rely on the
/// new state right after the call. A failing alarm never stops the timer.
class SetTimerController extends Notifier<SetTimerState> {
  late RestTimer _timer;
  Duration _length = Duration.zero;
  String _exerciseName = '';
  String? _setKey;

  @override
  SetTimerState build() {
    _timer = RestTimer(clock: ref.read(workoutClockProvider));
    return const SetTimerState();
  }

  Duration get length => _length;
  int get secondsLeft => _timer.secondsLeft;

  /// Whole seconds done so far, at least 1.
  int get secondsDone {
    final done = _length - _timer.remaining;
    final seconds = (done.inMilliseconds / 1000).round();
    return seconds < 1 ? 1 : seconds;
  }

  /// Running and out of time.
  bool get isOver => state.endsAt != null && secondsLeft == 0;

  void _publish() => state = SetTimerState(
    setKey: _setKey,
    endsAt: _timer.endsAt,
    pausedRemaining: _timer.isPaused ? _timer.remaining : null,
  );

  Future<void> _syncAlarm() async {
    try {
      final alarm = ref.read(setAlarmProvider);
      final end = _timer.endsAt;
      if (end == null) {
        await alarm.cancel();
      } else {
        await alarm.scheduleAt(end, exerciseName: _exerciseName);
      }
    } catch (_) {
      // The screen stays on during a workout, so the timer still ends there.
    }
  }

  Future<void> start(
    Duration length, {
    required String setKey,
    required String exerciseName,
  }) {
    _length = length;
    _setKey = setKey;
    _exerciseName = exerciseName;
    _timer.start(length);
    _publish();
    return _syncAlarm();
  }

  Future<void> pause() async {
    if (_timer.endsAt == null) return;
    _timer.pause();
    _publish();
    await _syncAlarm();
  }

  Future<void> resume() async {
    if (!_timer.isPaused) return;
    _timer.resume();
    _publish();
    await _syncAlarm();
  }

  /// Stops the timer. With [keepAlarm] an alarm due now still goes off.
  Future<void> cancel({bool keepAlarm = false}) async {
    if (!state.isActive) return;
    _timer.cancel();
    _setKey = null;
    _publish();
    if (!keepAlarm) await _syncAlarm();
  }
}

final setTimerProvider = NotifierProvider<SetTimerController, SetTimerState>(
  SetTimerController.new,
);
