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
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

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

Future<void> pumpWheelDrawing(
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
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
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
        home: const WheelDrawing(),
      ),
    ),
  );
}

WheelPainter painterOf(WidgetTester tester) =>
    tester.widget<CustomPaint>(wheelPaint()).painter! as WheelPainter;

void main() {
  testWidgets('ARCH-3: one provider, and no scope of its own', (tester) async {
    final observer = CountingObserver();
    await pumpWheelDrawing(tester, observer: observer);
    expect(
      observer.added.where(
        (p) =>
            p != wheelClockProvider &&
            p != wheelTimeZoneProvider &&
            p != wheelEphemerisProvider &&
            p != wheelRestoreProvider,
      ),
      [wheelStateProvider],
      reason: 'one state provider, plus the injected clock, zone, port and restore seam',
    );
    expect(find.byType(ProviderScope), findsOneWidget);
  });

  testWidgets('the state reaches the painter, and only the state', (
    tester,
  ) async {
    await pumpWheelDrawing(tester);
    final proportions = painterOf(tester).proportions;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(WheelDrawing)),
    );
    container.read(wheelStateProvider.notifier).setPointerLongitude(42);
    await tester.pump();
    final painter = painterOf(tester);
    expect(painter.state, WheelState(moment: testMoment, pointerLongitude: 42));
    expect(painter.proportions, proportions);
  });

  testWidgets(
    'above 1100 uses the desktop table, 1100 and narrower the compact',
    (tester) async {
      await pumpWheelDrawing(tester, size: const Size(1101, 1000));
      expect(painterOf(tester).proportions, WheelProportions.desktop);
      await pumpWheelDrawing(tester, size: const Size(1100, 1000));
      expect(painterOf(tester).proportions, WheelProportions.compact);
      // The drag surface hit-tests with the table that is drawn.
      expect(
        tester
            .widget<WheelDragSurface>(find.byType(WheelDragSurface))
            .proportions,
        WheelProportions.compact,
      );
    },
  );

  testWidgets('resizing across 1100 keeps the state and repaints', (
    tester,
  ) async {
    await pumpWheelDrawing(tester, size: const Size(1200, 1000));
    ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)))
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
    await pumpWheelDrawing(tester);
    final dark = painterOf(tester).surfaces.line;
    await pumpWheelDrawing(tester, brightness: Brightness.light);
    await tester.pumpAndSettle();
    expect(painterOf(tester).surfaces.line, isNot(dark));
  });

  group('the body markers (ZOD-WHL-014)', () {
    List<WheelLayer> layersOf(WidgetTester t) => painterOf(t).layers;

    BodyMarkersLayer markersOf(WidgetTester t) =>
        layersOf(t).whereType<BodyMarkersLayer>().single;

    testWidgets(
      'the layers are the three fixed ones, the chords, the markers, then the '
      'pointer last',
      (tester) async {
        await pumpWheelDrawing(tester);
        final layers = layersOf(tester);
        expect(layers.map((l) => l.runtimeType).toList(), [
          SignRingLayer,
          DegreeScaleLayer,
          InnerDiscLayer,
          AspectChordsLayer,
          BodyMarkersLayer,
          PointerLayer,
        ]);
      },
    );

    testWidgets('the markers are the port\'s positions at the moment', (
      tester,
    ) async {
      await pumpWheelDrawing(tester);
      final markers = markersOf(tester).markers;
      expect(markers, hasLength(Body.values.length));
      // FakePort: index·10 + days since 2026-01-01 (2026-11-09 is day 312).
      expect(markers.first.body, Body.sun);
      expect(markers.first.longitude, closeTo((312 + 10 / 24) % 360, 1e-9));
    });

    // Sun and Moon 2 degrees apart. At 11 degrees only that pair interacts; at
    // 16 the Sun also pushes Pluto.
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

    double sunMoonGap(WidgetTester t) {
      final markers = markersOf(t).markers;
      final sun = markers.firstWhere((m) => m.body == Body.sun);
      final moon = markers.firstWhere((m) => m.body == Body.moon);
      expect(sun.longitude, 100);
      expect(moon.longitude, 102);
      return (moon.displayLongitude - sun.displayLongitude).abs();
    }

    for (final (width, separation) in [
      (1400.0, 11),
      (1101.0, 11),
      (1100.0, 16),
      (800.0, 16),
      (390.0, 16),
    ]) {
      testWidgets('close bodies spread at $separation degrees at $width wide', (
        tester,
      ) async {
        await pumpWheelDrawing(
          tester,
          size: Size(width, 1000),
          port: FakePort(longitudes: closePair),
        );
        final gap = sunMoonGap(tester);
        expect(gap, greaterThanOrEqualTo(separation));
        // The desktop wheel must not take the compact spread.
        if (separation == 11) {
          expect(gap, lessThan(BodySpread.compactSeparation));
        }
      });
    }

    testWidgets('resizing across 1100 re-spreads without a new moment', (
      tester,
    ) async {
      await pumpWheelDrawing(tester, port: FakePort(longitudes: closePair));
      expect(sunMoonGap(tester), lessThan(16));
      tester.view.physicalSize = const Size(800, 1000);
      await tester.pump();
      expect(sunMoonGap(tester), greaterThanOrEqualTo(16));
      tester.view.physicalSize = const Size(1200, 1000);
      await tester.pump();
      expect(sunMoonGap(tester), lessThan(16));
    });

    testWidgets('the markers carry the port\'s motion', (tester) async {
      await pumpWheelDrawing(
        tester,
        port: FakePort(speeds: {Body.saturn: -0.1}),
      );
      expect(
        {for (final m in markersOf(tester).markers) m.body: m.motion},
        {
          for (final body in Body.values) body: BodyMotion.direct,
          Body.saturn: BodyMotion.retrograde,
          Body.node: BodyMotion.meanRetrograde,
        },
      );
    });

    testWidgets('a moment change gives new markers', (tester) async {
      await pumpWheelDrawing(tester);
      final before = markersOf(tester).markers;
      ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)))
          .read(wheelStateProvider.notifier)
          .setMoment(testMoment.add(const Duration(days: 1)));
      await tester.pump();
      expect(markersOf(tester).markers, isNot(before));
    });

    testWidgets('a pointer change keeps equal layers and asks the port '
        'nothing more', (tester) async {
      final port = FakePort();
      await pumpWheelDrawing(tester, port: port);
      final before = layersOf(tester);
      final calls = port.calls;
      ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)))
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
      await pumpWheelDrawing(tester, port: FakePort(failing: {Body.moon}));
      expect(find.text('No position for Moon'), findsOneWidget);
      expect(
        markersOf(tester).markers.map((m) => m.body),
        isNot(contains(Body.moon)),
      );
      expect(markersOf(tester).markers, hasLength(Body.values.length - 1));
    });

    testWidgets('the notice is in Hebrew in a Hebrew locale', (tester) async {
      await pumpWheelDrawing(
        tester,
        port: FakePort(failing: {Body.moon}),
        locale: const Locale('he'),
      );
      expect(find.textContaining('ירח'), findsOneWidget);
    });

    testWidgets('no notice when every position succeeded', (tester) async {
      await pumpWheelDrawing(tester);
      expect(find.textContaining('No position'), findsNothing);
    });
  });

  group('the aspect chords (ZOD-WHL-007)', () {
    AspectChordsLayer chordsOf(WidgetTester t) =>
        painterOf(t).layers.whereType<AspectChordsLayer>().single;

    // The chords that name exactly this pair: the screen computes all eleven
    // bodies and FakePort gives the ones it is not told a default, so the
    // other chords on the screen are ignored.
    List<AspectChord> pairOf(WidgetTester t, Body a, Body b) => [
      for (final c in chordsOf(t).chords)
        if (c.aspect.first == a && c.aspect.second == b) c,
    ];

    // (second body, longitude at the orb edge, kind) against the Sun at 0.
    final edges = [
      (Body.mars, 8.0, AspectKind.conjunction),
      (Body.venus, 64.0, AspectKind.sextile),
      (Body.saturn, 96.0, AspectKind.square),
      (Body.uranus, 126.0, AspectKind.trine),
      (Body.jupiter, 188.0, AspectKind.opposition),
    ];
    for (final (body, edge, kind) in edges) {
      testWidgets('${kind.name}: the chord is there at $edge and gone at '
          '${edge + 0.5}', (tester) async {
        await pumpWheelDrawing(
          tester,
          port: FakePort(longitudes: {Body.sun: 0, body: edge}),
        );
        expect(pairOf(tester, Body.sun, body).map((c) => c.aspect.kind), [
          kind,
        ]);
        await pumpWheelDrawing(
          tester,
          port: FakePort(longitudes: {Body.sun: 0, body: edge + 0.5}),
        );
        expect(pairOf(tester, Body.sun, body), isEmpty);
      });
    }

    testWidgets('a chord is at the true longitudes, not the displayed ones', (
      tester,
    ) async {
      await pumpWheelDrawing(
        tester,
        port: FakePort(longitudes: {Body.sun: 227.05, Body.moon: 228.69}),
      );
      final chord = pairOf(tester, Body.sun, Body.moon).single;
      expect(chord.firstLongitude, 227.05);
      expect(chord.secondLongitude, 228.69);
      final markers = painterOf(tester).layers
          .whereType<BodyMarkersLayer>()
          .single
          .markers;
      expect(
        markers.firstWhere((m) => m.body == Body.sun).displayLongitude,
        isNot(227.05),
        reason: 'the spread moved the disc, not the chord',
      );
    });

    testWidgets('no chord ever names the node', (tester) async {
      await pumpWheelDrawing(tester);
      expect(chordsOf(tester).chords, isNotEmpty);
      for (final c in chordsOf(tester).chords) {
        expect(c.aspect.first, isNot(Body.node));
        expect(c.aspect.second, isNot(Body.node));
      }
      await pumpWheelDrawing(
        tester,
        port: FakePort(longitudes: {Body.sun: 0, Body.node: 0}),
      );
      for (final c in chordsOf(tester).chords) {
        expect(c.aspect.first, isNot(Body.node));
        expect(c.aspect.second, isNot(Body.node));
      }
    });

    testWidgets('a failed body keeps its notice and has no chord', (
      tester,
    ) async {
      await pumpWheelDrawing(
        tester,
        port: FakePort(
          failing: {Body.mars},
          longitudes: {Body.sun: 0, Body.moon: 120},
        ),
      );
      expect(find.text('No position for Mars'), findsOneWidget);
      expect(pairOf(tester, Body.sun, Body.moon), hasLength(1));
      for (final c in chordsOf(tester).chords) {
        expect(c.aspect.first, isNot(Body.mars));
        expect(c.aspect.second, isNot(Body.mars));
      }
    });

    testWidgets('a pointer drag keeps the same chords layer', (tester) async {
      await pumpWheelDrawing(tester);
      final before = chordsOf(tester);
      ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)))
          .read(wheelStateProvider.notifier)
          .setPointerLongitude(42);
      await tester.pump();
      expect(identical(chordsOf(tester), before), isTrue);
    });

    testWidgets('a moment change gives new chords', (tester) async {
      await pumpWheelDrawing(tester);
      final before = chordsOf(tester);
      ProviderScope.containerOf(tester.element(find.byType(WheelDrawing)))
          .read(wheelStateProvider.notifier)
          .setMoment(testMoment.add(const Duration(days: 30)));
      await tester.pump();
      expect(chordsOf(tester), isNot(before));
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
        await pumpWheelDrawing(tester, size: size, brightness: brightness);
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
