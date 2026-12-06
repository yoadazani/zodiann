import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/readout_harness.dart';

const _bodies = {Body.sun: 227.05, Body.moon: 228.69};

final _readout = find.byType(UnderPointerReadout);
final _legend = find.byType(AspectLegend);

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  double? boxWidth,
  Locale locale = const Locale('en'),
}) => pumpReadout(
  tester,
  size: size,
  boxWidth: boxWidth,
  locale: locale,
  pointer: 227.05,
  child: () => const WheelReadoutPanel(longitudes: _bodies),
);

void main() {
  setUpAll(() async {
    await loadWheelGlyphFonts();
    await loadWheelTextFonts();
    await loadWheelBodyFonts();
    await loadWheelLightFonts();
  });

  testWidgets(
    'desktop: the legend is beside the readout, level with its bottom',
    (tester) async {
      await _pump(tester, size: const Size(1200, 1000));
      final readout = tester.getRect(_readout);
      final legend = tester.getRect(_legend);
      expect(legend.left, greaterThanOrEqualTo(readout.right));
      expect(legend.bottom, moreOrLessEquals(readout.bottom, epsilon: 1));
      expect(legend.top, greaterThan(readout.top));
      // The panel fills the width, the legend at the end.
      expect(legend.right, moreOrLessEquals(1200, epsilon: 0.01));
    },
  );

  testWidgets('desktop, Hebrew: the legend is at the end, on the left', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(1200, 1000),
      locale: const Locale('he'),
    );
    final readout = tester.getRect(_readout);
    final legend = tester.getRect(_legend);
    expect(legend.right, lessThanOrEqualTo(readout.left));
    expect(legend.left, moreOrLessEquals(0, epsilon: 0.01));
  });

  testWidgets('desktop: the gap is 20', (tester) async {
    await _pump(tester, size: const Size(1200, 1000));
    // The readout takes the space left, so the gap is what sits between.
    expect(
      tester.getRect(_legend).left - tester.getRect(_readout).right,
      moreOrLessEquals(ZodiannSpace.s5, epsilon: 0.01),
    );
  });

  testWidgets('tablet: the legend is below the readout, at its start edge', (
    tester,
  ) async {
    await _pump(tester, size: const Size(900, 1000), boxWidth: 250);
    final readout = tester.getRect(_readout);
    final legend = tester.getRect(_legend);
    expect(
      legend.top - readout.bottom,
      moreOrLessEquals(ZodiannSpace.s5, epsilon: 0.01),
    );
    expect(legend.left, readout.left);
    expect(legend.right, lessThanOrEqualTo(250));
  });

  testWidgets('phone: the legend is below the readout and as wide as it', (
    tester,
  ) async {
    await _pump(tester, size: const Size(390, 1000));
    final readout = tester.getRect(_readout);
    final legend = tester.getRect(_legend);
    expect(
      legend.top - readout.bottom,
      moreOrLessEquals(ZodiannSpace.s4, epsilon: 0.01),
    );
    expect(legend.width, readout.width);
    expect(legend.left, readout.left);
  });

  testWidgets('the layout follows the view, not the box', (tester) async {
    await _pump(tester, size: const Size(1200, 1000), boxWidth: 250);
    expect(
      tester.getRect(_legend).left,
      greaterThanOrEqualTo(tester.getRect(_readout).right),
    );
  });

  testWidgets('the readout still shows the bodies at the pointer', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1200, 1000));
    expect(find.byKey(const ValueKey(Body.sun)), findsOneWidget);
    expect(find.byKey(const ValueKey(Body.moon)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
