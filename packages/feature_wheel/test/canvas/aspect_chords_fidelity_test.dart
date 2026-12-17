import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/repo_root.dart';
import '../support/fake_port.dart';
import '../support/wheel_capture.dart';
import '../support/wheel_harness.dart';
import '../support/test_moment.dart';

// Fidelity of the aspect chords against Chrome's rendering of the design kit
// (tool/wheel/render_aspect_chord_references.dart): one reference per table
// and theme at 644 x 656, R = 300 px, centre (322, 334), pointer 227.05.
// Ceilings are calibrated as round_up(worst x 1.5, 0.05) and recorded in
// fixtures/aspect_chords/README.md.

const _w = 644;
const _h = 656;
const _centre = Offset(322, 334);
const _pointer = 227.05;

// kit.js BODIES (169-181), in Body order.
const _kit = [
  227.05, 228.69, 216.20, 202.80, 138.45, 143.60, //
  3.74, 61.97, 359.69, 302.87, 326.32,
];

// kit.js ASPECTS (189-195), typed here: angle, orb, colour class.
const _aspects = [
  (0.0, 8.0, 'conj'),
  (60.0, 4.0, 'soft'),
  (90.0, 6.0, 'hard'),
  (120.0, 6.0, 'soft'),
  (180.0, 8.0, 'hard'),
];

/// kit.js `aspectsOf`, copied independently of the app: (first, second, class)
/// for every pair of the ten bodies (the node excluded) in an aspect.
List<(int, int, String)> _kitAspects() => [
  for (var x = 0; x < 10; x++)
    for (var y = x + 1; y < 10; y++)
      for (final d in [((_kit[x] - _kit[y] + 540) % 360 - 180).abs()])
        for (final a in _aspects.take(5))
          if ((d - a.$1).abs() <= a.$2) ...[(x, y, a.$3)],
];

Offset _at(double longitude, double units) {
  final a = (90 + longitude - _pointer) * math.pi / 180;
  return _centre + Offset(math.cos(a), -math.sin(a)) * units;
}

int _idx(int x, int y) => (y * _w + x) * 4;

double _lum(List<int> px, int i) =>
    0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];

final _measured = <String, double>{};

void main() {
  late Map<String, dynamic> manifest;
  late String fixtures;

  setUpAll(() {
    fixtures =
        '${repoRoot().path}/packages/feature_wheel/test/fixtures/aspect_chords';
    manifest = jsonDecode(
      File('$fixtures/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  // Calibration output: the worst values seen (README.md records them).
  // ignore: avoid_print
  tearDownAll(() => print('aspect chords measured: $_measured'));

  test('the reference manifest names the geometry used here', () {
    expect(manifest['pointerLongitude'], _pointer);
    expect(manifest['width'], _w);
    expect(manifest['height'], _h);
    expect(manifest['radius'], 300);
    expect(manifest['centre'], [_centre.dx, _centre.dy]);
  });

  test('the app finds the same aspects as the kit for the sample bodies', () {
    final chords = wheelAspectChords(
      computeWheelPositions(
        FakePort(longitudes: {for (final b in Body.values) b: _kit[b.index]}),
        testMoment,
      ),
    );
    expect(
      [for (final c in chords) (c.aspect.first.index, c.aspect.second.index)],
      [for (final (x, y, _) in _kitAspects()) (x, y)],
    );
    expect(chords, isNotEmpty);
  });

  for (final (table, proportions, rInner) in [
    ('desktop', WheelProportions.desktop, 136.0),
    ('compact', WheelProportions.compact, 112.0),
  ]) {
    for (final (name, brightness, theme) in [
      ('dark', Brightness.dark, ZodiannTheme.graphite),
      ('light', Brightness.light, ZodiannTheme.porcelain),
    ]) {
      testWidgets('$table $name matches the Chrome reference', (tester) async {
        final chords = wheelAspectChords(
          computeWheelPositions(
            FakePort(
              longitudes: {for (final b in Body.values) b: _kit[b.index]},
            ),
            testMoment,
          ),
        );
        await pumpWheelCanvas(
          tester,
          proportions: proportions,
          state: WheelState(moment: testMoment, pointerLongitude: _pointer),
          layers: [const InnerDiscLayer(), AspectChordsLayer(chords)],
          brightness: brightness,
          wrap: onSurface(),
        );
        await tester.pump(const Duration(seconds: 1));
        final actual = await captureBytes(tester);
        final expected = await decodePng(
          tester,
          File('$fixtures/chords_${name}_$table.png').readAsBytesSync(),
        );
        _compare('$table/$name', actual, expected, chords, rInner, theme);
      });
    }
  }
}

void _worst(String key, double value) {
  if (value > (_measured[key] ?? 0)) _measured[key] = value;
}

void _compare(
  String tag,
  List<int> actual,
  List<int> expected,
  List<AspectChord> chords,
  double rInner,
  ThemeData theme,
) {
  final colors = theme.extension<AspectColors>()!;
  final bg = _lum(expected, _idx(2, 2));
  for (final chord in chords) {
    final mid =
        (_at(chord.firstLongitude, rInner) +
            _at(chord.secondLongitude, rInner)) /
        2;
    // A chord whose midpoint lies on the rim (a short one, such as Saturn and
    // Neptune across 0 degrees) shares its pixels with the disc outline; the
    // mean below covers it.
    if (rInner - (mid - _centre).distance < 4) continue;
    final argb = colors.colorFor(chord.aspect.kind).toARGB32();
    for (final (which, px) in [('render', actual), ('reference', expected)]) {
      // The strongest ink in the 3 x 3 pixels around the midpoint, and its
      // distance in colour from the token blended at 90 % over the surface.
      var best = 0.0;
      var at = 0;
      for (var y = mid.dy.floor() - 1; y <= mid.dy.floor() + 1; y++) {
        for (var x = mid.dx.floor() - 1; x <= mid.dx.floor() + 1; x++) {
          final ink = (_lum(px, _idx(x, y)) - bg).abs();
          if (ink > best) {
            best = ink;
            at = _idx(x, y);
          }
        }
      }
      final label = '$tag ${chord.aspect}, $which';
      expect(best, greaterThan(20), reason: '$label: ink at the midpoint');
      // The chord colour dominates the strongest pixel: the channel that is
      // brightest in the token is the brightest here too.
      final token = [for (var k = 0; k < 3; k++) (argb >> (16 - 8 * k)) & 255];
      final pixel = [for (var k = 0; k < 3; k++) px[at + k]];
      expect(
        token.indexOf(token.reduce(math.max)),
        pixel.indexOf(pixel.reduce(math.max)),
        reason: '$label: the chord colour at the midpoint',
      );
    }
  }

  // Mean absolute difference over the inner disc and its rim.
  var sum = 0.0;
  var n = 0;
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      if ((Offset(x + 0.5, y + 0.5) - _centre).distance > rInner + 2) continue;
      var diff = 0.0;
      for (var k = 0; k < 3; k++) {
        diff += (actual[_idx(x, y) + k] - expected[_idx(x, y) + k]).abs();
      }
      sum += diff / 3;
      n++;
    }
  }
  _worst('mean $tag', sum / n);
  expect(sum / n, lessThanOrEqualTo(_ceilings[tag]!), reason: '$tag mean');
}

/// Calibrated 2026-12-06: worst measured x 1.5, rounded up to 0.05 (measured
/// 0.18 / 0.17 / 0.16 / 0.15; see fixtures/aspect_chords/README.md).
///
/// The light ceilings were raised on 2026-12-17 (ZOD-NFR-009, owner decision
/// D5): light `conj` and `soft` are deliberately darker than the Chrome
/// reference so the chords reach 3:1 on the inner disc, so the mean error
/// against the reference rises (measured 0.32 desktop, 0.35 compact); each
/// ceiling is the measured value x 1.1, rounded up to 0.05.
const _ceilings = <String, double>{
  'desktop/dark': 0.3,
  'desktop/light': 0.35,
  'compact/dark': 0.25,
  'compact/light': 0.4,
};
