import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

/// A user-chosen folder (Android Storage Access Framework tree) that
/// automatic backups are written into. No storage permission is needed: the
/// picker grants access to exactly that folder and the grant is persisted.
abstract class BackupFolder {
  /// Opens the system folder picker. Null when the user cancels.
  Future<String?> pick();

  /// Whether the persisted read/write grant for [treeUri] is still valid.
  Future<bool> hasAccess(String treeUri);

  /// Files (not sub-folders) directly inside the folder.
  Future<List<({String name, String uri})>> list(String treeUri);

  /// Copies [source] into the folder as [name], replacing a same-named file.
  Future<void> write(String treeUri, String name, File source);

  /// Deletes the file at [docUri].
  Future<void> delete(String docUri);
}

class SafBackupFolder implements BackupFolder {
  final _util = SafUtil();
  final _stream = SafStream();

  @override
  Future<String?> pick() async => (await _util.pickDirectory(
    writePermission: true,
    persistablePermission: true,
  ))?.uri;

  @override
  Future<bool> hasAccess(String treeUri) =>
      _util.hasPersistedPermission(treeUri, checkRead: true, checkWrite: true);

  @override
  Future<List<({String name, String uri})>> list(String treeUri) async => [
    for (final f in await _util.list(treeUri))
      if (!f.isDir) (name: f.name, uri: f.uri),
  ];

  @override
  Future<void> write(String treeUri, String name, File source) async {
    await _stream.pasteLocalFile(
      source.path,
      treeUri,
      name,
      'application/zip',
      overwrite: true,
    );
  }

  @override
  Future<void> delete(String docUri) => _util.delete(docUri, false);
}

final backupFolderProvider = Provider<BackupFolder>((ref) => SafBackupFolder());
