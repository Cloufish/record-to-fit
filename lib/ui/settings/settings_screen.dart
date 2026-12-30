import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auto_move_service.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../domain/muscles.dart';
import '../../domain/units.dart';
import '../workout/permission_checklist_screen.dart';
import 'appearance_section.dart';
import 'auto_backup_section.dart';
import 'body_profile_screen.dart';
import 'backup_actions.dart';
import 'controller_settings_screen.dart';
import 'plate_calculator_section.dart';
import 'drawing_credits_tile.dart';
import 'privacy_policy_tile.dart';
import 'progression_section.dart';
import 'reminder_settings_section.dart';
import 'routine_import_screen.dart';
import 'set_seconds_tile.dart';
import 'webhook_section.dart';
import 'workout_lock_section.dart';
import '../common/insets.dart';

final _unitProvider = StreamProvider<WeightUnit>(
  (ref) => ref.watch(settingsRepoProvider).watchWeightUnit(),
);

final _thresholdsProvider = StreamProvider<Map<MuscleGroup, int?>>(
  (ref) => ref.watch(settingsRepoProvider).watchThresholds(),
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(settingsRepoProvider);
    final unit = ref.watch(_unitProvider).value ?? WeightUnit.kg;
    final thresholds = ref.watch(_thresholdsProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: withBottomInset(context, EdgeInsets.zero),
        children: [
          const _Header('Appearance'),
          const AppearanceSection(),
          const _Header('Weight unit'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<WeightUnit>(
              segments: const [
                ButtonSegment(value: WeightUnit.kg, label: Text('kg')),
                ButtonSegment(value: WeightUnit.lb, label: Text('lb')),
              ],
              selected: {unit},
              onSelectionChanged: (s) => repo.setWeightUnit(s.first),
            ),
          ),
          const _Header('Muscle targets (sets per week)'),
          if (thresholds != null)
            for (final g in MuscleGroup.values)
              ListTile(
                title: Text(g.label),
                trailing: Text(
                  thresholds[g] == null ? 'Off' : '${thresholds[g]} sets',
                ),
                onTap: () => _editTarget(context, repo, g, thresholds[g]),
              ),
          ListTile(
            leading: const Icon(Icons.restart_alt),
            title: const Text('Reset to defaults'),
            onTap: repo.resetThresholds,
          ),
          const _Header('Rest timer'),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Rest timer permissions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PermissionChecklistScreen(),
              ),
            ),
          ),
          SwitchListTile(
            key: const Key('rest-sound'),
            secondary: const Icon(Icons.volume_up_outlined),
            title: const Text('Sound at rest end'),
            subtitle: const Text(
              'Vibration always on; sound follows headphones',
            ),
            value: ref.watch(restSoundProvider).value ?? false,
            onChanged: repo.setRestSoundEnabled,
          ),
          SwitchListTile(
            key: const Key('auto-move'),
            secondary: const Icon(Icons.event_repeat_outlined),
            title: const Text('Move missed workouts to the next free day'),
            subtitle: const Text('Checked when you open the app'),
            value: ref.watch(autoMoveEnabledProvider).value ?? true,
            onChanged: repo.setAutoMoveEnabled,
          ),
          SwitchListTile(
            key: const Key('track-rpe'),
            secondary: const Icon(Icons.speed_outlined),
            title: const Text('Track RPE'),
            subtitle: const Text('Rate how hard each set felt'),
            value: ref.watch(trackRpeProvider).value ?? true,
            onChanged: repo.setTrackRpe,
          ),
          const _Header('Controller'),
          ListTile(
            leading: const Icon(Icons.sports_esports_outlined),
            title: const Text('Controller buttons'),
            subtitle: const Text('Log sets and control rest from a gamepad'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ControllerSettingsScreen(),
              ),
            ),
          ),
          const _Header('Body profile'),
          ListTile(
            key: const Key('body-profile'),
            leading: const Icon(Icons.person_outline),
            title: const Text('Body profile'),
            subtitle: const Text('Sex, height and body fat measurements'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const BodyProfileScreen(),
              ),
            ),
          ),
          const _Header('Routine estimate'),
          const SetSecondsTile(),
          const _Header('Plate calculator'),
          const PlateCalculatorSection(),
          const _Header('Progression'),
          const ProgressionSection(),
          const _Header('Reminders'),
          const ReminderSettingsSection(),
          const _Header('Backup'),
          const AutoBackupSection(),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Export backup'),
            subtitle: const Text('Share a zip of all data and photos'),
            onTap: () => exportBackupFlow(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.download),
            title: const Text('Import backup'),
            subtitle: const Text('Replaces all current data'),
            onTap: () => importBackupFlow(context, ref),
          ),
          const _Header('Claude'),
          ListTile(
            leading: const Icon(Icons.content_copy),
            title: const Text('Copy instructions for Claude'),
            subtitle: const Text(
              'Teaches Claude the routine format and your exercise names',
            ),
            onTap: () => copyClaudeInstructions(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add),
            title: const Text('Import routines from Claude'),
            subtitle: const Text('From routines.yaml in Drive, or pasted'),
            onTap: () => importFromClaudeFlow(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.psychology_outlined),
            title: const Text('Export for AI analysis'),
            subtitle: const Text(
              'Share your training as a YAML file to give to Claude',
            ),
            onTap: () => exportAiFlow(context, ref),
          ),
          const _Header('Webhook'),
          const WebhookSection(),
          const _Header('Workout lock'),
          const WorkoutLockTile(),
          const _Header('About'),
          const PrivacyPolicyTile(),
          const DrawingCreditsTile(),
        ],
      ),
    );
  }

  Future<void> _editTarget(
    BuildContext context,
    SettingsRepo repo,
    MuscleGroup g,
    int? current,
  ) async {
    final result = await showDialog<_TargetResult>(
      context: context,
      builder: (_) => _TargetDialog(group: g, current: current),
    );
    if (result != null) await repo.setThreshold(g, result.sets);
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _TargetResult {
  const _TargetResult(this.sets);

  /// Null means warnings off.
  final int? sets;
}

class _TargetDialog extends StatefulWidget {
  const _TargetDialog({required this.group, required this.current});

  final MuscleGroup group;
  final int? current;

  @override
  State<_TargetDialog> createState() => _TargetDialogState();
}

class _TargetDialogState extends State<_TargetDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: '${widget.current ?? defaultThresholds[widget.group] ?? 10}',
  );
  late bool _off = widget.current == null;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    if (_off) {
      Navigator.of(context).pop(const _TargetResult(null));
      return;
    }
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null || n < 1 || n > 50) {
      setState(() => _error = 'Enter 1-50');
      return;
    }
    Navigator.of(context).pop(_TargetResult(n));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.group.label),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Off'),
            value: _off,
            onChanged: (v) => setState(() => _off = v),
          ),
          TextField(
            controller: _ctrl,
            enabled: !_off,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Sets per week',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
