import 'dart:ui' as ui;

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/wheel_harness.dart';
import '../support/test_moment.dart';

const _draws = {#drawLine, #drawParagraph, #drawCircle, #drawPath, #drawRect};

typedef _Call = ({Symbol name, List<dynamic> args});

List<_Call> _calls(TestRecordingCanvas canvas) => [
  for (final r in canvas.invocations)
    if (_draws.contains(r.invocation.memberName))
      (name: r.invocation.memberName, args: r.invocation.positionalArguments),
];

List<_Call> _paint({
  Size box = const Size(644, 656),
  WheelProportions proportions = WheelProportions.desktop,
  double pointer = 0,
  ThemeData? theme,
}) {
  final t = theme ?? ZodiannTheme.graphite;
  final canvas = TestRecordingCanvas();
  const PointerLayer().paint(
    WheelPaintContext(
      canvas: canvas,
      geometry: WheelGeometry.fit(box, proportions),
      state: WheelState(moment: testMoment, pointerLongitude: pointer),
      surfaces: t.extension<ZodiannSurfaces>()!,
      zodiac: t.extension<ZodiacColors>()!,
      bodyColors: t.extension<BodyColors>()!,
      aspectColors: t.extension<AspectColors>()!,
      glyphStyle: t.extension<ZodiannTextStyles>()!.glyph,
      labelStyle: t.extension<ZodiannTextStyles>()!.micro,
      textDirection: TextDirection.ltr,
      text: WheelTextCache(),
    ),
  );
  return _calls(canvas);
}

/// Everything about a pass that can be compared by value (`Paint` and `Path`
/// have no equality).
List<Object> _describe(List<_Call> calls) {
  List<Object> paint(Paint p) => [p.color, p.style, p.strokeWidth, p.strokeCap];
  final line = calls[0].args;
  final path = calls[1].args[0] as ui.Path;
  final dot = calls[2].args;
  return [
    for (final c in calls) c.name,
    line[0] as Offset,
    line[1] as Offset,
    ...paint(line[2] as Paint),
    path.getBounds(),
    for (final p in const [
      Offset(316, 6),
      Offset(322, 20),
      Offset(316, 20),
      Offset(314, 20),
    ])
      path.contains(p),
    ...paint(calls[1].args[1] as Paint),
    dot[0] as Offset,
    dot[1] as double,
    ...paint(dot[2] as Paint),
  ];
}

Color _accent(ThemeData theme) => theme.extension<ZodiannSurfaces>()!.accent;

void _expectNear(Offset actual, Offset expected) {
  expect(actual.dx, closeTo(expected.dx, 1e-6), reason: '$actual');
  expect(actual.dy, closeTo(expected.dy, 1e-6), reason: '$actual');
}

void main() {
  for (final (table, proportions, lineEnd) in [
    ('desktop', WheelProportions.desktop, 102.0),
    ('compact', WheelProportions.compact, 112.0),
  ]) {
    test('$table draws the line across the sign band', () {
      final calls = _paint(proportions: proportions);
      final lines = calls.where((c) => c.name == #drawLine).toList();
      expect(lines, hasLength(1));
      _expectNear(lines.single.args[0] as Offset, const Offset(322, 38));
      _expectNear(lines.single.args[1] as Offset, Offset(322, lineEnd));
      final paint = lines.single.args[2] as Paint;
      expect(paint.strokeWidth, closeTo(1.5, 1e-6));
      expect(paint.strokeCap, StrokeCap.butt);
      expect(paint.color.toARGB32(), _accent(ZodiannTheme.graphite).toARGB32());
    });
  }

  test('draws the line, then the triangle, then the dot', () {
    expect(_paint().map((c) => c.name), [#drawLine, #drawPath, #drawCircle]);
  });

  test('draws the triangle above the rim', () {
    final call = _paint().singleWhere((c) => c.name == #drawPath);
    final path = call.args[0] as ui.Path;
    final bounds = path.getBounds();
    expect(bounds.left, closeTo(313, 1e-3));
    expect(bounds.top, closeTo(4, 1e-3));
    expect(bounds.right, closeTo(331, 1e-3));
    expect(bounds.bottom, closeTo(22, 1e-3));
    expect(path.contains(const Offset(316, 6)), isTrue);
    expect(path.contains(const Offset(322, 20)), isTrue);
    expect(path.contains(const Offset(316, 20)), isFalse);
    expect(path.contains(const Offset(314, 20)), isFalse);
    final paint = call.args[1] as Paint;
    expect(paint.style, PaintingStyle.fill);
    expect(paint.color.toARGB32(), _accent(ZodiannTheme.graphite).toARGB32());
  });

  test('draws the centre dot', () {
    final call = _paint().singleWhere((c) => c.name == #drawCircle);
    _expectNear(call.args[0] as Offset, const Offset(322, 334));
    expect(call.args[1] as double, closeTo(2.5, 1e-6));
    final paint = call.args[2] as Paint;
    expect(paint.style, PaintingStyle.fill);
    expect(paint.color.toARGB32(), _accent(ZodiannTheme.graphite).toARGB32());
  });

  test('never moves, whatever is under it', () {
    final at0 = _describe(_paint());
    for (final pointer in [123.4, 227.05, 359.9]) {
      expect(
        _describe(_paint(pointer: pointer)),
        at0,
        reason: 'pointer $pointer',
      );
    }
  });

  test('scales with R', () {
    final calls = _paint(box: const Size(322, 328));
    _expectNear(calls[0].args[0] as Offset, const Offset(161, 19));
    _expectNear(calls[0].args[1] as Offset, const Offset(161, 51));
    expect((calls[0].args[2] as Paint).strokeWidth, closeTo(0.75, 1e-6));
    final bounds = (calls[1].args[0] as ui.Path).getBounds();
    expect(bounds.left, closeTo(156.5, 1e-3));
    expect(bounds.top, closeTo(2, 1e-3));
    expect(bounds.right, closeTo(165.5, 1e-3));
    expect(bounds.bottom, closeTo(11, 1e-3));
    _expectNear(calls[2].args[0] as Offset, const Offset(161, 167));
    expect(calls[2].args[1] as double, closeTo(1.25, 1e-6));
  });

  test('uses the theme accent', () {
    expect(
      _accent(ZodiannTheme.graphite),
      isNot(_accent(ZodiannTheme.porcelain)),
    );
    for (final theme in [ZodiannTheme.graphite, ZodiannTheme.porcelain]) {
      final calls = _paint(theme: theme);
      expect(
        (calls[0].args[2] as Paint).color.toARGB32(),
        _accent(theme).toARGB32(),
      );
      expect(
        (calls[1].args[1] as Paint).color.toARGB32(),
        _accent(theme).toARGB32(),
      );
      expect(
        (calls[2].args[2] as Paint).color.toARGB32(),
        _accent(theme).toARGB32(),
      );
    }
  });

  testWidgets('does not mirror in Hebrew', (tester) async {
    await pumpWheelCanvas(
      tester,
      layers: const [PointerLayer()],
      locale: const Locale('he'),
    );
    expect(
      wheelRenderObject(tester),
      paints
        ..line(p1: const Offset(322, 38), p2: const Offset(322, 102))
        ..path(
          includes: const [Offset(316, 6), Offset(322, 20)],
          excludes: const [Offset(316, 20), Offset(314, 20)],
        )
        ..circle(x: 322, y: 334, radius: 2.5),
    );
  });
}
