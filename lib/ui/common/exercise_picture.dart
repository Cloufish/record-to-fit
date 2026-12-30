import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../domain/muscles.dart';
import 'body_map.dart';
import 'exercise_image.dart';

/// The owner's own photos of [exercise]. Databases and backups from older
/// versions still hold `asset:` refs to pictures the app no longer has.
List<String> ownPhotos(Exercise exercise) => [
  for (final ref in exercise.images)
    if (ref.startsWith('file:')) ref,
];

List<Muscle> _muscles(List<String> names) =>
    names.map(Muscle.fromDb).whereType<Muscle>().toList();

/// Main muscles in full accent, assisting ones paler.
Map<Muscle, double> _worked(Exercise e) => {
  for (final m in _muscles(e.secondaryMuscles)) m: 0.4,
  for (final m in _muscles(e.primaryMuscles)) m: 1,
};

/// Square list thumbnail: the owner's photo, or the body map zoomed in on the
/// main muscle. Decorative, as the name is always next to it.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb(this.exercise, {super.key, this.size = 56});

  final Exercise exercise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final photo = ownPhotos(exercise).firstOrNull;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox.square(
          dimension: size,
          child: photo != null
              ? ExerciseImage(
                  photo,
                  width: size,
                  height: size,
                  cacheWidth: (size * 3).round(),
                )
              : _zoomedMap(),
        ),
      ),
    );
  }

  Widget _zoomedMap() {
    final main = _muscles(exercise.primaryMuscles).firstOrNull;
    if (main == null) return const Icon(Icons.fitness_center);
    final side = sideFor(main);
    // The figure is twice as tall as the thumbnail; slide it so the muscle
    // sits in the middle.
    final height = size * 2;
    final centre = muscleCentre(main, side) * height;
    final top = (size / 2 - centre).clamp(size - height, 0.0);
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: top,
          child: BodyMap(
            side: side,
            intensity: _worked(exercise),
            height: height,
          ),
        ),
      ],
    );
  }
}

/// Front and back figures with the muscles [exercise] works.
class ExerciseFigures extends StatelessWidget {
  const ExerciseFigures(this.exercise, {super.key, required this.height});

  final Exercise exercise;
  final double height;

  @override
  Widget build(BuildContext context) {
    final worked = _worked(exercise);
    if (worked.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Icon(Icons.fitness_center)),
      );
    }
    return Semantics(
      image: true,
      label: musclesWorked(exercise),
      // Narrow, tall cards: shrink rather than overflow.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final side in BodySide.values)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: height * 0.05),
                child: BodyMap(side: side, intensity: worked, height: height),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Works chest. Also shoulders, triceps."
String musclesWorked(Exercise e) => [
  if (e.primaryMuscles.isNotEmpty) 'Works ${e.primaryMuscles.join(', ')}.',
  if (e.secondaryMuscles.isNotEmpty) 'Also ${e.secondaryMuscles.join(', ')}.',
].join(' ');
