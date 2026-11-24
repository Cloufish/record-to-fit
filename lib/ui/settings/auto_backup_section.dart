import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auto_backup.dart';
import '../../data/providers.dart';
import '../../data/settings_repo.dart';
import '../../platform/backup_folder.dart';

final _autoBackupProvider = StreamProvider<AutoBackupSettings>(
  (ref) => ref.watch(settingsRepoProvider).watchAutoBackup(),
);

/// "Last backup: ..." wording for the settings line.
String lastBackupLabel(DateTime? last, DateTime now) {
  if (last == null) return 'Last backup: Never';
  final days = now.difference(last).inDays;
  if (days <= 0) return 'Last backup: today';
  return 'Last backup: $days ${days == 1 ? 'day' : 'days'} ago';
}

/// A readable form of a SAF tree URI (`.../tree/primary%3ABackups`).
String folderLabel(String treeUri) {
  final last = treeUri.split('/').last;
  try {
    return Uri.decodeComponent(last);
  } catch (_) {
    return last;
  }
}

class AutoBackupSection extends ConsumerWidget {
  const AutoBackupSection({super.key});

  Future<bool> _pickFolder(WidgetRef ref) async {
    final uri = await ref.read(backupFolderProvider).pick();
    if (uri == null) return false;
    await ref.read(settingsRepoProvider).setAutoBackupFolder(uri);
    return true;
  }

  Future<void> _toggle(WidgetRef ref, AutoBackupSettings s, bool on) async {
    final repo = ref.read(settingsRepoProvider);
    if (on && s.treeUri == null && !await _pickFolder(ref)) return;
    await repo.setAutoBackupEnabled(on);
    if (on) requestAutoBackupFromUi(ref);
  }

  Future<void> _choose(WidgetRef ref) async {
    if (await _pickFolder(ref)) requestAutoBackupFromUi(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(_autoBackupProvider).value;
    if (s == null) return const SizedBox.shrink();
    final now = ref.watch(workoutClockProvider)();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.cloud_upload_outlined),
          title: const Text('Automatic backup'),
          subtitle: const Text(
            'Weekly zip into a folder you choose. Pick a folder synced by '
            'Google Drive or OneDrive.',
          ),
          value: s.enabled,
          onChanged: (on) => _toggle(ref, s, on),
        ),
        ListTile(
          leading: const Icon(Icons.folder_outlined),
          title: Text(
            s.treeUri == null ? 'Choose folder' : folderLabel(s.treeUri!),
          ),
          subtitle: Text(lastBackupLabel(s.lastSuccess, now)),
          onTap: () => _choose(ref),
        ),
        if (s.lastError != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: scheme.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Automatic backup failed: ${s.lastError}',
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
                TextButton(
                  onPressed: () => _choose(ref),
                  child: const Text('Fix'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
