import 'package:flutter_test/flutter_test.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/settings_repo.dart';
import 'package:record_to_fit/domain/appearance.dart';

void main() {
  late AppDatabase db;
  late SettingsRepo repo;
  setUp(() {
    db = AppDatabase.forTesting();
    repo = SettingsRepo(db);
  });
  tearDown(() => db.close());

  test(
    'appearance defaults to system mode, teal, no wallpaper colours',
    () async {
      final a = await repo.appearance();
      expect(a.mode, AppearanceMode.system);
      expect(a.accent, AppAccent.teal);
      expect(a.dynamic, isFalse);
    },
  );

  test('appearance choices persist under their own keys', () async {
    await repo.setAppearanceMode(AppearanceMode.black);
    await repo.setAppAccent(AppAccent.purple);
    await repo.setDynamicColor(true);
    final a = await repo.appearance();
    expect(a.mode, AppearanceMode.black);
    expect(a.accent, AppAccent.purple);
    expect(a.dynamic, isTrue);
    final rows = {
      for (final r in await db.select(db.settings).get()) r.key: r.value,
    };
    expect(rows['appearance.mode'], 'black');
    expect(rows['appearance.accent'], 'purple');
    expect(rows['appearance.dynamic'], 'true');
  });

  test('unknown stored values fall back to the defaults', () async {
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(key: 'appearance.mode', value: 'neon'),
        );
    await db
        .into(db.settings)
        .insert(
          SettingsCompanion.insert(key: 'appearance.accent', value: 'plaid'),
        );
    final a = await repo.appearance();
    expect(a.mode, AppearanceMode.system);
    expect(a.accent, AppAccent.teal);
  });

  test('watchAppearance emits changes', () async {
    final done = expectLater(
      repo.watchAppearance().map((a) => a.accent),
      emitsInOrder([AppAccent.teal, AppAccent.orange]),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await repo.setAppAccent(AppAccent.orange);
    await done;
  });
}
