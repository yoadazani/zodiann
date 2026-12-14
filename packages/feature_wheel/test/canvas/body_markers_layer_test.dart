import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart' show Body, BodyMotion;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Locale, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Brightness, ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/wheel_capture.dart';
import '../support/wheel_harness.dart';
import '../support/test_moment.dart';

const _desktop = WheelProportions.desktop;
const _compact = WheelProportions.compact;

// kit.js BODIES (169-181), in Body order, and the whole degree each shows.
const _kit = <Body, double>{
  Body.sun: 227.05,
  Body.moon: 228.69,
  Body.mercury: 216.20,
  Body.venus: 202.80,
  Body.mars: 138.45,
  Body.jupiter: 143.60,
  Body.saturn: 3.74,
  Body.uranus: 61.97,
  Body.neptune: 359.69,
  Body.pluto: 302.87,
  Body.node: 326.32,
};
const _degrees = [17, 18, 6, 22, 18, 23, 3, 1, 29, 2, 26];

// MASTER §2.3 body colours, typed here, never read from the tokens.
const _colors = {
  Brightness.dark: [
    0xF5C042, 0xD4D8E0, 0x8EC5E8, 0xF0A3C0, 0xF2555A, 0xF29E5C, //
    0xC9B37E, 0x4FD1C5, 0x7B93FF, 0xB48CF2, 0x9CA1AB,
  ],
  Brightness.light: [
    0xB98500, 0x646A74, 0x2B7DB0, 0xC2457A, 0xDC3545, 0xC4621A, //
    0x7D6A33, 0x0E8C82, 0x3D5AE0, 0x7A45C9, 0x646A74,
  ],
};

// The kit's sizes in its own units (R = 300), per table (kit.js wheelSVG).
typedef _Units = ({
  double from,
  double to,
  double disc,
  double discR,
  double glyph,
  double label,
  double labelSize,
  double dot,
  double dotR,
});
const _Units _desktopUnits = (
  from: 249,
  to: 207,
  disc: 192,
  discR: 14,
  glyph: 17,
  label: 164,
  labelSize: 11.5,
  dot: 136,
  dotR: 3.2,
);
const _Units _compactUnits = (
  from: 239,
  to: 202,
  disc: 180,
  discR: 21,
  glyph: 27,
  label: 140,
  labelSize: 19,
  dot: 112,
  dotR: 4.5,
);

const _centre = Offset(322, 334);
const _box = Size(644, 656);

/// The kit's point: angle = 90 + lon - pointer, (r cos, -r sin).
Offset _at(double longitude, double units, [double pointer = 0]) {
  final a = (90 + longitude - pointer) * math.pi / 180;
  return _centre + Offset(math.cos(a), -math.sin(a)) * units;
}

List<BodyMarker> _fixture() => [
  for (final MapEntry(:key, :value) in _kit.entries) BodyMarker(key, value),
];

typedef _Call = ({Symbol name, List<dynamic> args});
typedef _Text = ({double fontHeight, double baseline, Offset centre});

final class _Recording extends TestRecordingCanvas {
  final texts = <_Text>[];

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    texts.add((
      fontHeight: paragraph.height,
      baseline: paragraph.alphabeticBaseline,
      centre: offset + Offset(paragraph.longestLine / 2, paragraph.height / 2),
    ));
    super.drawParagraph(paragraph, offset);
  }

  List<_Call> get calls => [
    for (final r in invocations)
      (name: r.invocation.memberName, args: r.invocation.positionalArguments),
  ];

  List<_Call> get draws => [
    for (final c in calls)
      if (const {#drawLine, #drawCircle, #drawParagraph}.contains(c.name)) c,
  ];
}

WheelPaintContext _context(
  ui.Canvas canvas,
  WheelGeometry geometry,
  ThemeData theme, [
  double pointer = 0,
]) => WheelPaintContext(
  canvas: canvas,
  geometry: geometry,
  state: WheelState(moment: testMoment, pointerLongitude: pointer),
  surfaces: theme.extension<ZodiannSurfaces>()!,
  zodiac: theme.extension<ZodiacColors>()!,
  bodyColors: theme.extension<BodyColors>()!,
  aspectColors: theme.extension<AspectColors>()!,
  glyphStyle: theme.extension<ZodiannTextStyles>()!.glyph,
  labelStyle: theme.extension<ZodiannTextStyles>()!.micro,
  textDirection: TextDirection.ltr,
  text: WheelTextCache(),
);

_Recording _paint(
  List<BodyMarker> markers, {
  WheelProportions proportions = _desktop,
  Size box = _box,
  double pointer = 0,
  ThemeData? theme,
}) {
  final canvas = _Recording();
  BodyMarkersLayer(markers).paint(
    _context(
      canvas,
      WheelGeometry.fit(box, proportions),
      theme ?? ZodiannTheme.graphite,
      pointer,
    ),
  );
  return canvas;
}

void _near(Offset actual, Offset expected, String reason, [double by = 1e-6]) {
  expect((actual - expected).distance, lessThanOrEqualTo(by), reason: reason);
}

/// Checks the six draws of one marker, from [calls] at [at].
void _expectMarker(
  _Recording canvas,
  int index,
  BodyMarker marker, {
  required _Units u,
  required ThemeData theme,
  required Color color,
  double pointer = 0,
}) {
  final d = canvas.draws.sublist(index * 6, index * 6 + 6);
  final why = '${marker.body.name}: ';
  expect(
    [for (final c in d) c.name],
    [
      #drawLine,
      #drawCircle,
      #drawCircle,
      #drawParagraph,
      #drawParagraph,
      #drawCircle,
    ],
    reason: '$why connector, disc, outline, glyph, label, dot',
  );
  final shown = marker.displayLongitude;

  final line = d[0].args;
  _near(
    line[0] as Offset,
    _at(marker.longitude, u.from, pointer),
    '$why start',
  );
  _near(line[1] as Offset, _at(shown, u.to, pointer), '$why end');
  final linePaint = line[2] as Paint;
  expect(linePaint.strokeWidth, closeTo(1, 1e-6), reason: why);
  expect(
    linePaint.color.toARGB32(),
    color.withValues(alpha: 0.75).toARGB32(),
    reason: '$why connector colour',
  );

  final surfaces = theme.extension<ZodiannSurfaces>()!;
  for (final (call, style, paintColor) in [
    (d[1], PaintingStyle.fill, surfaces.surface),
    (d[2], PaintingStyle.stroke, color),
  ]) {
    _near(call.args[0] as Offset, _at(shown, u.disc, pointer), '$why disc');
    expect(call.args[1], closeTo(u.discR, 1e-9), reason: why);
    final paint = call.args[2] as Paint;
    expect(paint.style, style, reason: why);
    expect(paint.color.toARGB32(), paintColor.toARGB32(), reason: why);
    if (style == PaintingStyle.stroke) {
      expect(paint.strokeWidth, closeTo(1.2, 1e-6), reason: why);
    }
  }

  final glyph = canvas.texts[index * 2];
  _near(
    glyph.centre,
    _at(shown, u.disc, pointer) +
        Offset(0, -0.5 + BodyMarkersLayer.glyphCentringFactor * u.glyph),
    '$why glyph',
    0.6,
  );
  expect(glyph.fontHeight, closeTo(u.glyph, 1), reason: '$why glyph size');
  _near(
    canvas.texts[index * 2 + 1].centre,
    _at(shown, u.label, pointer) +
        Offset(0, BodyMarkersLayer.labelCentringFactor * u.labelSize),
    '$why label',
    0.6,
  );

  final dot = d[5].args;
  _near(
    dot[0] as Offset,
    _at(marker.longitude, u.dot, pointer),
    '$why dot at the true longitude',
  );
  expect(dot[1], closeTo(u.dotR, 1e-9), reason: why);
  final dotPaint = dot[2] as Paint;
  expect(dotPaint.style, PaintingStyle.fill, reason: why);
  expect(dotPaint.color.toARGB32(), color.toARGB32(), reason: why);
}

Color _rgb(int rgb) => Color(0xFF000000 | rgb);

void main() {
  group('geometry and paint', () {
    for (final (name, table, units) in [
      ('desktop', _desktop, _desktopUnits),
      ('compact', _compact, _compactUnits),
    ]) {
      for (final (brightness, theme) in [
        (Brightness.dark, ZodiannTheme.graphite),
        (Brightness.light, ZodiannTheme.porcelain),
      ]) {
        test('$name ${brightness.name}: draws connector, disc, glyph, label '
            'and dot for all 11 bodies, in Body order', () {
          final markers = _fixture();
          final canvas = _paint(markers, proportions: table, theme: theme);
          expect(canvas.draws, hasLength(11 * 6));
          for (var i = 0; i < 11; i++) {
            _expectMarker(
              canvas,
              i,
              markers[i],
              u: units,
              theme: theme,
              color: _rgb(_colors[brightness]![i]),
            );
          }
        });
      }
    }

    test('a displaced marker moves disc, glyph, label and connector end, not '
        'the connector start or dot', () {
      final marker = BodyMarker(Body.sun, 227.05, displayLongitude: 240);
      expect(marker.longitude, 227.05);
      expect(marker.displayLongitude, 240);
      _expectMarker(
        _paint([marker]),
        0,
        marker,
        u: _desktopUnits,
        theme: ZodiannTheme.graphite,
        color: _rgb(0xF5C042),
      );
    });

    test('the 0° wrap: true 359.69 shown at 1.2', () {
      final marker = BodyMarker(Body.neptune, 359.69, displayLongitude: 1.2);
      _expectMarker(
        _paint([marker]),
        0,
        marker,
        u: _desktopUnits,
        theme: ZodiannTheme.graphite,
        color: _rgb(0x7B93FF),
      );
    });

    for (final pointer in [123.4, 359.9]) {
      test('rotates with the pointer $pointer and keeps text upright', () {
        final markers = _fixture();
        final canvas = _paint(markers, pointer: pointer);
        for (var i = 0; i < 11; i++) {
          _expectMarker(
            canvas,
            i,
            markers[i],
            u: _desktopUnits,
            theme: ZodiannTheme.graphite,
            color: _rgb(_colors[Brightness.dark]![i]),
            pointer: pointer,
          );
        }
        expect(
          canvas.calls.map((c) => c.name),
          isNot(anyOf(contains(#rotate), contains(#transform))),
        );
      });
    }

    test('an empty list paints nothing', () {
      expect(_paint(const []).draws, isEmpty);
    });

    test('a tiny radius paints finite offsets', () {
      final canvas = _paint(_fixture(), box: const Size(644 / 300, 656 / 300));
      expect(canvas.draws, hasLength(11 * 6));
      for (final call in canvas.draws) {
        for (final arg in call.args.whereType<Offset>()) {
          expect(arg.isFinite, isTrue, reason: '$call');
        }
      }
    });
  });

  group('the markers value', () {
    test('longitudes are normalized and the display one defaults to true', () {
      final marker = BodyMarker(Body.sun, -0.5);
      expect(marker.longitude, 359.5);
      expect(marker.displayLongitude, 359.5);
      expect(
        BodyMarker(Body.sun, 361, displayLongitude: -1).displayLongitude,
        359,
      );
    });

    test('a NaN or infinite longitude throws at construction', () {
      for (final bad in [double.nan, double.infinity]) {
        expect(() => BodyMarker(Body.sun, bad), throwsArgumentError);
        expect(
          () => BodyMarker(Body.sun, 1, displayLongitude: bad),
          throwsArgumentError,
        );
      }
    });

    test('the same body twice throws at construction', () {
      expect(
        () => BodyMarkersLayer([
          BodyMarker(Body.sun, 1),
          BodyMarker(Body.sun, 2),
        ]),
        throwsArgumentError,
      );
    });

    test('markers are copied, sorted by Body and unmodifiable', () {
      final source = _fixture().reversed.toList();
      final layer = BodyMarkersLayer(source);
      final inOrder = BodyMarkersLayer(_fixture());
      expect([for (final m in layer.markers) m.body], Body.values);
      expect(layer, inOrder);
      expect(layer.hashCode, inOrder.hashCode);
      source.clear();
      expect(layer.markers, hasLength(11));
      expect(
        () => layer.markers.add(BodyMarker(Body.sun, 1)),
        throwsUnsupportedError,
      );
      final canvas = _paint(_fixture().reversed.toList());
      _near(
        canvas.draws[5].args[0] as Offset,
        _at(_kit[Body.sun]!, 136),
        'the Sun is drawn first',
      );
    });

    test('one longitude, display longitude or body makes layers unequal', () {
      final base = BodyMarkersLayer([BodyMarker(Body.sun, 10)]);
      for (final other in [
        BodyMarkersLayer([BodyMarker(Body.sun, 11, displayLongitude: 10)]),
        BodyMarkersLayer([BodyMarker(Body.sun, 10, displayLongitude: 11)]),
        BodyMarkersLayer([BodyMarker(Body.moon, 10)]),
        BodyMarkersLayer(const []),
      ]) {
        expect(other == base, isFalse, reason: '${other.markers}');
      }
    });

    test('the motion defaults to direct and makes layers unequal', () {
      expect(BodyMarker(Body.sun, 1).motion, BodyMotion.direct);
      expect(
        BodyMarkersLayer([
          BodyMarker(Body.mars, 10, motion: BodyMotion.retrograde),
        ]),
        isNot(BodyMarkersLayer([BodyMarker(Body.mars, 10)])),
      );
    });

    test('the node is never retrograde, only meanRetrograde', () {
      expect(
        () => BodyMarker(Body.node, 1, motion: BodyMotion.retrograde),
        throwsArgumentError,
      );
      expect(
        BodyMarker(Body.node, 1, motion: BodyMotion.meanRetrograde).motion,
        BodyMotion.meanRetrograde,
      );
    });

    test('a subset draws exactly those bodies', () {
      final canvas = _paint([
        BodyMarker(Body.sun, 227.05),
        BodyMarker(Body.node, 326.32),
      ]);
      expect(canvas.draws, hasLength(12));
      _near(canvas.draws[11].args[0] as Offset, _at(326.32, 136), 'node dot');
    });
  });

  group('glyphs and labels in the bundled fonts', () {
    setUpAll(() async {
      await loadWheelGlyphFonts();
      await loadWheelBodyFonts();
    });

    Future<List<int>> render(void Function(Canvas, WheelGeometry) draw) async {
      final g = WheelGeometry.fit(_box, _desktop);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawRect(Offset.zero & _box, Paint()..color = _rgb(0));
      draw(canvas, g);
      final image = await recorder.endRecording().toImage(644, 656);
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }

    List<int> crop(List<int> rgba, Offset at, int dx, int dy) => [
      for (var y = at.dy.round() - dy; y <= at.dy.round() + dy; y++)
        ...rgba.sublist(
          (y * 644 + at.dx.round() - dx) * 4,
          (y * 644 + at.dx.round() + dx + 1) * 4,
        ),
    ];

    void text(
      Canvas canvas,
      String s,
      TextStyle style,
      Offset centre, {
      StrutStyle? strut,
      List<InlineSpan>? children,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: style, children: children),
        textDirection: TextDirection.ltr,
        strutStyle: strut,
      )..layout();
      painter.paint(
        canvas,
        centre - Offset(painter.width / 2, painter.height / 2),
      );
      painter.dispose();
    }

    final theme = ZodiannTheme.graphite;
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;

    Future<List<int>> layerRender(
      BodyMarker marker, {
      ThemeData? as,
      double pointer = 0,
    }) => render(
      (canvas, g) =>
          BodyMarkersLayer([marker])
              .paint(_context(canvas, g, as ?? theme, pointer)),
    );

    TextStyle labelStyleOf(ThemeData of) =>
        of.extension<ZodiannTextStyles>()!.micro.copyWith(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: of.extension<ZodiannSurfaces>()!.text,
        );

    /// [value] centred on [at] as a label, with ℞ in [mark] when given.
    Future<List<int>> labelImage(
      String value,
      ThemeData of,
      Offset at, {
      Color? mark,
    }) => render((canvas, g) {
      final style = labelStyleOf(of);
      text(
        canvas,
        value,
        style,
        at + const Offset(0, BodyMarkersLayer.labelCentringFactor * 11.5),
        strut: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
        children: [
          if (mark != null)
            TextSpan(
              text: '\u{211E}\u{FE0E}',
              style: TextStyle(color: mark),
            ),
        ],
      );
    });

    // The pointer is at the marker's longitude: its disc is then straight
    // above the label and outside the crop.
    testWidgets('a retrograde label is the degree followed by ℞ in asp-hard', (
      tester,
    ) async {
      await tester.runAsync(() async {
        const lon = 216.20;
        final at = _at(lon, 164, lon);
        for (final (of, hard) in [
          (ZodiannTheme.graphite, _rgb(0xF2555A)),
          (ZodiannTheme.porcelain, _rgb(0xDC3545)),
        ]) {
          final actual = crop(
            await layerRender(
              BodyMarker(Body.mercury, lon, motion: BodyMotion.retrograde),
              as: of,
              pointer: lon,
            ),
            at,
            20,
            9,
          );
          Future<List<int>> expected(Color? mark) async =>
              crop(await labelImage('6°', of, at, mark: mark), at, 20, 9);
          final why = of.brightness.name;
          expect(
            listEquals(actual, await expected(hard)),
            isTrue,
            reason: '$why reads 6°℞ with ℞ in asp-hard',
          );
          expect(
            listEquals(actual, await expected(null)),
            isFalse,
            reason: '$why has the mark',
          );
          expect(
            listEquals(
              actual,
              await expected(of.extension<ZodiannSurfaces>()!.text),
            ),
            isFalse,
            reason: '$why: the mark is not in the text colour',
          );
        }
      });
    });

    testWidgets('no ℞ for direct motion or the node', (tester) async {
      await tester.runAsync(() async {
        for (final (marker, label) in [
          (BodyMarker(Body.mercury, 216.20), '6°'),
          (
            BodyMarker(Body.node, 326.32, motion: BodyMotion.meanRetrograde),
            '26°',
          ),
        ]) {
          final lon = marker.longitude;
          final at = _at(lon, 164, lon);
          expect(
            listEquals(
              crop(await layerRender(marker, pointer: lon), at, 20, 9),
              crop(await labelImage(label, theme, at), at, 20, 9),
            ),
            isTrue,
            reason: '${marker.body.name} reads $label only',
          );
        }
      });
    });

    test('℞ does not move the digits', () {
      _Text labelOf(BodyMotion motion) =>
          _paint([BodyMarker(Body.mercury, 216.20, motion: motion)]).texts[1];
      final direct = labelOf(BodyMotion.direct);
      final marked = labelOf(BodyMotion.retrograde);
      expect(marked.fontHeight, direct.fontHeight);
      expect(marked.baseline, direct.baseline);
      expect(marked.centre.dy, direct.centre.dy);
    });

    // Two label points at the desktop spread: radius 164, 11 degrees apart.
    test('retrograde labels fit the desktop spread', () {
      final painter = TextPainter(
        text: TextSpan(
          text: '29°${ZodiannGlyphs.retrograde}',
          style: labelStyleOf(theme),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.width, lessThan(2 * 164 * math.sin(5.5 * math.pi / 180)));
      painter.dispose();
    });

    testWidgets('each marker draws its own glyph in its own colour', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (final body in Body.values) {
          final lon = _kit[body]!;
          final centre = _at(lon, 192);
          final style = styles.glyph.copyWith(
            fontSize: 17,
            color: _rgb(_colors[Brightness.dark]![body.index]),
          );
          Future<List<int>> glyphOf(Body which) => render((canvas, g) {
            canvas.drawCircle(centre, 14, Paint()..color = surfaces.surface);
            text(
              canvas,
              ZodiannGlyphs.body(which),
              style,
              centre +
                  const Offset(0, -0.5) +
                  const Offset(0, BodyMarkersLayer.glyphCentringFactor * 17),
              strut: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
            );
          });
          final actual = crop(
            await layerRender(BodyMarker(body, lon)),
            centre,
            8,
            8,
          );
          final own = crop(await glyphOf(body), centre, 8, 8);
          final other = crop(
            await glyphOf(Body.values[(body.index + 1) % 11]),
            centre,
            8,
            8,
          );
          expect(listEquals(actual, own), isTrue, reason: '${body.name} glyph');
          expect(listEquals(actual, other), isFalse, reason: body.name);
        }
      });
    });

    test('every glyph is text-presented and comes from a bundled font', () {
      double width(String s, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      }

      for (final body in Body.values) {
        final glyph = ZodiannGlyphs.body(body);
        expect(glyph.endsWith('\u{FE0E}'), isTrue, reason: body.name);
        expect(
          width(glyph, styles.glyph.copyWith(fontSize: 17)),
          isNot(
            closeTo(
              width(
                glyph,
                const TextStyle(fontFamily: 'no-such-family', fontSize: 17),
              ),
              0.01,
            ),
          ),
          reason: body.name,
        );
      }
    });

    testWidgets('each label is the whole degree within the sign', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final cases = [
          for (final body in Body.values)
            (BodyMarker(body, _kit[body]!), _degrees[body.index]),
          (BodyMarker(Body.sun, 29.99999), 29),
          (BodyMarker(Body.sun, 30.0), 0),
          (BodyMarker(Body.sun, -0.5), 29),
          (BodyMarker(Body.neptune, 359.69, displayLongitude: 1.2), 29),
        ];
        for (final (marker, degree) in cases) {
          final centre = _at(marker.displayLongitude, 164);
          Future<List<int>> labelOf(int n) => labelImage('$n°', theme, centre);
          final actual = crop(await layerRender(marker), centre, 10, 6);
          final why = '${marker.body.name} at ${marker.longitude}';
          expect(
            listEquals(actual, crop(await labelOf(degree), centre, 10, 6)),
            isTrue,
            reason: '$why reads $degree°',
          );
          for (final wrong in [degree + 1, degree - 1]) {
            expect(
              listEquals(actual, crop(await labelOf(wrong), centre, 10, 6)),
              isFalse,
              reason: '$why is not $wrong°',
            );
          }
        }
      });
    });
  });

  group('on screen', () {
    setUpAll(() async {
      await loadWheelGlyphFonts();
      await loadWheelBodyFonts();
    });

    testWidgets('no widgets are added per body', (tester) async {
      int count() => find
          .descendant(
            of: find.byType(WheelCanvas),
            matching: find.byWidgetPredicate((_) => true),
          )
          .evaluate()
          .length;
      await pumpWheelCanvas(tester, layers: [BodyMarkersLayer(const [])]);
      final empty = count();
      await pumpWheelCanvas(tester, layers: [BodyMarkersLayer(_fixture())]);
      expect(count(), empty);
    });

    for (final (name, table) in [
      ('desktop', _desktop),
      ('compact', _compact),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name ${brightness.name}: Hebrew and text scale 2.0 draw '
            'the same pixels as English', (tester) async {
          Future<List<int>> shot(
            List<BodyMarker> markers, {
            Locale locale = const Locale('en'),
            double textScale = 1,
          }) async {
            await tester.pumpWidget(const SizedBox.shrink());
            await pumpWheelCanvas(
              tester,
              proportions: table,
              brightness: brightness,
              locale: locale,
              layers: [BodyMarkersLayer(markers)],
              wrap: onSurface(textScale: textScale),
            );
            await tester.pump(const Duration(seconds: 1));
            return captureBytes(tester);
          }

          // With the kit's retrograde bodies, so ℞ is covered too.
          const retrograde = {
            Body.mercury,
            Body.venus,
            Body.saturn,
            Body.uranus,
            Body.neptune,
          };
          final markers = [
            for (final MapEntry(:key, :value) in _kit.entries)
              BodyMarker(
                key,
                value,
                motion: retrograde.contains(key)
                    ? BodyMotion.retrograde
                    : BodyMotion.direct,
              ),
          ];
          final english = await shot(markers);
          expect(listEquals(english, await shot(const [])), isFalse);
          const he = Locale('he');
          expect(await shot(markers, locale: he), english);
          expect(await shot(markers, locale: he, textScale: 2), english);
        });
      }
    }

    testWidgets('each theme hands the layers its own body colours', (
      tester,
    ) async {
      for (final (brightness, theme) in [
        (Brightness.dark, ZodiannTheme.graphite),
        (Brightness.light, ZodiannTheme.porcelain),
      ]) {
        final probe = OrientationProbeLayer();
        await pumpWheelCanvas(tester, brightness: brightness, layers: [probe]);
        await tester.pumpAndSettle();
        expect(probe.bodyColors.last, theme.extension<BodyColors>());
      }
    });
  });
}
