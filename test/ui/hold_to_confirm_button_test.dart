import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/common/hold_to_confirm_button.dart';

void main() {
  late int confirmed;
  late int shortTaps;

  Future<void> pump(WidgetTester t, {bool enabled = true}) async {
    confirmed = 0;
    shortTaps = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: HoldToConfirmButton(
              key: const Key('hold'),
              label: 'Finish',
              onConfirmed: enabled ? () => confirmed++ : null,
              onShortTap: () => shortTaps++,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a tap does not confirm, it asks to hold', (t) async {
    await pump(t);
    await t.tap(find.byKey(const Key('hold')));
    await t.pumpAndSettle();
    expect(confirmed, 0);
    expect(shortTaps, 1);
  });

  testWidgets('letting go before the end does not confirm', (t) async {
    await pump(t);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('hold'))));
    await t.pump();
    await t.pump(holdToConfirmDuration * 0.7);
    await g.up();
    await t.pumpAndSettle();
    expect(confirmed, 0);
    expect(shortTaps, 1);
  });

  testWidgets('holding confirms once, without waiting for release', (t) async {
    await pump(t);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('hold'))));
    await t.pump();
    await t.pump(holdToConfirmDuration);
    await t.pump(const Duration(milliseconds: 50));
    expect(confirmed, 1);
    await t.pump(const Duration(seconds: 2));
    await g.up();
    await t.pumpAndSettle();
    expect(confirmed, 1);
    expect(shortTaps, 0);
  });

  testWidgets('a cancelled hold does not confirm', (t) async {
    await pump(t);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('hold'))));
    await t.pump();
    await t.pump(holdToConfirmDuration * 0.5);
    await g.cancel();
    await t.pump();
    await t.pump(holdToConfirmDuration);
    expect(confirmed, 0);
    expect(shortTaps, 0);
  });

  testWidgets('disabled: holding does nothing', (t) async {
    await pump(t, enabled: false);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('hold'))));
    await t.pump();
    await t.pump(holdToConfirmDuration * 2);
    await g.up();
    await t.pumpAndSettle();
    expect(confirmed, 0);
  });
}
