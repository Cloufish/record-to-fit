import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_restart.dart';
import '../../data/ai_export.dart';
import '../../data/backup.dart';
import '../../data/providers.dart';
import '../../data/seed.dart';
import '../../domain/workout_session.dart';

bool _exporting = false;

/// Builds a backup zip in the cache dir and opens the share sheet
/// ("Save to Files" / Drive / etc. from there).
Future<void> exportBackupFlow(BuildContext context, WidgetRef ref) async {
  if (_exporting) return;
  _exporting = true;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final outDir = Directory('${ref.read(photoCacheDirProvider).path}/backups');
    final db = ref.read(databaseProvider);
    final docs = ref.read(appDocsDirProvider);
    // Clearing the previous export happens under the lock, never while
    // another backup is writing its zip.
    final file = await backupLock.run(() async {
      if (outDir.existsSync()) outDir.deleteSync(recursive: true);
      return exportBackup(db, docs, outDir, holdsLock: true);
    });
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  } catch (e) {
    final msg = e is BackupException ? e.message : '$e';
    messenger.showSnackBar(SnackBar(content: Text('Export failed: $msg')));
  } finally {
    _exporting = false;
  }
}

/// Restoring replaces the database under a running workout, so it is refused.
const importBlockedByWorkoutMessage =
    'Finish or discard your workout before restoring a backup';

Future<void> importBackupFlow(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  if (ref.read(workoutSessionProvider).workoutId != null) {
    messenger.showSnackBar(
      const SnackBar(content: Text(importBlockedByWorkoutMessage)),
    );
    return;
  }
  final db = ref.read(databaseProvider);
  final docs = ref.read(appDocsDirProvider);
  final afterImport = ref.read(afterImportProvider);
  try {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null) return;
    final zip = File(path);
    final info = await inspectBackup(zip);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Import backup?'),
        content: Text(
          'Backup from ${info.exportedAt?.toString().split('.').first ?? 'unknown date'}\n'
          '${info.workouts} workouts, ${info.sets} sets, '
          '${info.photos} photos, ${info.measurements} measurements\n\n'
          'This replaces all current data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final library = await rootBundle.loadString(
      'assets/exercises/exercises.json',
    );
    final result = await importBackup(
      db,
      docs,
      zip,
      onImported: () async {
        // Restore library exercises missing from an older backup.
        await seedLibrary(db, library);
        await afterImport();
      },
    );
    // Data is replaced at this point: always restart the app.
    final warn = result.warnings;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          warn.isEmpty
              ? 'Restored. The app is reloading.'
              : 'Data restored, but ${warn.join('; ')}.',
        ),
      ),
    );
    if (context.mounted) AppRestart.restart(context);
  } on BackupException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Import failed: $e')));
  }
}

bool _exportingAi = false;

/// Writes the training data as YAML (see [buildAiExport]) to the cache dir
/// and opens the share sheet, so it can be handed to Claude or saved.
Future<void> exportAiFlow(BuildContext context, WidgetRef ref) async {
  if (_exportingAi) return;
  _exportingAi = true;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final now = ref.read(workoutClockProvider)();
    final text = await buildAiExport(ref.read(databaseProvider), now: now);
    final dir = Directory('${ref.read(photoCacheDirProvider).path}/ai_export');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/record-to-fit-training-$stamp.yaml');
    await file.writeAsString(text);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/yaml')],
        subject: 'Record to Fit training export',
      ),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
  } finally {
    _exportingAi = false;
  }
}
