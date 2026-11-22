import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/services.dart';

/// Things a hardware controller button can do on the workout screen.
enum ControllerAction {
  completeSet('Complete set'),
  addRest30('Add 30 s rest'),
  skipRest('Skip rest'),
  togglePauseRest('Pause / resume rest'),
  undoLastSet('Undo last set');

  const ControllerAction(this.label);

  final String label;
}

/// Which key (by `LogicalKeyboardKey.keyId`) triggers which action. A key
/// belongs to at most one action.
class ControllerMapping {
  const ControllerMapping(this.keys);

  final Map<ControllerAction, int> keys;

  static final ControllerMapping defaults = ControllerMapping({
    ControllerAction.completeSet: LogicalKeyboardKey.gameButtonA.keyId,
    ControllerAction.addRest30: LogicalKeyboardKey.gameButtonB.keyId,
  });

  ControllerAction? actionFor(int keyId) {
    for (final e in keys.entries) {
      if (e.value == keyId) return e.key;
    }
    return null;
  }

  /// Binds [keyId] to [a], taking it off any other action.
  ControllerMapping assign(ControllerAction a, int keyId) => ControllerMapping({
    for (final e in keys.entries)
      if (e.value != keyId && e.key != a) e.key: e.value,
    a: keyId,
  });

  ControllerMapping clear(ControllerAction a) => ControllerMapping({
    for (final e in keys.entries)
      if (e.key != a) e.key: e.value,
  });

  @override
  bool operator ==(Object other) =>
      other is ControllerMapping && mapEquals(other.keys, keys);

  @override
  int get hashCode => Object.hashAllUnordered(
    keys.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Drops a repeat of the same action shortly after it was accepted, so a
/// bouncing button cannot log twice.
class ControllerPressFilter {
  ControllerPressFilter({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const window = Duration(milliseconds: 600);

  final DateTime Function() _now;
  final _last = <ControllerAction, DateTime>{};

  bool accept(ControllerAction a) {
    final t = _now();
    final prev = _last[a];
    if (prev != null && t.difference(prev) < window) return false;
    _last[a] = t;
    return true;
  }
}
