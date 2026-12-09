// ZOD-WHL-012: the dashed `focus` ring outside the rim (WH-10, MASTER §7.2).
import 'dart:math' as math;

import 'package:feature_wheel/feature_wheel.dart';
import 'package:feature_wheel/src/canvas/wheel_focus_ring.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannStates, ZodiannSurfaces, ZodiannTheme;

import '../support/drag_harness.dart';

void main() {
  group('geometry', () {
    for (final entry in {
      'desktop': WheelProportions.desktop,
      'compact': WheelProportions.compact,
    }.entries) {
      for (final box in [const Size(700, 720), const Size(120, 124)]) {
        test(
          '${entry.key} ring in $box: dashed, outside the rim, in the box',
          () {
            final g = WheelGeometry.fit(box, entry.value);
            final ring = WheelFocusRingPainter.ringFor(g);
            final rim = g.ringRadius(entry.value.signBandOuter);
            expect(
              ring.radius,
              rim +
                  ZodiannStates.focusRingGap +
                  ZodiannStates.focusRingWidth / 2,
            );
            final circumference = 2 * math.pi * ring.radius;
            expect(
              ring.dashes.length,
              (circumference / WheelFocusRingPainter.pattern).round(),
            );
            expect(ring.dashes.length, greaterThan(1));
            // The outer edge of the stroke, at 12, 3, 6 and 9 o'clock.
            final outer = ring.radius + ZodiannStates.focusRingWidth / 2;
            for (final p in [
              g.center + Offset(0, -outer),
              g.center + Offset(outer, 0),
              g.center + Offset(0, outer),
              g.center + Offset(-outer, 0),
            ]) {
              expect(Offset.zero & box, _contains(p), reason: '$p');
            }
          },
        );
      }
    }

    test('a zero-radius geometry draws nothing', () {
      final g = WheelGeometry.fit(Size.zero, WheelProportions.desktop);
      expect(WheelFocusRingPainter.ringFor(g).dashes, isEmpty);
    });
  });

  group('painting', () {
    for (final theme in [ZodiannTheme.porcelain, ZodiannTheme.graphite]) {
      testWidgets('arcs in the theme focus colour, 2 px wide', (tester) async {
        late Color focus;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Theme(
              data: theme,
              child: Builder(
                builder: (context) {
                  focus = theme.extension<ZodiannSurfaces>()!.focus;
                  return const SizedBox(
                    width: 700,
                    height: 720,
                    child: WheelFocusRing(
                      proportions: WheelProportions.desktop,
                    ),
                  );
                },
              ),
            ),
          ),
        );
        final box = tester.renderObject<RenderBox>(find.byType(WheelFocusRing));
        expect(
          box,
          paints..arc(color: focus, strokeWidth: ZodiannStates.focusRingWidth),
        );
      });
    }

    test('repaints only for new inputs', () {
      const a = WheelFocusRingPainter(
        proportions: WheelProportions.desktop,
        color: Color(0xFFFFFFFF),
      );
      const same = WheelFocusRingPainter(
        proportions: WheelProportions.desktop,
        color: Color(0xFFFFFFFF),
      );
      const other = WheelFocusRingPainter(
        proportions: WheelProportions.compact,
        color: Color(0xFFFFFFFF),
      );
      expect(a.shouldRepaint(same), isFalse);
      expect(a.shouldRepaint(other), isTrue);
    });
  });

  group('on the wheel screen', () {
    Future<void> pumpScreen(WidgetTester tester) async {
      await pumpDragWheel(tester);
    }

    testWidgets('absent before focus, present after Tab, absent after blur', (
      tester,
    ) async {
      await pumpScreen(tester);
      expect(find.byType(WheelFocusRing), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.byType(WheelFocusRing), findsOneWidget);
      final n = FocusManager.instance.primaryFocus!;
      n.unfocus();
      await tester.pump();
      await tester.pump();
      expect(find.byType(WheelFocusRing), findsNothing);
    });

    testWidgets('hidden when the focus came by touch', (tester) async {
      await pumpScreen(tester);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      tester
          .widget<Focus>(find.byKey(const Key('wheel-focus')))
          .focusNode!
          .requestFocus();
      await tester.pump();
      expect(find.byType(WheelFocusRing), findsNothing);
    });

    testWidgets('does not change the canvas box or catch a drag', (
      tester,
    ) async {
      await pumpScreen(tester);
      final before = tester.getSize(find.byType(WheelCanvas));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.getSize(find.byType(WheelCanvas)), before);
      final g = drawnGeometry(tester);
      final start = pointerLongitude(tester);
      final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
      await gesture.moveTo(pointAt(g, 100, 0.6));
      await gesture.up();
      await tester.pump();
      expect(pointerLongitude(tester), isNot(start));
    });
  });
}

Matcher _contains(Offset p) => _RectContains(p);

final class _RectContains extends Matcher {
  const _RectContains(this.p);
  final Offset p;
  @override
  bool matches(Object? item, Map<dynamic, dynamic> matchState) =>
      item is Rect && item.inflate(0.001).contains(p);
  @override
  Description describe(Description d) => d.add('a rect containing $p');
}
