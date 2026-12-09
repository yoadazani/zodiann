import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSize;

import 'support/drag_harness.dart';

final class _Observer extends ProviderObserver {
  int updates = 0;
  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) => updates++;
}

void main() {
  reviewFixes();
  // Angles are counter-clockwise from 3 o'clock; 90 is 12 o'clock.
  testWidgets('a quarter turn counter-clockwise lowers the longitude by 90, '
      'and the readout follows during the drag', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    final before = readoutText(tester);
    final g = drawnGeometry(tester);
    final gesture = await dragThrough(tester, g, 90, [
      105,
      120,
      135,
    ], release: false);
    expect(pointerLongitude(tester), closeTo(100 - 45, 1e-6));
    expect(readoutText(tester), isNot(before)); // before release
    await gesture.moveTo(pointAt(g, 150, 0.6));
    await gesture.moveTo(pointAt(g, 165, 0.6));
    await gesture.moveTo(pointAt(g, 180, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(10, 1e-6));
    await gesture.up();
  });

  testWidgets('a clockwise move raises the longitude', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    await dragThrough(tester, drawnGeometry(tester), 90, [75, 60, 45]);
    expect(pointerLongitude(tester), closeTo(145, 1e-6));
  });

  testWidgets('the state changes once per move, not only on release', (
    tester,
  ) async {
    final observer = _Observer();
    await pumpDragWheel(tester, observers: [observer]);
    final g = drawnGeometry(tester);
    final start = observer.updates;
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    for (var i = 1; i <= 4; i++) {
      await gesture.moveTo(pointAt(g, 90 + 15.0 * i, 0.6));
      await tester.pump();
      expect(observer.updates - start, i);
    }
    await gesture.up();
  });

  testWidgets('a drag across 0 degrees does not jump', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 5);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 100, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(355, 1e-6));
    await gesture.moveTo(pointAt(g, 110, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(345, 1e-6));
    await gesture.up();
  });

  testWidgets('only the pointer longitude changes', (tester) async {
    await pumpDragWheel(tester);
    final before = wheelState(tester);
    await dragThrough(tester, drawnGeometry(tester), 90, [120, 150]);
    final after = wheelState(tester);
    expect(after.dragMode, before.dragMode);
    expect(after.moment, before.moment, reason: 'time does not change');
    expect(after.pointerLongitude, isNot(before.pointerLongitude));
  });

  // ZOD-WHL-019: a finger on the wheel takes it out of a snap's hands.
  for (final c in [('on the wheel', 0.6), ('in the dead zone', 0.0)]) {
    testWidgets('a finger landing ${c.$1} stops a snap', (tester) async {
      await pumpDragWheel(tester);
      containerOf(tester)
          .read(wheelStateProvider.notifier)
          .snapTo(100, animate: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 0, c.$2));
      await tester.pump();
      final mid = pointerLongitude(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(pointerLongitude(tester), mid);
      expect(mid, inExclusiveRange(0, 100));
      await gesture.up();
    });
  }

  testWidgets('a finger beside the wheel leaves a snap running', (
    tester,
  ) async {
    await pumpDragWheel(tester);
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .snapTo(100, animate: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final g = drawnGeometry(tester);
    final outside =
        (g.proportions.signBandOuter * g.radius +
            ZodiannSize.wheelDragSlop +
            6) /
        g.radius;
    final point = pointAt(g, 90, outside);
    // On the canvas, so the touch does reach the surface.
    expect(tester.getRect(find.byType(WheelCanvas)).contains(point), isTrue);
    final gesture = await tester.startGesture(point);
    await tester.pump(const Duration(milliseconds: 500));
    expect(pointerLongitude(tester), 100);
    await gesture.up();
  });

  testWidgets('change-date mode does not turn the wheel', (tester) async {
    await pumpDragWheel(tester);
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .setDragMode(WheelDragMode.changeDate);
    await tester.pump();
    await dragThrough(tester, drawnGeometry(tester), 90, [120, 150]);
    expect(pointerLongitude(tester), 0);
  });

  testWidgets('a touch outside the start radius does nothing; a drag that '
      'started inside keeps turning outside it', (tester) async {
    await pumpDragWheel(tester);
    final g = drawnGeometry(tester);
    final edge = g.proportions.signBandOuter;
    final outside =
        (edge * g.radius + ZodiannSize.wheelDragSlop + 6) / g.radius;
    await dragThrough(tester, g, 90, [120, 150], fraction: outside);
    expect(pointerLongitude(tester), 0);

    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 120, 0.6));
    await gesture.moveTo(pointAt(g, 150, outside + 0.3));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(-60 + 360, 1e-6));
    await gesture.up();
  });

  testWidgets('a touch just inside the start radius starts a drag; just '
      'outside does not, even if the move ends inside', (tester) async {
    await pumpDragWheel(tester);
    final g = drawnGeometry(tester);
    final limit =
        g.proportions.signBandOuter * g.radius + ZodiannSize.wheelDragSlop;
    final inside = (limit - 1) / g.radius;
    final outside = (limit + 1) / g.radius;

    final out = await tester.startGesture(pointAt(g, 90, outside));
    await out.moveTo(pointAt(g, 90, 0.6));
    await out.moveTo(pointAt(g, 130, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), 0);
    await out.up();

    final inn = await tester.startGesture(pointAt(g, 90, inside));
    await inn.moveTo(pointAt(g, 90, 0.6));
    await inn.moveTo(pointAt(g, 130, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), isNot(0));
    await inn.up();
  });

  testWidgets('dead zone: nothing changes inside it; the far-side exit turns '
      'the wheel by the stated amount; nothing is NaN or out of range', (
    tester,
  ) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 90, 0.3));
    await tester.pump();
    await gesture.moveTo(pointAt(g, 90, 0.02)); // inside the dead zone
    await tester.pump();
    final inside = pointerLongitude(tester);
    expect(inside, closeTo(100, 1e-6));
    await gesture.moveTo(g.center); // exactly the centre
    await tester.pump();
    expect(pointerLongitude(tester), inside);
    await gesture.moveTo(pointAt(g, 270, 0.3)); // far side
    await tester.pump();
    final l = pointerLongitude(tester);
    expect(l.isNaN, isFalse);
    expect(l, inInclusiveRange(0, 359.999999));
    expect(l, closeTo((100 + 90 - 270) % 360, 1e-6));
    await gesture.up();
  });

  testWidgets('a touch-down at the exact centre anchors at the first point '
      'outside the dead zone, with no jump', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(g.center);
    await gesture.moveTo(pointAt(g, 45, 0.5));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(100, 1e-6));
    await gesture.moveTo(pointAt(g, 75, 0.5));
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(70, 1e-6));
    await gesture.up();
  });

  for (final c in [
    ('desktop', const Size(1200, 1000), WheelProportions.desktop),
    ('compact', const Size(390, 900), WheelProportions.compact),
  ]) {
    testWidgets('the surface agrees with the painter: ${c.$1}', (tester) async {
      await pumpDragWheel(
        tester,
        size: c.$2,
        boxSize: Size(c.$2.width - 40, 700),
        wrap: (s) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 13, 20, 0),
          child: SizedBox(width: c.$2.width - 40, height: 700, child: s),
        ),
      );
      final g = drawnGeometry(tester, proportions: c.$3);
      expect(g.radius, greaterThan(100));
      await setPointer(tester, 0);
      // A finger held on the marker of longitude 40 follows it: the angle of
      // the grab point is the geometry's own angle of that longitude.
      final start = g.offsetOf(40, 0.7, pointerLongitude: 0);
      final gesture = await tester.startGesture(start);
      final end = g.offsetOf(40, 0.7, pointerLongitude: 25);
      await gesture.moveTo(end);
      await tester.pump();
      expect(pointerLongitude(tester), closeTo(25, 1e-6));
      await gesture.up();
    });
  }

  testWidgets('a parent with one unbounded axis', (tester) async {
    await pumpDragWheel(
      tester,
      wrap: (s) => SizedBox(width: 600, child: SingleChildScrollView(child: s)),
    );
    final g = drawnGeometry(tester);
    expect(g.radius, greaterThan(100));
    await dragThrough(tester, g, 90, [120, 150]);
    expect(pointerLongitude(tester), closeTo(-60 + 360, 1e-6));
  });

  testWidgets('Hebrew turns the wheel the same way', (tester) async {
    await pumpDragWheel(tester, locale: const Locale('he'));
    await setPointer(tester, 100);
    await dragThrough(tester, drawnGeometry(tester), 90, [120, 150]);
    expect(pointerLongitude(tester), closeTo(40, 1e-6));
  });
}

// Review fixes (whole-branch review, I1, I2, M2, M3).
final class _CountingLayer implements WheelLayer {
  int paints = 0;
  @override
  void paint(WheelPaintContext context) => paints++;
}

void reviewFixes() {
  testWidgets('a vertical scroll parent does not take a drag that started on '
      'the wheel (small vertical steps at 3 o\'clock)', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await pumpDragWheel(
      tester,
      size: const Size(700, 900),
      wrap: (s) => SizedBox(
        width: 700,
        height: 600,
        child: SingleChildScrollView(
          controller: controller,
          child: Column(
            children: [
              SizedBox(width: 700, height: 560, child: s),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    final g = drawnGeometry(tester);
    await setPointer(tester, 100);
    final gesture = await tester.startGesture(pointAt(g, 0, 0.6));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -8));
      await tester.pump();
    }
    await gesture.up();
    expect(controller.offset, 0);
    expect(pointerLongitude(tester), isNot(100));
  });

  testWidgets('a second finger does not move the wheel', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    final g = drawnGeometry(tester);
    final first = await tester.startGesture(pointAt(g, 90, 0.6), pointer: 1);
    await first.moveTo(pointAt(g, 120, 0.6));
    await tester.pump();
    final held = pointerLongitude(tester);
    final second = await tester.startGesture(pointAt(g, 200, 0.6), pointer: 2);
    await second.moveTo(pointAt(g, 230, 0.6));
    await tester.pump();
    expect(pointerLongitude(tester), held);
    await second.up();
    await first.up();
  });

  testWidgets('the dead zone is skipped at any angle', (tester) async {
    await pumpDragWheel(tester);
    await setPointer(tester, 100);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 90, 0.3));
    await tester.pump();
    await gesture.moveTo(pointAt(g, 200, 0.02)); // inside, another angle
    await tester.pump();
    expect(pointerLongitude(tester), closeTo(100, 1e-6));
    await gesture.up();
  });

  testWidgets('one paint of the wheel per move', (tester) async {
    final layer = _CountingLayer();
    await pumpDragWheel(
      tester,
      screen: Consumer(
        builder: (context, ref, _) {
          const proportions = WheelProportions.desktop;
          return WheelDragSurface(
            proportions: proportions,
            child: WheelCanvas(
              proportions: proportions,
              state: ref.watch(wheelStateProvider),
              layers: [layer],
            ),
          );
        },
      ),
    );
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await tester.pump();
    final before = layer.paints;
    for (var i = 1; i <= 3; i++) {
      await gesture.moveTo(pointAt(g, 90 + 20.0 * i, 0.6));
      await tester.pump();
      expect(layer.paints - before, i);
    }
    await gesture.up();
  });

  testWidgets('a consumer that selects only the mode does not rebuild during '
      'a drag', (tester) async {
    var builds = 0;
    await pumpDragWheel(
      tester,
      wrap: (s) => Column(
        children: [
          Consumer(
            builder: (context, ref, _) {
              ref.watch(wheelStateProvider.select((s) => s.dragMode));
              builds++;
              return const SizedBox(height: 1);
            },
          ),
          SizedBox(width: 700, height: 720, child: s),
        ],
      ),
    );
    final g = drawnGeometry(tester);
    final before = builds;
    await dragThrough(tester, g, 90, [110, 130, 150]);
    expect(builds, before);
  });
}
