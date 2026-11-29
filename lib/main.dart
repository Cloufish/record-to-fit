import 'dart:io';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'app_restart.dart';
import 'app_shell.dart';
import 'data/auto_backup.dart';
import 'data/backup.dart';
import 'data/db.dart';
import 'data/providers.dart';
import 'data/body_profile_migration.dart';
import 'data/body_fat_migration.dart';
import 'data/cardio_migration.dart';
import 'data/routine_repo.dart';
import 'data/seed.dart';
import 'data/startup.dart';
import 'platform/reminder_scheduler.dart';
import 'platform/rest_alarm.dart' show deleteLegacyRestChannel;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  final cache = await getTemporaryDirectory();
  final db = AppDatabase(
    NativeDatabase.createInBackground(File('${docs.path}/record_to_fit.db')),
  );
  cleanupBackupLeftovers(docs);
  sweepStaleAutoBackupDirs(cache);
  await seedLibrary(
    db,
    await rootBundle.loadString('assets/exercises/exercises.json'),
  );
  // Best effort: the cardio migration retries next launch (its flag is unset
  // on failure) and colours are assigned again on the next Routines load.
  await bestEffort(() => migrateCardioTimed(db));
  await bestEffort(() => RoutineRepo(db).ensureRoutineColors());
  await bestEffort(() => migrateBodyProfile(db));
  await bestEffort(() => migrateBodyFatType(db));
  await bestEffort(deleteLegacyRestChannel);
  runApp(
    AppRestart(
      child: ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appDocsDirProvider.overrideWithValue(docs),
          photoCacheDirProvider.overrideWithValue(cache),
          // A restored backup brings its own plan, so rebuild the reminders;
          // a reminders failure must never fail the import.
          afterImportProvider.overrideWith(
            (ref) => () async {
              try {
                await ref.read(reminderSchedulerProvider).rebuild();
              } catch (_) {}
            },
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Record to Fit',
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const AppShell(),
    );
  }
}
