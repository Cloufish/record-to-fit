// Renders the README screenshots from the real screens with made-up data:
//
//   flutter test tool/readme_screenshots_test.dart
//
// Lives outside test/, so the normal test run and CI skip it. See
// screenshot_kit.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/app_shell.dart';
import 'package:record_to_fit/ui/library/exercise_detail_screen.dart';
import 'package:record_to_fit/ui/progress/muscle_volume_screen.dart';
import 'package:record_to_fit/ui/progress/overview_screen.dart';

import 'screenshot_kit.dart';

void main() {
  setUpScreenshots();

  shot('today', const AppShell());
  shot('workout', const AppShell(), act: start);
  shot(
    'rest',
    const AppShell(),
    brightness: Brightness.dark,
    act: (t) async {
      await start(t);
      await t.tap(find.byKey(const Key('set-done')));
      await settle(t);
      await wait(t, const Duration(seconds: 47));
    },
  );
  shot(
    'progress',
    const AppShell(),
    act: (t) => t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Progress'),
      ),
    ),
  );
  shot('overview', const OverviewScreen());
  shot(
    'muscles',
    const MuscleVolumeScreen(),
    brightness: Brightness.dark,
    act: (t) => t.tap(find.text('Last 4 weeks')),
  );
  shot(
    'exercise',
    const ExerciseDetailScreen(exerciseId: 'Barbell_Squat'),
    act: (t) => t.drag(find.byType(Scrollable).first, const Offset(0, -590)),
  );
}
