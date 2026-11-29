import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Screen pinning (Activity.startLockTask) behind a fakeable interface.
abstract interface class LockTaskPlatform {
  Future<void> start();
  Future<void> stop();

  /// Whether the system currently has this task pinned.
  Future<bool> isLocked();

  /// Opens the system page where App pinning is turned on.
  Future<void> openPinningSettings();
}

class ChannelLockTaskPlatform implements LockTaskPlatform {
  const ChannelLockTaskPlatform();

  static const _channel = MethodChannel('record_to_fit/lock_task');

  @override
  Future<void> start() => _channel.invokeMethod<void>('start');

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<bool> isLocked() async =>
      await _channel.invokeMethod<bool>('isLocked') ?? false;

  @override
  Future<void> openPinningSettings() =>
      _channel.invokeMethod<void>('openPinningSettings');
}

final lockTaskPlatformProvider = Provider<LockTaskPlatform>(
  (ref) => const ChannelLockTaskPlatform(),
);

/// Asks the owner to prove who they are (biometrics, falling back to the
/// device PIN / pattern / password).
abstract interface class Authenticator {
  /// False when the check failed, was cancelled or is unavailable.
  Future<bool> authenticate(String reason);
}

class LocalAuthAuthenticator implements Authenticator {
  const LocalAuthAuthenticator();

  @override
  Future<bool> authenticate(String reason) async {
    try {
      final auth = LocalAuthentication();
      // No screen lock or biometrics: nothing could secure the unlock anyway,
      // and asking would trap the owner in the app.
      if (!await auth.isDeviceSupported()) return true;
      return await auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final authenticatorProvider = Provider<Authenticator>(
  (ref) => const LocalAuthAuthenticator(),
);

/// How the app waits for the system's "Pin app?" confirmation: it re-checks
/// every [interval] until pinned or [timeout]. Zero in tests means one check.
final lockPollProvider = Provider<({Duration interval, Duration timeout})>(
  (ref) => (
    interval: const Duration(milliseconds: 500),
    timeout: const Duration(seconds: 15),
  ),
);

/// Whether the phone is currently pinned to the app.
final workoutLockProvider = NotifierProvider<WorkoutLock, bool>(
  WorkoutLock.new,
);

class WorkoutLock extends Notifier<bool> with WidgetsBindingObserver {
  bool _repinOnResume = false;
  int? _autoLockedWorkout;
  int _generation = 0;
  bool _polling = false;

  LockTaskPlatform get _platform => ref.read(lockTaskPlatformProvider);

  @override
  bool build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return false;
  }

  /// Asks the system whether the app is pinned right now and updates [state].
  Future<bool> _pinned() async {
    try {
      final pinned = await _platform.isLocked();
      if (!_polling) state = pinned;
      return pinned;
    } catch (_) {
      return state;
    }
  }

  /// Re-reads the system's pin state (the owner may have unpinned with the
  /// system gesture). No-op while waiting for a pin confirmation.
  Future<void> refresh() async {
    if (!_polling) await _pinned();
  }

  /// Stops waiting for a pin confirmation (the screen went away).
  void cancelPolling() {
    _generation++;
    _polling = false;
  }

  /// Pins the app. The system asks the owner to confirm each time, so this
  /// polls until it takes hold; true when the app ended up pinned.
  Future<bool> lock() async {
    _repinOnResume = false;
    final gen = ++_generation;
    _polling = true;
    try {
      await _platform.start();
      state = true;
      final poll = ref.read(lockPollProvider);
      final checks = poll.interval > Duration.zero
          ? poll.timeout.inMilliseconds ~/ poll.interval.inMilliseconds
          : 0;
      var pinned = await _platform.isLocked();
      for (var i = 0; !pinned && i < checks; i++) {
        await Future<void>.delayed(poll.interval);
        if (gen != _generation) return state;
        pinned = await _platform.isLocked();
      }
      if (gen != _generation) return state;
      state = pinned;
    } catch (_) {
      if (gen == _generation) state = false;
    } finally {
      if (gen == _generation) _polling = false;
    }
    return state;
  }

  /// Locks once per workout, so unlocking mid-workout is not undone when the
  /// owner returns to the screen.
  Future<bool> autoLockFor(int workoutId) async {
    if (_autoLockedWorkout == workoutId) return state;
    _autoLockedWorkout = workoutId;
    return lock();
  }

  /// True when nothing is pinned or the owner proves who they are. Asks the
  /// system rather than trusting a possibly stale [state].
  Future<bool> confirm(String reason) async {
    if (!_polling && !await _pinned()) return true;
    return ref.read(authenticatorProvider).authenticate(reason);
  }

  /// Authenticates, then unpins. False (still pinned) when auth fails.
  Future<bool> unlock() async {
    if (!await confirm('Unlock Record to Fit')) return false;
    await release();
    return true;
  }

  /// Unpins without asking (workout over, or already authenticated).
  Future<void> release() async {
    cancelPolling();
    _repinOnResume = false;
    try {
      await _platform.stop();
    } catch (_) {}
    state = false;
  }

  /// Runs [action] (which leaves the app) with the pin lifted. The pin comes
  /// back when the app next resumes, or at once if [action] returns false.
  Future<bool> runUnpinned(Future<bool> Function() action) async {
    if (!_polling && !await _pinned()) return action();
    if (!await confirm('Unlock to leave the app')) return false;
    await release();
    final ok = await action();
    if (ok) {
      _repinOnResume = true;
    } else {
      unawaited(lock());
    }
    return ok;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_repinOnResume) {
      unawaited(lock());
    } else {
      unawaited(refresh());
    }
  }
}
