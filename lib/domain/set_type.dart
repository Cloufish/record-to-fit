enum SetType { weightReps, bodyweightReps, assisted, timed }

SetType defaultSetTypeFor({
  required String name,
  required String? equipment,
  String? category,
}) {
  if (category == 'cardio') return SetType.timed;
  final n = name.toLowerCase();
  if (n.contains('plank') || n.contains('hold')) return SetType.timed;
  if (n.contains('assisted')) return SetType.assisted;
  if (equipment == 'body only') return SetType.bodyweightReps;
  return SetType.weightReps;
}
