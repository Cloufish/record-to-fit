import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/library/youtube_link.dart';

class FakeLinkOpener implements LinkOpener {
  FakeLinkOpener(this.result);
  final bool result;
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return result;
  }
}

void main() {
  test('youtubeSearchUri builds a results URL', () {
    final uri = youtubeSearchUri('Barbell Bench Press');
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.youtube.com');
    expect(uri.path, '/results');
    expect(uri.queryParameters['search_query'], 'Barbell Bench Press');
  });

  test('youtubeSearchUri encodes & and / safely', () {
    final uri = youtubeSearchUri('Curl & Press/Row');
    expect(uri.queryParameters, {'search_query': 'Curl & Press/Row'});
    expect(uri.toString(), isNot(contains('& ')));
    expect(uri.query.split('&'), hasLength(1));
    expect(uri.path, '/results');
  });

  group('detail screen', () {
    late AppDatabase db;

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> open(WidgetTester tester, FakeLinkOpener opener) async {
      db = AppDatabase.forTesting();
      await tester.runAsync(
        () => db
            .into(db.exercises)
            .insert(
              ExercisesCompanion.insert(
                id: 'a',
                name: 'Bench & Fly',
                category: 'strength',
                primaryMuscles: const ['chest'],
                secondaryMuscles: const [],
                instructions: const [],
                images: const [],
                setType: SetType.weightReps,
                isCustom: true,
              ),
            ),
      );
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            appDocsDirProvider.overrideWithValue(Directory.systemTemp),
            linkOpenerProvider.overrideWithValue(opener),
          ],
          child: const MaterialApp(home: ExerciseDetailScreen(exerciseId: 'a')),
        ),
      );
      await settle(tester);
    }

    Future<void> teardown(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(db.close);
    }

    testWidgets('tap opens YouTube search for the exercise', (tester) async {
      final opener = FakeLinkOpener(true);
      await open(tester, opener);
      await tester.ensureVisible(find.text('Search on YouTube'));
      await tester.tap(find.text('Search on YouTube'));
      await settle(tester);
      expect(opener.opened, [youtubeSearchUri('Bench & Fly')]);
      expect(find.text("Couldn't open YouTube"), findsNothing);
      await teardown(tester);
    });

    testWidgets('shows snackbar when it cannot open', (tester) async {
      final opener = FakeLinkOpener(false);
      await open(tester, opener);
      await tester.ensureVisible(find.text('Search on YouTube'));
      await tester.tap(find.text('Search on YouTube'));
      await settle(tester);
      expect(find.text("Couldn't open YouTube"), findsOneWidget);
      await teardown(tester);
    });
  });
}
