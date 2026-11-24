import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/backup_folder.dart';
import 'backup.dart';
import 'db.dart';
import 'providers.dart';
import 'settings_repo.dart';

enum AutoBackupResult { skipped, success, failure }

const autoBackupInterval = Duration(days: 7);
const autoBackupKeep = 5;

class AutoBackupException implements Exception {
  AutoBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

const _autoPrefix = 'record-to-fit-auto-';

/// Writes a backup into the chosen folder when the last one is a week old.
/// Failures are recorded in settings (never thrown) so the UI can show them.
class AutoBackup {
  AutoBackup({
    required this.db,
    required this.appDocs,
    required this.tempDir,
    required this.settings,
    required this.folder,
  });

  final AppDatabase db;
  final Directory appDocs;
  final Directory tempDir;
  final SettingsRepo settings;
  final BackupFolder folder;

  Future<AutoBackupResult>? _inFlight;

  /// Concurrent callers share one run.
  Future<AutoBackupResult> runIfDue({required DateTime now}) =>
      _inFlight ??= _run(now).whenComplete(() => _inFlight = null);

  Future<AutoBackupResult> _run(DateTime now) async {
    final AutoBackupSettings s;
    try {
      s = await settings.autoBackup();
    } catch (_) {
      return AutoBackupResult.skipped;
    }
    final uri = s.treeUri;
    if (!s.enabled || uri == null) return AutoBackupResult.skipped;
    final last = s.lastSuccess;
    if (last != null && now.difference(last) < autoBackupInterval) {
      return AutoBackupResult.skipped;
    }
    // An import (or another backup, e.g. from before an app restart) is in
    // progress: try again on the next trigger instead of queueing behind it.
    if (backupLock.busy) return AutoBackupResult.skipped;
    return backupLock.run(() => _runLocked(now, uri));
  }

  Future<AutoBackupResult> _runLocked(DateTime now, String uri) async {
    sweepStaleAutoBackupDirs(tempDir);
    // A folder of its own, so no other run can delete files in use.
    final work = Directory(
      '${tempDir.path}/auto_backup_${DateTime.now().microsecondsSinceEpoch}',
    );
    try {
      if (!await folder.hasAccess(uri)) {
        throw AutoBackupException('The backup folder is no longer accessible');
      }
      final zip = await exportBackup(
        db,
        appDocs,
        work,
        now: now,
        holdsLock: true,
      );
      await folder.write(uri, _fileName(now), zip);
      await settings.recordAutoBackupSuccess(now);
    } catch (e) {
      await _recordError(
        e is AutoBackupException
            ? e.message
            : '$e'.replaceFirst('Exception: ', ''),
      );
      return AutoBackupResult.failure;
    } finally {
      try {
        if (work.existsSync()) work.deleteSync(recursive: true);
      } catch (_) {}
    }
    try {
      await _prune(uri);
    } catch (e) {
      await _recordError('Backup saved, but old backups could not be removed');
    }
    return AutoBackupResult.success;
  }

  Future<void> _recordError(String message) async {
    try {
      await settings.recordAutoBackupError(message);
    } catch (_) {}
  }

  /// Keeps the newest [autoBackupKeep] auto files; only ever touches files
  /// with the auto prefix.
  Future<void> _prune(String uri) async {
    final autos = [
      for (final f in await folder.list(uri))
        if (f.name.startsWith(_autoPrefix) && f.name.endsWith('.zip')) f,
    ]..sort((a, b) => b.name.compareTo(a.name));
    for (final old in autos.skip(autoBackupKeep)) {
      await folder.delete(old.uri);
    }
  }

  static String _fileName(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '$_autoPrefix${d.year}-${two(d.month)}-${two(d.day)}.zip';
  }
}

final autoBackupProvider = Provider<AutoBackup>(
  (ref) => AutoBackup(
    db: ref.watch(databaseProvider),
    appDocs: ref.watch(appDocsDirProvider),
    tempDir: ref.watch(photoCacheDirProvider),
    settings: ref.watch(settingsRepoProvider),
    folder: ref.watch(backupFolderProvider),
  ),
);

/// Coalesces bursts of requests (start, resume, workout finish) into one run
/// shortly after the last, so it never competes with the first frame.
class AutoBackupDebouncer {
  AutoBackupDebouncer(this._run, {this.delay = const Duration(seconds: 3)});

  final Future<void> Function() _run;
  final Duration delay;
  Timer? _timer;

  void request() {
    _timer?.cancel();
    _timer = Timer(delay, () async {
      try {
        await _run();
      } catch (_) {}
    });
  }

  void dispose() => _timer?.cancel();
}

final autoBackupDebouncerProvider = Provider<AutoBackupDebouncer>((ref) {
  final d = AutoBackupDebouncer(
    () => ref
        .read(autoBackupProvider)
        .runIfDue(now: ref.read(workoutClockProvider)()),
  );
  ref.onDispose(d.dispose);
  return d;
});

/// Asks for an automatic backup soon (it only runs if one is due).
void requestAutoBackup(Ref ref) =>
    ref.read(autoBackupDebouncerProvider).request();

/// Same as [requestAutoBackup] for widget code.
void requestAutoBackupFromUi(WidgetRef ref) =>
    ref.read(autoBackupDebouncerProvider).request();

/// Removes work folders left behind by a run the process died in. Call only
/// while no backup runs (under [backupLock], or at launch).
void sweepStaleAutoBackupDirs(Directory tempDir) {
  if (!tempDir.existsSync()) return;
  for (final e in tempDir.listSync()) {
    final name = e.path.replaceAll(r'\', '/').split('/').last;
    if (e is Directory && name.startsWith('auto_backup_')) {
      try {
        e.deleteSync(recursive: true);
      } catch (_) {}
    }
  }
}
