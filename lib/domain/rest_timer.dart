/// Wall-clock countdown for rests and timed sets.
///
/// A running timer stores the absolute [endsAt] so the remaining time stays
/// correct when the app is frozen in the background; a paused timer stores the
/// remaining duration instead.
class RestTimer {
  // ignore: prefer_initializing_formals
  RestTimer({DateTime Function() clock = DateTime.now}) : _clock = clock;

  final DateTime Function() _clock;
  DateTime? _endsAt;
  Duration? _pausedRemaining;

  /// True while counting down and not yet finished.
  bool get isRunning => _endsAt != null && remaining > Duration.zero;

  bool get isPaused => _pausedRemaining != null;

  /// Absolute finish time; null unless running.
  DateTime? get endsAt => _endsAt;

  Duration get remaining {
    final paused = _pausedRemaining;
    if (paused != null) return paused;
    final end = _endsAt;
    if (end == null) return Duration.zero;
    final left = end.difference(_clock());
    return left.isNegative ? Duration.zero : left;
  }

  /// Whole seconds left, rounded up. A quarter second of slack keeps a screen
  /// that refreshes once a second from repeating or skipping a number.
  int get secondsLeft => (remaining.inMilliseconds + 750) ~/ 1000;

  void start(Duration d) {
    _pausedRemaining = null;
    _endsAt = _clock().add(d);
  }

  /// Extends a running or paused timer; no-op when idle.
  void addSeconds(int s) {
    final delta = Duration(seconds: s);
    if (_pausedRemaining != null) {
      _pausedRemaining = _pausedRemaining! + delta;
    } else if (_endsAt != null) {
      // An expired timer extends from now, not from the past end time.
      final now = _clock();
      final base = _endsAt!.isAfter(now) ? _endsAt! : now;
      _endsAt = base.add(delta);
    }
  }

  void pause() {
    if (_endsAt == null) return;
    _pausedRemaining = remaining;
    _endsAt = null;
  }

  void resume() {
    final paused = _pausedRemaining;
    if (paused == null) return;
    _pausedRemaining = null;
    _endsAt = _clock().add(paused);
  }

  /// Puts the timer back into a saved state (running or paused).
  void restore({DateTime? endsAt, Duration? pausedRemaining}) {
    _endsAt = pausedRemaining == null ? endsAt : null;
    _pausedRemaining = pausedRemaining;
  }

  void cancel() {
    _endsAt = null;
    _pausedRemaining = null;
  }
}
