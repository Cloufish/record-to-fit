import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/volume_panel.dart';
import 'volume_providers.dart';
import '../common/insets.dart';

/// Actual weekly sets per muscle group over the last 7 days.
class MuscleBalanceScreen extends ConsumerWidget {
  const MuscleBalanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actual = ref.watch(actualVolumeProvider);
    final thresholds = ref.watch(thresholdsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Muscle balance')),
      body: actual.hasValue && thresholds.hasValue
          ? ListView(
              padding: withBottomInset(
                context,
                const EdgeInsets.symmetric(vertical: 8),
              ),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text('Sets in the last 7 days'),
                ),
                VolumePanel(sets: actual.value!, thresholds: thresholds.value!),
              ],
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
