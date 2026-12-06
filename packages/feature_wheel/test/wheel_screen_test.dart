import 'dart:io';
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/wheel_harness.dart';
import 'support/fake_port.dart';
import 'support/test_moment.dart';

final class CountingObserver extends ProviderObserver {
  final added = <Object>[];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    added.add(context.provider);
  }
}

Future<void> pumpWheelScreen(
  WidgetTester tester, {
  Size size = const Size(1200, 1000),
  Brightness brightness = Brightness.dark,
  CountingObserver? observer,
  FakePort? port,
  Locale locale = const Locale('en'),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(port ?? FakePort()),
      ],
      observers: [?observer],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: const WheelScreen(),
      ),
    ),
  );
}

WheelPainter painterOf(WidgetTester tester) =>
    tester.widget<CustomPaint>(wheelPaint()).painter! as WheelPainter;

void main() {
  testWidgets('ARCH-3: one provider, and no scope of its own', (tester) async {
    final observer = CountingObserver();
    await pumpWheelScreen(tester, observer: observer);
    expect(
      observer.added.where(
        (p) => p != wheelClockProvider && p != wheelEphemerisProvider,
      ),
      [wheelStateProvider],
      reason: 'one state provider, plus the injected clock and port',
    );
    expect(find.byType(ProviderScope), findsOneWidget);
  });

  testWidgets('the state reaches the painter, and only the state', (
    tester,
  ) async {
    await pumpWheelScreen(tester);
    final proportions = painterOf(tester).proportions;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WheelScreen)),
    );
    container.read(wheelStateProvider.notifier).setPointerLongitude(42);
    await tester.pump();
    final painter = painterOf(tester);
    expect(painter.state, WheelState(moment: testMoment, pointerLongitude: 42));
    expect(painter.proportions, proportions);
  });

  testWidgets('1100 and wider uses the desktop table, narrower the compact', (
    tester,
  ) async {
    await pumpWheelScreen(tester, size: const Size(1100, 1000));
    expect(painterOf(tester).proportions, WheelProportions.desktop);
    await pumpWheelScreen(tester, size: const Size(1099, 1000));
    expect(painterOf(tester).proportions, WheelProportions.compact);
  });

  testWidgets('resizing across 1100 keeps the state and repaints', (
    tester,
  ) async {
    await pumpWheelScreen(tester, size: const Size(1200, 1000));
    ProviderScope.containerOf(tester.element(find.byType(WheelScreen)))
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(42);
    await tester.pump();
    tester.view.physicalSize = const Size(800, 1000);
    await tester.pump();
    expect(painterOf(tester).proportions, WheelProportions.compact);
    expect(painterOf(tester).state.pointerLongitude, 42);
    // The compact band is at 240/300 of R, narrower than the desktop 250/300.
    expect(
      tester.renderObject<RenderBox>(wheelPaint()),
      paints..something((method, args) {
        if (method != #drawCircle) return false;
        final r = tester.getSize(wheelPaint());
        final radius = (r.width / (2 * 322 / 300)) < (r.height / (656 / 300))
            ? r.width / (2 * 322 / 300)
            : r.height / (656 / 300);
        return ((args[1] as double) - radius * 240 / 300).abs() < 1e-6;
      }),
    );
  });

  testWidgets('switching dark to light repaints with the light colours', (
    tester,
  ) async {
    await pumpWheelScreen(tester);
    final dark = painterOf(tester).surfaces.line;
    await pumpWheelScreen(tester, brightness: Brightness.light);
    await tester.pumpAndSettle();
    expect(painterOf(tester).surfaces.line, isNot(dark));
  });

  group('the body markers (ZOD-WHL-014)', () {
    List<WheelLayer> layersOf(WidgetTester t) => painterOf(t).layers;

    BodyMarkersLayer markersOf(WidgetTester t) =>
        layersOf(t).whereType<BodyMarkersLayer>().single;

    testWidgets('the layers are the three fixed ones, the markers, then the '
        'pointer last', (tester) async {
      await pumpWheelScreen(tester);
      final layers = layersOf(tester);
      expect(layers.map((l) => l.runtimeType).toList(), [
        SignRingLayer,
        DegreeScaleLayer,
        InnerDiscLayer,
        BodyMarkersLayer,
        PointerLayer,
      ]);
    });

    testWidgets('the markers are the port\'s positions at the moment', (
      tester,
    ) async {
      await pumpWheelScreen(tester);
      final markers = markersOf(tester).markers;
      expect(markers, hasLength(Body.values.length));
      // FakePort: index·10 + days since 2026-01-01 (2026-11-09 is day 312).
      expect(markers.first.body, Body.sun);
      expect(markers.first.longitude, closeTo((312 + 10 / 24) % 360, 1e-9));
    });

    // Sun and Moon 2 degrees apart, every other body at least 30 degrees from
    // them and from each other, so only that pair interacts.
    const closePair = {
      Body.sun: 100.0,
      Body.moon: 102.0,
      Body.mercury: 160.0,
      Body.venus: 200.0,
      Body.mars: 240.0,
      Body.jupiter: 280.0,
      Body.saturn: 320.0,
      Body.uranus: 20.0,
      Body.neptune: 50.0,
      Body.pluto: 80.0,
      Body.node: 130.0,
    };

    for (final (name, width) in [
      ('desktop', 1400.0),
      ('tablet', 800.0),
      ('phone', 390.0),
    ]) {
      testWidgets('close bodies spread at 11 degrees on the $name wheel '
          '(ZOD-WHL-005, D6: not 16)', (tester) async {
        await pumpWheelScreen(
          tester,
          size: Size(width, 1000),
          port: FakePort(longitudes: closePair),
        );
        final markers = markersOf(tester).markers;
        final sun = markers.firstWhere((m) => m.body == Body.sun);
        final moon = markers.firstWhere((m) => m.body == Body.moon);
        expect(sun.longitude, 100);
        expect(moon.longitude, 102);
        final gap = (moon.displayLongitude - sun.displayLongitude).abs();
        expect(gap, greaterThanOrEqualTo(BodySpread.desktopSeparation));
        expect(gap, lessThan(BodySpread.compactSeparation));
      });
    }

    testWidgets('a moment change gives new markers', (tester) async {
      await pumpWheelScreen(tester);
      final before = markersOf(tester).markers;
      ProviderScope.containerOf(tester.element(find.byType(WheelScreen)))
          .read(wheelStateProvider.notifier)
          .setMoment(testMoment.add(const Duration(days: 1)));
      await tester.pump();
      expect(markersOf(tester).markers, isNot(before));
    });

    testWidgets('a pointer change keeps equal layers and asks the port '
        'nothing more', (tester) async {
      final port = FakePort();
      await pumpWheelScreen(tester, port: port);
      final before = layersOf(tester);
      final calls = port.calls;
      ProviderScope.containerOf(tester.element(find.byType(WheelScreen)))
          .read(wheelStateProvider.notifier)
          .setPointerLongitude(42);
      await tester.pump();
      final after = layersOf(tester);
      expect(listEquals(after, before), isTrue);
      expect(port.calls, calls);
      for (var i = 0; i < 3; i++) {
        expect(identical(after[i], before[i]), isTrue, reason: 'const layer');
      }
    });

    testWidgets('a failed body shows a notice naming it, and the rest are '
        'still drawn', (tester) async {
      await pumpWheelScreen(tester, port: FakePort(failing: {Body.moon}));
      expect(find.text('No position for Moon'), findsOneWidget);
      expect(
        markersOf(tester).markers.map((m) => m.body),
        isNot(contains(Body.moon)),
      );
      expect(markersOf(tester).markers, hasLength(Body.values.length - 1));
    });

    testWidgets('the notice is in Hebrew in a Hebrew locale', (tester) async {
      await pumpWheelScreen(
        tester,
        port: FakePort(failing: {Body.moon}),
        locale: const Locale('he'),
      );
      expect(find.textContaining('ירח'), findsOneWidget);
    });

    testWidgets('no notice when every position succeeded', (tester) async {
      await pumpWheelScreen(tester);
      expect(find.textContaining('No position'), findsNothing);
    });
  });

  // A visual check, not an assertion: set WHEEL_PNG_DIR to write the grids.
  final dir = Platform.environment['WHEEL_PNG_DIR'];
  for (final (name, size) in [
    ('desktop', const Size(1200, 1000)),
    ('compact', const Size(700, 760)),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets('render check: $name ${brightness.name}', skip: dir == null, (
        tester,
      ) async {
        await pumpWheelScreen(tester, size: size, brightness: brightness);
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find
                .descendant(
                  of: find.byType(WheelCanvas),
                  matching: find.byType(RepaintBoundary),
                )
                .first,
          );
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/wheel_grid_${name}_${brightness.name}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
