import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/rest_timer.dart';
import '../../platform/rest_alarm.dart';

/// Snapshot of the rest timer, published so widgets rebuild on changes.
/// Remaining time is read from the controller (it follows the wall clock).
class RestState {
  const RestState({this.endsAt, this.pausedRemaining});

  final DateTime? endsAt;
  final Duration? pausedRemaining;

  bool get isPaused => pausedRemaining != null;
  bool get isActive => endsAt != null || pausedRemaining != null;
}

/// Owns the rest timer and keeps the exact alarm in sync with it, so no widget
/// has to coordinate the two.
class RestController extends Notifier<RestState> {
  late RestTimer _timer;
  String _exerciseName = '';

  @override
  RestState build() {
    _timer = RestTimer(clock: ref.read(workoutClockProvider));
    return const RestState();
  }

  Duration get remaining => _timer.remaining;

  RestAlarmScheduler get _alarm => ref.read(restAlarmProvider);

  void _publish() => state = RestState(
    endsAt: _timer.endsAt,
    pausedRemaining: _timer.isPaused ? _timer.remaining : null,
  );

  Future<void> start(Duration d, {required String exerciseName}) async {
    _exerciseName = exerciseName;
    _timer.start(d);
    _publish();
    await _alarm.scheduleAt(_timer.endsAt!, exerciseName: exerciseName);
  }

  Future<void> addSeconds(int s) async {
    _timer.addSeconds(s);
    _publish();
    final end = _timer.endsAt;
    if (end != null) await _alarm.scheduleAt(end, exerciseName: _exerciseName);
  }

  Future<void> pause() async {
    if (_timer.endsAt == null) return;
    _timer.pause();
    _publish();
    await _alarm.cancel();
  }

  Future<void> resume() async {
    if (!_timer.isPaused) return;
    _timer.resume();
    _publish();
    await _alarm.scheduleAt(_timer.endsAt!, exerciseName: _exerciseName);
  }

  /// Skip rest, finish or discard.
  Future<void> cancel() async {
    _timer.cancel();
    _publish();
    await _alarm.cancel();
  }
}

final restControllerProvider = NotifierProvider<RestController, RestState>(
  RestController.new,
);
