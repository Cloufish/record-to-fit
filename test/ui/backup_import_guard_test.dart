import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/domain/workout_session.dart';
import 'package:record_to_fit/ui/settings/backup_actions.dart';

class _ActiveSession extends WorkoutSession {
  @override
  WorkoutSessionState build() => const WorkoutSessionState(workoutId: 1);
}

void main() {
  testWidgets('restoring a backup is refused while a workout is active', (
    t,
  ) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [workoutSessionProvider.overrideWith(_ActiveSession.new)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => importBackupFlow(context, ref),
                child: const Text('Import'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Import'));
    await t.pump();

    expect(find.text(importBlockedByWorkoutMessage), findsOneWidget);
  });
}
