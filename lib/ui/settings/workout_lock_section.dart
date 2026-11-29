import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../platform/workout_lock.dart';
import '../common/insets.dart';

/// Explains how to turn on App pinning, which the workout lock relies on.
Future<void> showLockSetupSheet(BuildContext context, WidgetRef ref) {
  final platform = ref.read(lockTaskPlatformProvider);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        key: const Key('lock-setup-sheet'),
        padding: withBottomInset(ctx, const EdgeInsets.all(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Set up the workout lock',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'The lock uses Android app pinning, which keeps other people '
              'from leaving the app. In your phone settings (Security or '
              'Privacy), turn on "App pinning" (also called "Screen '
              'pinning"), and turn on "Require password to unpin" so only '
              'you can get out.',
            ),
            const SizedBox(height: 8),
            const Text(
              'During a workout, the lock button in the top bar unlocks with '
              'your fingerprint, face or phone PIN, so you can use other '
              'apps while the workout keeps running.',
            ),
            const SizedBox(height: 8),
            const Text(
              'A screen lock (PIN, pattern, password or fingerprint) must be '
              'set on the phone, otherwise anyone can unlock it.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('lock-open-settings'),
              icon: const Icon(Icons.settings),
              label: const Text('Open settings'),
              onPressed: () async {
                try {
                  await platform.openPinningSettings();
                } catch (_) {}
              },
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('lock-setup-done'),
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The "Lock phone to app during workouts" switch.
class WorkoutLockTile extends ConsumerWidget {
  const WorkoutLockTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    key: const Key('workout-lock'),
    secondary: const Icon(Icons.lock_outline),
    title: const Text('Lock phone to app during workouts'),
    subtitle: const Text(
      'Pins the app when a workout starts; unlock with fingerprint, '
      'face or PIN',
    ),
    value: ref.watch(workoutLockEnabledProvider).value ?? false,
    onChanged: (on) async {
      final repo = ref.read(settingsRepoProvider);
      await repo.setWorkoutLockEnabled(on);
      if (!on || !context.mounted) return;
      if (await repo.lockSetupSeen() || !context.mounted) return;
      await repo.setLockSetupSeen();
      if (context.mounted) await showLockSetupSheet(context, ref);
    },
  );
}
