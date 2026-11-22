import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../platform/permissions.dart';
import '../../platform/reminder_scheduler.dart';
import '../workout/permission_checklist_screen.dart';

final _reminderSettingsProvider = StreamProvider<ReminderSettings>(
  (ref) => ref.watch(settingsRepoProvider).watchReminderSettings(),
);

/// Whether exact alarms are allowed; reminders run late without them.
final reminderExactAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(notificationsPortProvider).canScheduleExact(),
);

/// Whether the notification permission is granted; without it no reminder is
/// ever shown.
final reminderNotificationsAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) async =>
      (await ref
          .watch(permissionCheckerProvider)
          .checkAll())[PermissionItem.notifications] ==
      true,
);

String formatMinutes(int minutes) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(minutes ~/ 60)}:${two(minutes % 60)}';
}

const _slotLabels = ['Morning', 'Afternoon', 'Evening'];

/// Settings rows for the workout reminders: master switch, three times and a
/// warning when exact alarms are unavailable.
class ReminderSettingsSection extends ConsumerStatefulWidget {
  const ReminderSettingsSection({super.key});

  @override
  ConsumerState<ReminderSettingsSection> createState() => _State();
}

class _State extends ConsumerState<ReminderSettingsSection> {
  String? _error;

  Future<void> _save(ReminderSettings next) async {
    await ref.read(settingsRepoProvider).setReminderSettings(next);
    if (mounted) requestReminderRebuildFromUi(ref);
  }

  Future<void> _pickTime(ReminderSettings current, int index) async {
    final minutes = current.minutesOfDay[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      initialEntryMode: TimePickerEntryMode.input,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final times = [...current.minutesOfDay];
    times[index] = picked.hour * 60 + picked.minute;
    final problem = ReminderSettings.validate(times);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _error = null);
    await _save(current.copyWith(minutesOfDay: times));
  }

  Future<void> _openChecklist() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const PermissionChecklistScreen(),
      ),
    );
    ref.invalidate(reminderExactAllowedProvider);
    ref.invalidate(reminderNotificationsAllowedProvider);
    if (mounted) requestReminderRebuildFromUi(ref);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_reminderSettingsProvider).value;
    if (settings == null) return const SizedBox.shrink();
    final exactAllowed = ref.watch(reminderExactAllowedProvider).value;
    final notificationsAllowed = ref
        .watch(reminderNotificationsAllowedProvider)
        .value;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          key: const Key('reminders-enabled'),
          title: const Text('Workout reminders'),
          subtitle: const Text('On planned days, 07:00 to 22:00 only'),
          value: settings.enabled,
          onChanged: (v) => _save(settings.copyWith(enabled: v)),
        ),
        if (settings.enabled && notificationsAllowed == false)
          Card(
            key: const Key('reminders-notifications-warning'),
            color: scheme.errorContainer,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(
              leading: Icon(Icons.warning_amber, color: scheme.error),
              title: const Text(
                'Notifications are off, so reminders will not be shown.',
              ),
              trailing: TextButton(
                key: const Key('reminders-notifications-fix'),
                onPressed: _openChecklist,
                child: const Text('Fix'),
              ),
            ),
          ),
        if (settings.enabled && exactAllowed == false)
          Card(
            key: const Key('reminders-exact-warning'),
            color: scheme.errorContainer,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(
              leading: Icon(Icons.warning_amber, color: scheme.error),
              title: const Text(
                'Exact alarms are off, so reminders may arrive late.',
              ),
              trailing: TextButton(
                onPressed: _openChecklist,
                child: const Text('Fix'),
              ),
            ),
          ),
        if (settings.enabled)
          for (var i = 0; i < _slotLabels.length; i++)
            ListTile(
              key: Key('reminder-time-$i'),
              title: Text(_slotLabels[i]),
              trailing: Text(formatMinutes(settings.minutesOfDay[i])),
              onTap: () => _pickTime(settings, i),
            ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              _error!,
              key: const Key('reminders-error'),
              style: TextStyle(color: scheme.error),
            ),
          ),
      ],
    );
  }
}
