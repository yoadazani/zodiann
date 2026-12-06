import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/readout_harness.dart';
import '../support/repo_root.dart';

/// The most a measured distance may differ from the kit's, in logical pixels
/// (set from the measured worst case, see the fixture's README).
const _tolerance = 2.0;

const _bodies = {Body.sun: 227.05, Body.moon: 228.69};
const _rowIds = ['conj', 'soft', 'hard'];

late Map<String, dynamic> _reference;

Map<String, dynamic> _case(String name, String lang) =>
    _reference['$name-$lang'] as Map<String, dynamic>;

double _n(Object? value) => (value as num).toDouble();

/// A rect in the panel's start-relative space: x counted from its start edge.
Rect _inPanel(Rect rect, Rect panel, {required bool rtl}) => Rect.fromLTWH(
  rtl ? panel.right - rect.right : rect.left - panel.left,
  rect.top - panel.top,
  rect.width,
  rect.height,
);

void _near(String what, double actual, Object? expected) {
  expect(
    actual,
    moreOrLessEquals(_n(expected), epsilon: _tolerance),
    reason: what,
  );
}

void main() {
  setUpAll(() async {
    await loadWheelGlyphFonts();
    await loadWheelTextFonts();
    await loadWheelBodyFonts();
    await loadWheelLightFonts();
    _reference = jsonDecode(
      File(
        '${repoRoot().path}/packages/feature_wheel/test/fixtures/'
        'aspect_legend/aspect_legend.json',
      ).readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('the manifest names the cases used here', () {
    final manifest = jsonDecode(
      File(
        '${repoRoot().path}/packages/feature_wheel/test/fixtures/'
        'aspect_legend/manifest.json',
      ).readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(manifest['cases'], {'desktop': 1440, 'tablet': 1000, 'phone': 390});
  });

  const widths = {'desktop': 1440.0, 'tablet': 1000.0, 'phone': 390.0};
  for (final lang in ['en', 'he']) {
    for (final MapEntry(key: name, value: width) in widths.entries) {
      testWidgets('$name $lang: the legend sits as in the kit', (tester) async {
        final ref = _case(name, lang);
        final rtl = lang == 'he';
        await pumpReadout(
          tester,
          size: Size(width, 1200),
          boxWidth: _n(ref['contentWidth']),
          locale: Locale(lang),
          child: () => const WheelReadoutPanel(longitudes: _bodies),
        );
        final panel = tester.getRect(find.byType(WheelReadoutPanel));
        Rect inPanel(Finder finder) =>
            _inPanel(tester.getRect(finder), panel, rtl: rtl);

        final legend = inPanel(find.byType(AspectLegend));
        final reading = inPanel(find.byType(UnderPointerReadout));
        final kitLegend = ref['legend'] as Map<String, dynamic>;
        final kitReading = ref['reading'] as Map<String, dynamic>;

        // The legend's place against the readout: level with its bottom on
        // desktop, a gap below it otherwise.
        if (name == 'desktop') {
          _near('legend bottom', legend.bottom - reading.bottom, 0);
          _near('legend x', legend.left, kitLegend['x']);
        } else {
          _near(
            'gap below the readout',
            legend.top - reading.bottom,
            _n(kitLegend['y']) - _n(kitReading['y']) - _n(kitReading['h']),
          );
          _near('legend x', legend.left, kitLegend['x']);
        }
        if (name != 'tablet') {
          // The kit's tablet legend overflows its 201 px column with the
          // readout's own width; only the legend's inside is compared there.
          _near('legend width', legend.width, kitLegend['w']);
        }
        _near('legend height', legend.height, kitLegend['h']);

        final rows = ref['rows'] as List<dynamic>;
        for (var i = 0; i < _rowIds.length; i++) {
          final id = _rowIds[i];
          final kit = rows[i] as Map<String, dynamic>;
          final kitRow = kit['row'] as Map<String, dynamic>;
          final kitSwatch = kit['swatch'] as Map<String, dynamic>;
          final kitText = kit['text'] as Map<String, dynamic>;
          final swatch = inPanel(
            find.byKey(ValueKey('aspect-legend-$id-swatch')),
          );
          final label = inPanel(find.byKey(ValueKey('aspect-legend-$id-text')));
          final row = inPanel(find.byKey(ValueKey('aspect-legend-$id')));

          // Offsets from the legend's own corner.
          double dx(Rect r, Map<String, dynamic> k) =>
              (r.left - legend.left) - (_n(k['x']) - _n(kitLegend['x']));
          double dy(Rect r, Map<String, dynamic> k) =>
              (r.top - legend.top) - (_n(k['y']) - _n(kitLegend['y']));
          expect(
            dx(swatch, kitSwatch),
            moreOrLessEquals(0, epsilon: _tolerance),
            reason: '$id swatch x',
          );
          expect(
            dy(swatch, kitSwatch),
            moreOrLessEquals(0, epsilon: _tolerance),
            reason: '$id swatch y',
          );
          expect(swatch.width, _n(kitSwatch['w']));
          expect(swatch.height, _n(kitSwatch['h']));
          expect(
            dx(label, kitText),
            moreOrLessEquals(0, epsilon: _tolerance),
            reason: '$id text x',
          );
          _near('$id text width', label.width, kitText['w']);
          expect(
            dy(row, kitRow),
            moreOrLessEquals(0, epsilon: _tolerance),
            reason: '$id row y',
          );
          _near('$id row height', row.height, kitRow['h']);
        }
      });
    }
  }
}
