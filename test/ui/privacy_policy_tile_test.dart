import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/ui/library/youtube_link.dart';
import 'package:record_to_fit/ui/settings/privacy_policy_tile.dart';

class _Opener implements LinkOpener {
  _Opener(this.works);
  final bool works;
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return works;
  }
}

void main() {
  Future<_Opener> tap(WidgetTester t, {required bool works}) async {
    final opener = _Opener(works);
    await t.pumpWidget(
      ProviderScope(
        overrides: [linkOpenerProvider.overrideWithValue(opener)],
        child: const MaterialApp(home: Scaffold(body: PrivacyPolicyTile())),
      ),
    );
    await t.tap(find.text('Privacy policy'));
    await t.pump();
    return opener;
  }

  testWidgets('opens the published policy', (t) async {
    final opener = await tap(t, works: true);
    expect(opener.opened, [privacyPolicyUri]);
    expect(find.byType(SnackBar), findsNothing);
    // The address points at a file that exists in this repository.
    final path = privacyPolicyUri.path.split('/blob/main/').last;
    expect(File(path).existsSync(), isTrue);
  });

  testWidgets('shows the address when no browser opens', (t) async {
    await tap(t, works: false);
    expect(find.textContaining('privacy-policy.md'), findsOneWidget);
  });
}
