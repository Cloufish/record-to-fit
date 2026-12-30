import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/common/picture_loop.dart';

void main() {
  Future<void> pump(
    WidgetTester t,
    int frames, {
    bool reduceMotion = false,
    bool covered = false,
  }) => t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: TickerMode(
              enabled: !covered,
              child: PictureLoop(
                height: 100,
                frames: [for (var i = 0; i < frames; i++) Text('frame $i')],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  int shown() => [
    for (var i = 0; i < 3; i++)
      if (find.text('frame $i').evaluate().isNotEmpty) i,
  ].single;

  testWidgets('three frames play there and back', (t) async {
    await pump(t, 3);
    final seen = [shown()];
    for (final wait in [
      PictureLoop.hold,
      PictureLoop.pass,
      PictureLoop.hold,
      PictureLoop.pass,
      PictureLoop.hold,
    ]) {
      await t.pump(wait);
      seen.add(shown());
    }
    expect(seen, [0, 1, 2, 1, 0, 1]);
  });

  testWidgets('two frames alternate, one stands still', (t) async {
    await pump(t, 2);
    await t.pump(PictureLoop.hold);
    expect(shown(), 1);
    await t.pump(PictureLoop.hold);
    expect(shown(), 0);

    await pump(t, 1);
    expect(find.byType(IconButton), findsNothing);
    await t.pump(PictureLoop.hold * 3);
    expect(shown(), 0);
  });

  testWidgets('the button stops it and starts it again', (t) async {
    await pump(t, 3);
    await t.tap(find.byTooltip('Pause animation'));
    await t.pump(PictureLoop.hold * 5);
    expect(shown(), 0);
    await t.tap(find.byTooltip('Play animation'));
    await t.pump();
    await t.pump(PictureLoop.hold);
    expect(shown(), 1);
  });

  testWidgets('holds still under another page', (t) async {
    await pump(t, 3, covered: true);
    await t.pump(PictureLoop.hold * 5);
    expect(shown(), 0);
    await pump(t, 3);
    await t.pump(PictureLoop.hold);
    expect(shown(), 1);
  });

  testWidgets('waits for a tap when the phone removes animations', (t) async {
    await pump(t, 3, reduceMotion: true);
    await t.pump(PictureLoop.hold * 5);
    expect(shown(), 0);
    await t.tap(find.byTooltip('Play animation'));
    await t.pump();
    await t.pump(PictureLoop.hold);
    expect(shown(), 1);
  });
}
