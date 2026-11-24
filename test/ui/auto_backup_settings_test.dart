import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/providers.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/platform/backup_folder.dart';
import 'package:record_to_fit/ui/settings/auto_backup_section.dart';
import 'package:record_to_fit/ui/settings/settings_screen.dart';

class _Folder implements BackupFolder {
  String? picks = 'tree://new';
  int picked = 0;

  @override
  Future<String?> pick() async {
    picked++;
    return picks;
  }

  @override
  Future<bool> hasAccess(String treeUri) async => true;

  @override
  Future<List<({String name, String uri})>> list(String treeUri) async => [];

  @override
  Future<void> write(String treeUri, String name, File source) async {}

  @override
  Future<void> delete(String docUri) async {}
}

void main() {
  late AppDatabase db;
  late SettingsRepo repo;
  late _Folder folder;
  final now = DateTime(2026, 11, 24, 12);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump();
    }
  }

  Future<void> pumpSection(WidgetTester t) async {
    db = AppDatabase.forTesting();
    repo = SettingsRepo(db);
    folder = _Folder();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          backupFolderProvider.overrideWithValue(folder),
          workoutClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AutoBackupSection()),
          ),
        ),
      ),
    );
    await settle(t);
  }

  Future<void> tearDownScreen(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 1));
    await t.runAsync(db.close);
  }

  testWidgets('shows "Never" before any backup', (t) async {
    await pumpSection(t);
    expect(find.text('Last backup: Never'), findsOneWidget);
    await tearDownScreen(t);
  });

  testWidgets('shows how long ago the last backup was', (t) async {
    await pumpSection(t);
    await t.runAsync(() => repo.setAutoBackupEnabled(true));
    await settle(t);
    await t.runAsync(() => repo.setAutoBackupFolder('tree://x'));
    await settle(t);
    await t.runAsync(
      () => repo.recordAutoBackupSuccess(now.subtract(const Duration(days: 3))),
    );
    await settle(t);
    await settle(t);
    expect(find.text('Last backup: 3 days ago'), findsOneWidget);
    expect(find.text('Fix'), findsNothing);
    await tearDownScreen(t);
  });

  testWidgets('failure banner has Fix, which re-picks the folder', (t) async {
    await pumpSection(t);
    await t.runAsync(() => repo.setAutoBackupEnabled(true));
    await settle(t);
    await t.runAsync(() => repo.setAutoBackupFolder('tree://old'));
    await settle(t);
    await t.runAsync(
      () => repo.recordAutoBackupError(
        'The backup folder is no longer accessible',
      ),
    );
    await settle(t);
    await settle(t);
    expect(find.textContaining('no longer accessible'), findsOneWidget);
    await t.tap(find.text('Fix'));
    await settle(t);
    expect(folder.picked, 1);
    expect(find.textContaining('no longer accessible'), findsNothing);
    expect((await t.runAsync(repo.autoBackup))!.treeUri, 'tree://new');
    await tearDownScreen(t);
  });

  testWidgets('turning on without a folder asks for one first', (t) async {
    await pumpSection(t);
    await t.tap(find.byType(Switch));
    await settle(t);
    final s = (await t.runAsync(repo.autoBackup))!;
    expect(folder.picked, 1);
    expect(s.enabled, isTrue);
    expect(s.treeUri, 'tree://new');
    await tearDownScreen(t);
  });

  testWidgets('cancelling the picker leaves it off', (t) async {
    await pumpSection(t);
    folder.picks = null;
    await t.tap(find.byType(Switch));
    await settle(t);
    expect((await t.runAsync(repo.autoBackup))!.enabled, isFalse);
    await tearDownScreen(t);
  });

  testWidgets('the settings screen includes the section', (t) async {
    db = AppDatabase.forTesting();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await settle(t);
    await t.scrollUntilVisible(
      find.text('Automatic backup'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(AutoBackupSection), findsOneWidget);
    await tearDownScreen(t);
  });
}
