import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/data/db.dart';
import 'package:record_to_fit/data/exercise_drawings.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/domain/set_type.dart';
import 'package:record_to_fit/ui/common/body_map.dart';
import 'package:record_to_fit/ui/common/exercise_drawing.dart';
import 'package:record_to_fit/ui/common/exercise_image.dart';
import 'package:record_to_fit/ui/common/exercise_picture.dart';
import 'package:record_to_fit/ui/common/picture_loop.dart';

Exercise _exercise({
  String id = 'e',
  String name = 'E',
  bool custom = false,
  List<String> primary = const ['chest'],
  List<String> secondary = const [],
  List<String> images = const [],
}) => Exercise(
  id: id,
  name: name,
  category: 'strength',
  primaryMuscles: primary,
  secondaryMuscles: secondary,
  instructions: const [],
  images: images,
  setType: SetType.weightReps,
  isCustom: custom,
  archived: false,
);

void main() {
  Future<void> pump(WidgetTester t, Widget w) => t.pumpWidget(
    MaterialApp(
      home: Scaffold(body: Center(child: w)),
    ),
  );

  testWidgets('pictures from older versions fall back to the body map', (
    t,
  ) async {
    final e = _exercise(images: ['asset:assets/exercises/img/E/0.jpg']);
    expect(ownPhotos(e), isEmpty);
    await pump(t, ExerciseThumb(e));
    expect(find.byType(BodyMap), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported), findsNothing);
  });

  testWidgets("the owner's photo wins over the body map", (t) async {
    await pump(t, ExerciseThumb(_exercise(images: ['file:x.jpg'])));
    expect(find.byType(ExerciseImage), findsOneWidget);
    expect(find.byType(BodyMap), findsNothing);
  });

  testWidgets('a drawing wins over the body map, a photo over the drawing', (
    t,
  ) async {
    await pump(t, ExerciseThumb(_exercise(id: 'Barbell_Squat')));
    expect(find.byType(DrawingFrame), findsOneWidget);
    expect(find.byType(BodyMap), findsNothing);

    await pump(
      t,
      ExerciseThumb(_exercise(id: 'Barbell_Squat', images: ['file:x.jpg'])),
    );
    expect(find.byType(ExerciseImage), findsOneWidget);
    expect(find.byType(DrawingFrame), findsNothing);
  });

  testWidgets('the picture plays all frames of the drawing', (t) async {
    final squat = _exercise(id: 'Barbell_Squat');
    await pump(t, ExercisePicture(squat, height: 200));
    expect(
      t.widget<PictureLoop>(find.byType(PictureLoop)).frames,
      hasLength(3),
    );
    expect(find.bySemanticsLabel('Drawing of E'), findsOneWidget);

    // Nothing drawn: the muscles instead.
    await pump(t, ExercisePicture(_exercise(), height: 200));
    expect(find.byType(PictureLoop), findsNothing);
    expect(find.byType(BodyMap), findsNWidgets(2));
  });

  group("the owner's own exercise", () {
    List<String> drawn(String name, {bool custom = true}) =>
        drawingsOf(_exercise(id: 'custom_1', name: name, custom: custom));

    test('gets a drawing by its name, however it is written', () {
      final deadHang = drawn('Dead Hang');
      expect(deadHang, ['own-st-dead-hang-1']);
      expect(drawn('dead-hang '), deadHang);
      expect(drawn('DEAD HANGS'), deadHang);
      expect(drawn('Scapular Push Up'), isNotEmpty);
      expect(drawn('Sphinx Stretch'), isNotEmpty);
    });

    test('gets the drawing of a library exercise with the same name', () {
      expect(drawn('Barbell squat'), exerciseDrawings['Barbell_Squat']);
      expect(drawn('Pull-Up'), exerciseDrawings['Pullups']);
    });

    test('gets none under a name nothing is drawn for', () {
      expect(drawn('Dead Hang with a twist'), isEmpty);
      expect(drawn('...'), isEmpty);
      expect(drawn('Dead Hang', custom: false), isEmpty);
    });

    testWidgets('shows its photo rather than the drawing', (t) async {
      await pump(
        t,
        ExerciseThumb(
          _exercise(
            id: 'custom_1',
            name: 'Dead Hang',
            custom: true,
            images: const ['file:x.jpg'],
          ),
        ),
      );
      expect(find.byType(ExerciseImage), findsOneWidget);
      expect(find.byType(DrawingFrame), findsNothing);
    });
  });

  testWidgets('no known muscle shows the icon', (t) async {
    await pump(t, ExerciseThumb(_exercise(primary: const ['nonsense'])));
    expect(find.byIcon(Icons.fitness_center), findsOneWidget);
  });

  testWidgets('the main muscle is inside the thumbnail for every muscle', (
    t,
  ) async {
    for (final m in Muscle.values) {
      await pump(t, ExerciseThumb(_exercise(primary: [m.dbName])));
      final thumb = t.getRect(find.byType(ExerciseThumb));
      final map = t.getRect(find.byType(BodyMap));
      final y = map.top + muscleCentre(m, sideFor(m)) * map.height;
      expect(thumb.contains(Offset(thumb.center.dx, y)), isTrue, reason: '$m');
      expect(map.top, lessThanOrEqualTo(thumb.top), reason: '$m');
      expect(map.bottom, greaterThanOrEqualTo(thumb.bottom), reason: '$m');
    }
  });

  testWidgets('figures show both sides, main muscles stronger', (t) async {
    await pump(
      t,
      ExerciseFigures(_exercise(secondary: const ['triceps']), height: 160),
    );
    final maps = t.widgetList<BodyMap>(find.byType(BodyMap)).toList();
    expect(maps.map((m) => m.side), BodySide.values);
    expect(maps.first.intensity[Muscle.chest], 1);
    expect(maps.first.intensity[Muscle.triceps], lessThan(1));
    expect(find.bySemanticsLabel('Works chest. Also triceps.'), findsOneWidget);
  });

  testWidgets('figures shrink in a card that is tall and narrow', (t) async {
    await pump(
      t,
      SizedBox(
        width: 120,
        height: 360,
        child: ExerciseFigures(_exercise(), height: 360),
      ),
    );
    expect(t.takeException(), isNull);
  });
}
