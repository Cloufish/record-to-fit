import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/library/youtube_link.dart';
import 'package:record_to_fit/ui/settings/drawing_credits_tile.dart';

class _Opener implements LinkOpener {
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

void main() {
  testWidgets('names both sources and the licence, with links', (t) async {
    final opener = _Opener();
    await t.pumpWidget(
      ProviderScope(
        overrides: [linkOpenerProvider.overrideWithValue(opener)],
        child: const MaterialApp(home: Scaffold(body: DrawingCreditsTile())),
      ),
    );
    await t.tap(find.text('Exercise drawings'));
    await t.pumpAndSettle();
    for (final name in ['Everkinetic', 'Workout Guide', 'CC BY-SA 4.0']) {
      await t.tap(find.text(name));
    }
    expect(opener.opened, [everkineticUri, workoutGuideUri, drawingLicenceUri]);
    expect(find.textContaining('made for this app'), findsOneWidget);
  });
}
