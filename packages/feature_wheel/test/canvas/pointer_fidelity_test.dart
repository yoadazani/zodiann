import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Brightness, Rect;
import 'package:flutter_test/flutter_test.dart';

import '../support/repo_root.dart';
import '../support/wheel_capture.dart';
import '../support/wheel_harness.dart';
import '../support/test_moment.dart';

// Fidelity of the pointer and centre dot against Chrome's rendering of the
// design kit (tool/wheel/render_pointer_references.dart): one reference per
// table and theme at 644 x 656, R = 300 px, centre (322, 334), pointer 227.05.
// Ceilings are calibrated as round_up(worst x 1.5, 0.05) and recorded in
// fixtures/pointer/README.md.

const _w = 644;
const _h = 656;
const _pointer = 227.05;

const _windows = {
  'triangle': Rect.fromLTRB(308, 0, 336, 28),
  'line': Rect.fromLTRB(316, 36, 328, 116),
  'dot': Rect.fromLTRB(316, 328, 328, 340),
};

int _idx(int x, int y) => (y * _w + x) * 4;

double _lum(List<int> px, int i) =>
    0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];

/// The bounding box of the pixels in [window] that differ from the surface, or
/// null when there is no ink.
Rect? _inkBox(List<int> px, Rect window) {
  final bg = _lum(px, _idx(2, 2));
  Rect? box;
  for (var y = window.top.toInt(); y < window.bottom; y++) {
    for (var x = window.left.toInt(); x < window.right; x++) {
      if ((_lum(px, _idx(x, y)) - bg).abs() <= 25) continue;
      final pixel = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
      box = box?.expandToInclude(pixel) ?? pixel;
    }
  }
  return box;
}

final _measured = <String, double>{};

void main() {
  late Map<String, dynamic> manifest;
  late String fixtures;

  setUpAll(() {
    fixtures =
        '${repoRoot().path}/packages/feature_wheel/test/fixtures/pointer';
    manifest = jsonDecode(
      File('$fixtures/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  // Calibration output: the values seen (README.md records them).
  // ignore: avoid_print
  tearDownAll(() => print('pointer measured: $_measured'));

  test('the reference manifest names the geometry used here', () {
    expect(manifest['pointerLongitude'], _pointer);
    expect(manifest['width'], _w);
    expect(manifest['height'], _h);
    expect(manifest['radius'], 300);
    expect(manifest['centre'], [322, 334]);
  });

  for (final (table, proportions) in [
    ('desktop', WheelProportions.desktop),
    ('compact', WheelProportions.compact),
  ]) {
    for (final (name, brightness) in [
      ('dark', Brightness.dark),
      ('light', Brightness.light),
    ]) {
      testWidgets('$table $name matches the Chrome reference', (tester) async {
        await pumpWheelCanvas(
          tester,
          proportions: proportions,
          state: WheelState(moment: testMoment, pointerLongitude: _pointer),
          layers: const [PointerLayer()],
          brightness: brightness,
          wrap: onSurface(),
        );
        await tester.pump(const Duration(seconds: 1));
        final actual = await captureBytes(tester);
        final expected = await decodePng(
          tester,
          File('$fixtures/pointer_${name}_$table.png').readAsBytesSync(),
        );
        final dir = Platform.environment['WHEEL_PNG_DIR'];
        if (dir != null) {
          await tester.runAsync(() => _writePng('$dir/$table-$name', actual));
        }
        _compare('$table/$name', actual, expected);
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

void _compare(String tag, List<int> actual, List<int> expected) {
  var sum = 0.0;
  var n = 0;
  var edge = 0.0;
  for (final MapEntry(key: what, value: window) in _windows.entries) {
    final a = _inkBox(actual, window);
    final e = _inkBox(expected, window);
    expect(a, isNotNull, reason: '$tag: the render has no $what');
    expect(e, isNotNull, reason: '$tag: the reference has no $what');
    for (final (side, got, want) in [
      ('left', a!.left, e!.left),
      ('top', a.top, e.top),
      ('right', a.right, e.right),
      ('bottom', a.bottom, e.bottom),
    ]) {
      edge = math.max(edge, (got - want).abs());
      expect(got, closeTo(want, 1), reason: '$tag $what $side: $a vs $e');
    }
    for (var y = window.top.toInt(); y < window.bottom; y++) {
      for (var x = window.left.toInt(); x < window.right; x++) {
        var diff = 0.0;
        for (var k = 0; k < 3; k++) {
          diff += (actual[_idx(x, y) + k] - expected[_idx(x, y) + k]).abs();
        }
        sum += diff / 3;
        n++;
      }
    }
  }
  _measured['$tag edge'] = edge;
  _measured['$tag mean'] = sum / n;
  expect(sum / n, lessThanOrEqualTo(_ceilings[tag]!), reason: '$tag mean');
}

/// Calibrated 2026-12-06: worst measured x 1.5, rounded up to 0.05 (measured
/// 0.035 / 0.015 / 0.038 / 0.015; see fixtures/pointer/README.md).
const _ceilings = <String, double>{
  'desktop/dark': 0.1,
  'desktop/light': 0.05,
  'compact/dark': 0.1,
  'compact/light': 0.05,
};
