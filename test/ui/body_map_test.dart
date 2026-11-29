import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record_to_fit/domain/muscles.dart';
import 'package:record_to_fit/ui/common/body_map.dart';

void main() {
  const design = Rect.fromLTWH(0, 0, 100, 220);

  group('regions', () {
    test('every muscle has at least one region on its own side', () {
      for (final m in Muscle.values) {
        final side = sideFor(m);
        final hits = regionsFor(side).where((r) => r.muscle == m);
        expect(hits, isNotEmpty, reason: '$m on $side');
      }
    });

    test('regions lie in the design space and are mirrored', () {
      for (final side in BodySide.values) {
        for (final r in regionsFor(side)) {
          final b = r.path.getBounds();
          expect(b.isEmpty, isFalse, reason: '${r.muscle}');
          expect(design.contains(b.topLeft), isTrue, reason: '${r.muscle}');
          expect(design.contains(b.bottomRight), isTrue, reason: '${r.muscle}');
          expect(
            (b.left + b.right) / 2,
            closeTo(50, 0.01),
            reason: '${r.muscle} symmetric',
          );
        }
      }
    });

    test('silhouette spans the design space', () {
      for (final side in BodySide.values) {
        final b = silhouetteFor(side).getBounds();
        expect(b.height, greaterThan(200));
        expect((b.left + b.right) / 2, closeTo(50, 0.01));
      }
    });

    test('brief side lists', () {
      Set<Muscle> on(BodySide s) => {for (final r in regionsFor(s)) r.muscle};
      expect(
        on(BodySide.front),
        containsAll(<Muscle>{
          Muscle.chest,
          Muscle.shoulders,
          Muscle.biceps,
          Muscle.forearms,
          Muscle.abdominals,
          Muscle.quadriceps,
          Muscle.adductors,
          Muscle.abductors,
          Muscle.calves,
          Muscle.neck,
        }),
      );
      expect(
        on(BodySide.back),
        containsAll(<Muscle>{
          Muscle.traps,
          Muscle.lats,
          Muscle.middleBack,
          Muscle.lowerBack,
          Muscle.shoulders,
          Muscle.triceps,
          Muscle.glutes,
          Muscle.hamstrings,
          Muscle.calves,
          Muscle.forearms,
        }),
      );
    });
  });

  group('intensityStep', () {
    test('maps 0..1 onto 0..5', () {
      expect(intensityStep(0), 0);
      expect(intensityStep(-1), 0);
      expect(intensityStep(0.01), 1);
      expect(intensityStep(0.2), 1);
      expect(intensityStep(0.5), 3);
      expect(intensityStep(1), 5);
      expect(intensityStep(3), 5);
    });
  });

  group('widget', () {
    Future<BodyMapPainter> pump(WidgetTester t, BodyMap map) async {
      await t.pumpWidget(MaterialApp(home: Center(child: map)));
      final paint = t.widget<CustomPaint>(
        find.descendant(
          of: find.byType(BodyMap),
          matching: find.byType(CustomPaint),
        ),
      );
      return paint.painter! as BodyMapPainter;
    }

    testWidgets('paints at various sizes without throwing', (t) async {
      for (final h in [24.0, 40.0, 120.0, 260.0]) {
        for (final side in BodySide.values) {
          await pump(
            t,
            BodyMap(
              side: side,
              height: h,
              intensity: {for (final m in Muscle.values) m: m.index / 16},
              highlight: Muscle.chest,
            ),
          );
          expect(t.takeException(), isNull);
          expect(t.getSize(find.byType(BodyMap)).height, h);
        }
      }
    });

    testWidgets('highlight paints full primary, others use the ramp', (
      t,
    ) async {
      final p = await pump(
        t,
        const BodyMap(
          side: BodySide.front,
          intensity: {Muscle.biceps: 0.5},
          highlight: Muscle.chest,
        ),
      );
      final scheme = Theme.of(t.element(find.byType(BodyMap))).colorScheme;
      expect(p.colorFor(Muscle.chest), scheme.primary);
      expect(p.colorFor(Muscle.abdominals), scheme.outlineVariant);
      final mid = p.colorFor(Muscle.biceps);
      expect(mid, isNot(scheme.primary));
      expect(mid, isNot(scheme.outlineVariant));

      final plain = await pump(
        t,
        const BodyMap(side: BodySide.front, intensity: {Muscle.biceps: 0.5}),
      );
      expect(plain.colorFor(Muscle.chest), scheme.outlineVariant);
      expect(plain.colorFor(Muscle.biceps), mid);
    });

    testWidgets('ramp steps get stronger', (t) async {
      final p = await pump(
        t,
        BodyMap(
          side: BodySide.front,
          intensity: {for (final m in Muscle.values) m: 0},
        ),
      );
      final colors = [for (var s = 0; s <= 5; s++) p.stepColor(s)];
      expect(colors.toSet(), hasLength(6));
      final scheme = Theme.of(t.element(find.byType(BodyMap))).colorScheme;
      expect(colors.first, scheme.outlineVariant);
      expect(colors.last, scheme.primary);
    });

    test('group constructor highlights the whole group on its side', () {
      final back = BodyMap.group(MuscleGroup.back);
      expect(back.side, BodySide.back);
      expect(back.highlighted, {
        Muscle.lats,
        Muscle.middleBack,
        Muscle.lowerBack,
        Muscle.traps,
      });
      final hips = BodyMap.group(MuscleGroup.hips, height: 40);
      expect(hips.side, BodySide.front);
      expect(hips.highlighted, {Muscle.abductors, Muscle.adductors});
      expect(hips.height, 40);
    });

    test('every group is visible on its group side', () {
      for (final g in MuscleGroup.values) {
        final map = BodyMap.group(g);
        final shown = {for (final r in regionsFor(map.side)) r.muscle};
        expect(shown, containsAll(map.highlighted), reason: '$g');
      }
    });
  });
}
