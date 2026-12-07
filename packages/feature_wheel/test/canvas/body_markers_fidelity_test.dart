import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart' show Body, BodyMotion;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/repo_root.dart';
import '../support/wheel_capture.dart';
import '../support/wheel_harness.dart';
import '../support/test_moment.dart';

// Fidelity of the body markers against Chrome's rendering of the design kit
// (tool/wheel/render_body_marker_references.dart): one reference per table
// and theme at 644 x 656, R = 300 px, centre (322, 334), pointer 227.05.
// Ceilings are calibrated as round_up(worst x 1.5, 0.05) and recorded in
// fixtures/body_markers/README.md.

const _w = 644;
const _h = 656;
const _centre = Offset(322, 334);
const _pointer = 227.05;

// kit.js BODIES (169-181), in Body order.
const _kit = [
  227.05, 228.69, 216.20, 202.80, 138.45, 143.60, //
  3.74, 61.97, 359.69, 302.87, 326.32,
];

// kit.js BODIES marked `rx`. The node is `rx` there too, but never marked.
const _retrograde = {
  Body.mercury,
  Body.venus,
  Body.saturn,
  Body.uranus,
  Body.neptune,
};

BodyMotion _motion(Body body) => body == Body.node
    ? BodyMotion.meanRetrograde
    : _retrograde.contains(body)
    ? BodyMotion.retrograde
    : BodyMotion.direct;

// The kit's sizes in its own units, per table.
typedef _Units = ({
  double from,
  double to,
  double disc,
  double discR,
  double label,
  double labelSize,
  double dot,
  double dotR,
  double separation,
});
const _Units _desktopUnits = (
  from: 249,
  to: 207,
  disc: 192,
  discR: 14,
  label: 164,
  labelSize: 11.5,
  dot: 136,
  dotR: 3.2,
  separation: 11,
);
const _Units _compactUnits = (
  from: 239,
  to: 202,
  disc: 180,
  discR: 21,
  label: 140,
  labelSize: 19,
  dot: 112,
  dotR: 4.5,
  separation: 16,
);

/// Dots a later body's dot covers, so only the later one is judged.
const _coveredDots = {
  'desktop': {Body.sun},
  'compact': {Body.sun, Body.saturn},
};

/// The kit's display spread, from the app's function (ZOD-WHL-005): the Chrome
/// references were made with `kit.js` `spreadDisplay`, so the render only
/// matches if the port is exact. Indexed by body.
List<double> _spread(double separation) {
  final shown = spreadBodyLongitudes({
    for (final body in Body.values) body: _kit[body.index],
  }, separation: separation);
  return [for (final body in Body.values) shown[body]!];
}

Offset _at(double longitude, double units) {
  final a = (90 + longitude - _pointer) * math.pi / 180;
  return _centre + Offset(math.cos(a), -math.sin(a)) * units;
}

int _idx(int x, int y) => (y * _w + x) * 4;

double _lum(List<int> px, int i) =>
    0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];

/// The weighted centroid of the pixels in the box around [c] that [weight]
/// accepts, or null when none does.
Offset? _centroid(
  Offset c,
  double dx,
  double dy,
  double Function(int x, int y) weight,
) {
  var sx = 0.0, sy = 0.0, sw = 0.0;
  for (var y = (c.dy - dy).floor(); y <= (c.dy + dy).ceil(); y++) {
    for (var x = (c.dx - dx).floor(); x <= (c.dx + dx).ceil(); x++) {
      final w = weight(x, y);
      if (w <= 0) continue;
      sx += (x + 0.5) * w;
      sy += (y + 0.5) * w;
      sw += w;
    }
  }
  return sw == 0 ? null : Offset(sx / sw, sy / sw);
}

final _measured = <String, double>{};

void main() {
  late Map<String, dynamic> manifest;
  late String fixtures;

  setUpAll(() async {
    await loadWheelGlyphFonts();
    await loadWheelBodyFonts();
    fixtures =
        '${repoRoot().path}/packages/feature_wheel/test/fixtures/body_markers';
    manifest = jsonDecode(
      File('$fixtures/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  // Calibration output: the worst values seen (README.md records them).
  // ignore: avoid_print
  tearDownAll(() => print('body markers measured: $_measured'));

  test('the reference manifest names the geometry used here', () {
    expect(manifest['pointerLongitude'], _pointer);
    expect(manifest['width'], _w);
    expect(manifest['height'], _h);
    expect(manifest['radius'], 300);
    expect(manifest['centre'], [_centre.dx, _centre.dy]);
  });

  for (final (table, proportions, units) in [
    ('desktop', WheelProportions.desktop, _desktopUnits),
    ('compact', WheelProportions.compact, _compactUnits),
  ]) {
    for (final (name, brightness, theme) in [
      ('dark', Brightness.dark, ZodiannTheme.graphite),
      ('light', Brightness.light, ZodiannTheme.porcelain),
    ]) {
      testWidgets('$table $name matches the Chrome reference', (tester) async {
        final shown = _spread(units.separation);
        await pumpWheelCanvas(
          tester,
          proportions: proportions,
          state: WheelState(moment: testMoment, pointerLongitude: _pointer),
          layers: [
            const InnerDiscLayer(),
            BodyMarkersLayer([
              for (final body in Body.values)
                BodyMarker(
                  body,
                  _kit[body.index],
                  displayLongitude: shown[body.index],
                  motion: _motion(body),
                ),
            ]),
          ],
          brightness: brightness,
          wrap: onSurface(),
        );
        await tester.pump(const Duration(seconds: 1));
        final actual = await captureBytes(tester);
        final expected = await decodePng(
          tester,
          File('$fixtures/markers_${name}_$table.png').readAsBytesSync(),
        );
        final dir = Platform.environment['WHEEL_PNG_DIR'];
        if (dir != null) {
          await tester.runAsync(() => _writePng('$dir/$table-$name', actual));
        }
        _compare(table, '$table/$name', actual, expected, units, shown, theme);
      });
    }
  }
}

Future<void> _writePng(String path, List<int> rgba) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    Uint8List.fromList(rgba),
  );
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: _w,
    height: _h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final image = (await codec.getNextFrame()).image;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$path.png').writeAsBytesSync(png!.buffer.asUint8List());
}

void _compare(
  String table,
  String tag,
  List<int> actual,
  List<int> expected,
  _Units u,
  List<double> shown,
  ThemeData theme,
) {
  void worst(String what, double value) =>
      _measured['$tag $what'] = math.max(_measured['$tag $what'] ?? 0, value);

  double distance(Offset? a, Offset? e, String what) {
    expect(a, isNotNull, reason: '$tag: the render has no $what');
    expect(e, isNotNull, reason: '$tag: the reference has no $what');
    return (a! - e!).distance;
  }

  final colors = theme.extension<BodyColors>()!;
  for (final body in Body.values) {
    final i = body.index;
    final lon = _kit[i];

    // Glyph: inside the disc only, against the disc's own fill.
    final disc = _at(shown[i], u.disc);
    final reach = u.discR - 2;
    Offset? glyph(List<int> px) {
      final fill = _lum(px, _idx(2, 2));
      return _centroid(disc, reach, reach, (x, y) {
        if ((Offset(x + 0.5, y + 0.5) - disc).distance > reach) return 0;
        final d = (_lum(px, _idx(x, y)) - fill).abs();
        return d < 25 ? 0 : d;
      });
    }

    // Label: a box around its point, against the surface.
    Offset? label(List<int> px) {
      final bg = _lum(px, _idx(2, 2));
      return _centroid(
        _at(shown[i], u.label),
        u.labelSize,
        u.labelSize * 0.75,
        (x, y) {
          final d = (_lum(px, _idx(x, y)) - bg).abs();
          return d < 25 ? 0 : d;
        },
      );
    }

    final glyphGap = distance(
      glyph(actual),
      glyph(expected),
      '${body.name} glyph',
    );
    final labelGap = distance(
      label(actual),
      label(expected),
      '${body.name} label',
    );
    worst('glyph centroid', glyphGap);
    worst('label centroid', labelGap);
    expect(glyphGap, lessThanOrEqualTo(2), reason: '$tag ${body.name} glyph');
    expect(labelGap, lessThanOrEqualTo(2), reason: '$tag ${body.name} label');

    // ℞: pixels near asp-hard, right of the label point (℞ ends the centred
    // label). Discs and dots are skipped: Mars's colour equals asp-hard, and
    // light Venus is within the tolerance of it.
    if (_retrograde.contains(body)) {
      final hard = theme.brightness == Brightness.dark ? 0xF2555A : 0xDC3545;
      final point = _at(shown[i], u.label);
      final half = u.labelSize * 0.75;
      Offset? mark(List<int> px) =>
          _centroid(point + Offset(half, 0), half, half, (x, y) {
            final p = Offset(x + 0.5, y + 0.5);
            for (final other in Body.values) {
              final disc = _at(shown[other.index], u.disc);
              final dot = _at(_kit[other.index], u.dot);
              if ((p - disc).distance <= u.discR + 1) return 0;
              if ((p - dot).distance <= u.dotR + 1) return 0;
            }
            for (var k = 0; k < 3; k++) {
              final c = (hard >> (16 - 8 * k)) & 255;
              if ((px[_idx(x, y) + k] - c).abs() > 60) return 0;
            }
            return 1;
          });
      final markGap = distance(mark(actual), mark(expected), '${body.name} ℞');
      worst('℞ centroid', markGap);
      expect(markGap, lessThanOrEqualTo(2), reason: '$tag ${body.name} ℞');
    }

    // Dot: only pixels of the body's colour (the disc outline crosses it).
    if (!_coveredDots[table]!.contains(body)) {
      final argb = colors.of(body).toARGB32();
      final centre = _at(lon, u.dot);
      Offset? dot(List<int> px) {
        return _centroid(centre, u.dotR + 1, u.dotR + 1, (x, y) {
          if ((Offset(x + 0.5, y + 0.5) - centre).distance > u.dotR + 1) {
            return 0;
          }
          for (var k = 0; k < 3; k++) {
            final c = (argb >> (16 - 8 * k)) & 255;
            if ((px[_idx(x, y) + k] - c).abs() > 24) return 0;
          }
          return 1;
        });
      }

      final dotGap = distance(dot(actual), dot(expected), '${body.name} dot');
      worst('dot centroid', dotGap);
      expect(dotGap, lessThanOrEqualTo(1), reason: '$tag ${body.name} dot');
    }

    // Connector: ink at its midpoint in both.
    final mid = (_at(lon, u.from) + _at(shown[i], u.to)) / 2;
    for (final (which, px) in [('render', actual), ('reference', expected)]) {
      final bg = _lum(px, _idx(2, 2));
      var ink = 0.0;
      for (var y = mid.dy.floor() - 1; y <= mid.dy.floor() + 1; y++) {
        for (var x = mid.dx.floor() - 1; x <= mid.dx.floor() + 1; x++) {
          ink = math.max(ink, (_lum(px, _idx(x, y)) - bg).abs());
        }
      }
      expect(ink, greaterThan(20), reason: '$tag ${body.name} line, $which');
    }
  }

  // Mean absolute difference over the marker annulus.
  var sum = 0.0;
  var n = 0;
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      final dist = (Offset(x + 0.5, y + 0.5) - _centre).distance;
      if (dist < u.dot - 6 || dist > u.from + 1) continue;
      var diff = 0.0;
      for (var k = 0; k < 3; k++) {
        diff += (actual[_idx(x, y) + k] - expected[_idx(x, y) + k]).abs();
      }
      sum += diff / 3;
      n++;
    }
  }
  worst('mean', sum / n);
  expect(sum / n, lessThanOrEqualTo(_ceilings[tag]!), reason: '$tag mean');
}

/// Calibrated 2026-12-07, with ℞: worst measured x 1.5, rounded up to 0.05
/// (measured 0.55 / 0.52 / 0.81 / 0.82; see fixtures/body_markers/README.md).
const _ceilings = <String, double>{
  'desktop/dark': 0.85,
  'desktop/light': 0.8,
  'compact/dark': 1.25,
  'compact/light': 1.25,
};
