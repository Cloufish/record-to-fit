import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/domain/controller_actions.dart';

void main() {
  final a = LogicalKeyboardKey.gameButtonA.keyId;
  final b = LogicalKeyboardKey.gameButtonB.keyId;
  final x = LogicalKeyboardKey.keyX.keyId;

  test('defaults map A to complete set and B to add 30 s', () {
    final m = ControllerMapping.defaults;
    expect(m.actionFor(a), ControllerAction.completeSet);
    expect(m.actionFor(b), ControllerAction.addRest30);
    expect(m.keys[ControllerAction.skipRest], isNull);
  });

  test('unknown key maps to nothing', () {
    expect(ControllerMapping.defaults.actionFor(x), isNull);
  });

  test('assign moves a key off its previous action', () {
    final m = ControllerMapping.defaults.assign(ControllerAction.skipRest, a);
    expect(m.actionFor(a), ControllerAction.skipRest);
    expect(m.keys[ControllerAction.completeSet], isNull);
    expect(m.actionFor(b), ControllerAction.addRest30);
  });

  test('assign replaces the previous key of the same action', () {
    final m = ControllerMapping.defaults.assign(
      ControllerAction.completeSet,
      x,
    );
    expect(m.actionFor(x), ControllerAction.completeSet);
    expect(m.actionFor(a), isNull);
  });

  test('clear unbinds an action', () {
    final m = ControllerMapping.defaults.clear(ControllerAction.completeSet);
    expect(m.actionFor(a), isNull);
  });

  test('press filter rejects a repeat within 600 ms only', () {
    var now = DateTime(2026, 1, 1, 10);
    final f = ControllerPressFilter(now: () => now);
    expect(f.accept(ControllerAction.completeSet), isTrue);
    now = now.add(const Duration(milliseconds: 300));
    expect(f.accept(ControllerAction.completeSet), isFalse);
    now = now.add(const Duration(milliseconds: 400)); // +700 ms from first
    expect(f.accept(ControllerAction.completeSet), isTrue);
  });

  test('press filter lets a different action through', () {
    var now = DateTime(2026, 1, 1, 10);
    final f = ControllerPressFilter(now: () => now);
    expect(f.accept(ControllerAction.completeSet), isTrue);
    now = now.add(const Duration(milliseconds: 100));
    expect(f.accept(ControllerAction.addRest30), isTrue);
  });
}
