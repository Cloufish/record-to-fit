import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/ui/common/volume_panel.dart';

void main() {
  testWidgets('shows every group with status suffixes', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sets = {for (final g in MuscleGroup.values) g: 0.0}
      ..[MuscleGroup.chest] = 12
      ..[MuscleGroup.back] = 2.5
      ..[MuscleGroup.neck] = 3;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VolumePanel(sets: sets, thresholds: defaultThresholds),
          ),
        ),
      ),
    );
    for (final g in MuscleGroup.values) {
      expect(find.text(g.label), findsOneWidget);
    }
    expect(find.text('12 sets ✓'), findsOneWidget);
    expect(find.text('2.5 sets ⚠ low'), findsOneWidget);
    expect(find.text('0 sets ⚠ missing'), findsWidgets);
    expect(find.text('3 sets'), findsOneWidget); // neck: not tracked
    expect(find.text('0 sets'), findsNWidgets(2)); // forearms, hips
  });
}
