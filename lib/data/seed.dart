import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/set_type.dart';
import 'db.dart';

/// Inserts library exercises not yet present (by id). Existing rows are never
/// touched, so the owner's set-type changes survive. Returns rows inserted.
Future<int> seedLibrary(AppDatabase db, String json) async {
  final list = (jsonDecode(json) as List).cast<Map<String, dynamic>>();
  List<String> strs(Object? v) => (v as List? ?? const []).cast<String>();

  return db.transaction(() async {
    final existing = (await db.select(db.exercises).map((r) => r.id).get())
        .toSet();
    var inserted = 0;
    for (final e in list) {
      if (existing.contains(e['id'])) continue;
      final name = e['name'] as String;
      final equipment = e['equipment'] as String?;
      final category = e['category'] as String;
      await db
          .into(db.exercises)
          .insert(
            ExercisesCompanion.insert(
              id: e['id'] as String,
              name: name,
              category: category,
              equipment: Value(equipment),
              level: Value(e['level'] as String?),
              primaryMuscles: strs(e['primaryMuscles']),
              secondaryMuscles: strs(e['secondaryMuscles']),
              instructions: strs(e['instructions']),
              images: strs(e['images']),
              setType: defaultSetTypeFor(
                name: name,
                equipment: equipment,
                category: category,
              ),
              isCustom: false,
            ),
            mode: InsertMode.insertOrIgnore,
          );
      inserted++;
    }
    return inserted;
  });
}
