import '../data/db.dart';

/// How the library and the routine picker order exercises.
enum LibrarySort {
  popular('Most popular'),
  alphabetical('A–Z');

  const LibrarySort(this.label);

  final String label;
}

const _commonEquipment = {
  'barbell',
  'dumbbell',
  'cable',
  'machine',
  'body only',
  'kettlebells',
};

/// General popularity (1–3) for an exercise that is not in the curated list.
int ruleRating({
  required String category,
  required String? equipment,
  required String? level,
}) {
  var stars = 2;
  if (_commonEquipment.contains(equipment)) stars += 1;
  switch (category) {
    case 'plyometrics':
    case 'strongman':
    case 'stretching':
    case 'cardio':
      stars -= 1;
  }
  if (level == 'expert') stars -= 1;
  return stars.clamp(1, 3);
}

/// ★1–5: the curated value if present, 3 for custom exercises, else the rule.
int popularityOf(Exercise e, Map<String, int> curated) =>
    curated[e.id] ??
    (e.isCustom
        ? 3
        : ruleRating(
            category: e.category,
            equipment: e.equipment,
            level: e.level,
          ));

/// Popular: usage desc, ★ desc, name A–Z. Alphabetical: name A–Z.
/// Popularity is computed once per exercise, not per comparison.
List<Exercise> sortExercises(
  List<Exercise> xs, {
  required LibrarySort sort,
  required Map<String, int> usage,
  required Map<String, int> curated,
}) {
  final keyed = [
    for (final e in xs)
      (
        e,
        e.name.toLowerCase(),
        sort == LibrarySort.popular ? usage[e.id] ?? 0 : 0,
        sort == LibrarySort.popular ? popularityOf(e, curated) : 0,
      ),
  ];
  keyed.sort((a, b) {
    final byUsage = b.$3.compareTo(a.$3);
    if (byUsage != 0) return byUsage;
    final byStars = b.$4.compareTo(a.$4);
    if (byStars != 0) return byStars;
    return a.$2.compareTo(b.$2);
  });
  return [for (final k in keyed) k.$1];
}
