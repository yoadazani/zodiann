import 'package:astro_core/astro_core.dart' show AspectKind;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/readout_harness.dart';

const _ids = ['conj', 'soft', 'hard'];

Finder _row(String id) => find.byKey(ValueKey('aspect-legend-$id'));
Finder _swatch(String id) => find.byKey(ValueKey('aspect-legend-$id-swatch'));
Finder _label(String id) => find.byKey(ValueKey('aspect-legend-$id-text'));

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 1000),
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  bool boldText = false,
  double? boxWidth,
}) => pumpReadout(
  tester,
  size: size,
  boxWidth: boxWidth,
  locale: locale,
  brightness: brightness,
  textScale: textScale,
  boldText: boldText,
  child: () => const AspectLegend(),
);

AspectColors _colors(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AspectLegend)))
        .extension<AspectColors>()!;

Color _swatchColor(WidgetTester tester, String id) {
  final box = tester.widget<ColoredBox>(
    find.descendant(of: _swatch(id), matching: find.byType(ColoredBox)),
  );
  return box.color;
}

String _text(WidgetTester tester, String id) =>
    tester.widget<Text>(_label(id)).data!;

void main() {
  setUpAll(loadWheelTextFonts);

  group('copy', () {
    testWidgets('English names the three colours', (tester) async {
      await _pump(tester);
      expect(_text(tester, 'conj'), 'Conjunction');
      expect(_text(tester, 'soft'), 'Sextile, Trine');
      expect(_text(tester, 'hard'), 'Square, Opposition');
    });

    testWidgets('Hebrew names the three colours', (tester) async {
      await _pump(tester, locale: const Locale('he'));
      expect(_text(tester, 'conj'), 'צמידות');
      expect(_text(tester, 'soft'), 'סקסטייל, טריין');
      expect(_text(tester, 'hard'), 'ריבוע, אופוזיציה');
    });
  });

  group('swatches', () {
    for (final brightness in Brightness.values) {
      testWidgets('use the chord colours in ${brightness.name}', (
        tester,
      ) async {
        await _pump(tester, brightness: brightness);
        final colors = _colors(tester);
        expect(
          _swatchColor(tester, 'conj'),
          colors.colorFor(AspectKind.conjunction),
        );
        expect(
          _swatchColor(tester, 'soft'),
          colors.colorFor(AspectKind.sextile),
        );
        expect(_swatchColor(tester, 'soft'), colors.colorFor(AspectKind.trine));
        expect(
          _swatchColor(tester, 'hard'),
          colors.colorFor(AspectKind.square),
        );
        expect(
          _swatchColor(tester, 'hard'),
          colors.colorFor(AspectKind.opposition),
        );
      });
    }

    testWidgets('are an 18 by 2 line', (tester) async {
      await _pump(tester);
      for (final id in _ids) {
        final size = tester.getSize(_swatch(id));
        expect(size.width, ZodiannSize.aspectLegendSwatchWidth);
        expect(size.height, ZodiannSize.aspectLegendSwatchStroke);
      }
    });
  });

  testWidgets(
    'the text is 12 px, weight 400, text-2, on one line when it fits',
    (tester) async {
      await _pump(tester);
      final surfaces = Theme.of(tester.element(find.byType(AspectLegend)))
          .extension<ZodiannSurfaces>()!;
      for (final id in _ids) {
        final text = tester.widget<Text>(_label(id));
        expect(text.style!.fontSize, 12);
        expect(text.style!.fontWeight, FontWeight.w400);
        expect(text.style!.color, surfaces.text2);
        expect(tester.getSize(_row(id)).height, lessThan(20), reason: id);
      }
    },
  );

  group('layout', () {
    for (final width in [1200.0, 900.0]) {
      testWidgets('stacks the rows at $width', (tester) async {
        await _pump(tester, size: Size(width, 1000));
        final rects = [for (final id in _ids) tester.getRect(_row(id))];
        for (final rect in rects) {
          expect(rect.left, rects.first.left);
        }
        for (var i = 1; i < rects.length; i++) {
          expect(
            rects[i].top - rects[i - 1].bottom,
            moreOrLessEquals(ZodiannSize.aspectLegendGap, epsilon: 0.01),
          );
        }
        // One row per swatch: the swatch is at the row's start, level with
        // its text, 8 px before it.
        for (final id in _ids) {
          final swatch = tester.getRect(_swatch(id));
          final label = tester.getRect(_label(id));
          expect(swatch.left, tester.getRect(_row(id)).left);
          expect(
            label.left - swatch.right,
            moreOrLessEquals(ZodiannSpace.s2, epsilon: 0.01),
          );
          expect(
            swatch.center.dy,
            moreOrLessEquals(label.center.dy, epsilon: 1),
          );
        }
      });
    }

    testWidgets('puts the three rows on one line at 390', (tester) async {
      await _pump(tester, size: const Size(390, 800));
      final rects = [for (final id in _ids) tester.getRect(_row(id))];
      for (final rect in rects) {
        expect(rect.top, rects.first.top);
      }
      expect(rects[0].right, lessThanOrEqualTo(rects[1].left));
      expect(rects[1].right, lessThanOrEqualTo(rects[2].left));
      expect(rects[2].right, lessThanOrEqualTo(390));
      expect(tester.getSize(find.byType(AspectLegend)).width, 390);
    });

    // The real phone panel is 327 px wide (390 less the page gutters and the
    // panel padding). The English labels are longer than the Hebrew ones, so
    // at the phone's usual font scale of 1.1 they only fit one line by
    // shrinking toward the design size; both locales show the one row.
    for (final locale in ['en', 'he']) {
      for (final scale in [1.0, 1.1]) {
        testWidgets('$locale keeps one row in the 327 px phone panel at '
            'font scale $scale', (tester) async {
          await _pump(
            tester,
            size: const Size(390, 800),
            boxWidth: 327,
            locale: Locale(locale),
            textScale: scale,
          );
          final rects = [for (final id in _ids) tester.getRect(_row(id))];
          for (final rect in rects) {
            expect(rect.top, rects.first.top, reason: locale);
          }
          for (final id in _ids) {
            expect(
              tester.getRect(_label(id)).height,
              lessThan(20),
              reason: '$locale $id is one line',
            );
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('never draws the one row below the design size', (
      tester,
    ) async {
      await _pump(
        tester,
        size: const Size(390, 800),
        boxWidth: 327,
        textScale: 1.1,
      );
      for (final id in _ids) {
        final text = tester.widget<Text>(_label(id));
        final scaled = text.textScaler!.scale(12);
        expect(scaled, greaterThanOrEqualTo(12), reason: id);
        expect(scaled, lessThanOrEqualTo(12 * 1.1 + 0.001), reason: id);
      }
    });

    testWidgets('stacks when even the design size does not fit', (
      tester,
    ) async {
      await _pump(
        tester,
        size: const Size(390, 800),
        boxWidth: 300,
        textScale: 1.1,
      );
      expect(
        tester.getRect(_row('hard')).top,
        greaterThan(tester.getRect(_row('conj')).bottom),
      );
    });

    testWidgets('large text still stacks at 390', (tester) async {
      await _pump(tester, size: const Size(390, 800), textScale: 1.5);
      expect(
        tester.getRect(_row('hard')).top,
        greaterThan(tester.getRect(_row('conj')).bottom),
      );
    });

    for (final (width, box, scale) in [
      (900.0, 201.0, 2.0),
      (900.0, 201.0, 3.0),
      (320.0, 288.0, 3.0),
    ]) {
      testWidgets('wraps a stacked label that is wider than its box '
          '($box px at scale $scale)', (tester) async {
        await _pump(
          tester,
          size: Size(width, 800),
          boxWidth: box,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final id in _ids) {
          expect(
            tester.getRect(_label(id)).right,
            lessThanOrEqualTo(box + 0.01),
            reason: id,
          );
        }
      });
    }

    testWidgets('falls back to a column at 320, scale 2.0, bold', (
      tester,
    ) async {
      await _pump(
        tester,
        size: const Size(320, 800),
        textScale: 2,
        boldText: true,
      );
      final legend = tester.getRect(find.byType(AspectLegend));
      final rects = [for (final id in _ids) tester.getRect(_row(id))];
      expect(rects[1].top, greaterThanOrEqualTo(rects[0].bottom));
      expect(rects[2].top, greaterThanOrEqualTo(rects[1].bottom));
      for (final id in _ids) {
        final label = tester.getRect(_label(id));
        expect(label.right, lessThanOrEqualTo(legend.right + 0.01), reason: id);
        expect(
          label.left,
          greaterThanOrEqualTo(legend.left - 0.01),
          reason: id,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Hebrew at 390 puts the conjunction column at the right', (
      tester,
    ) async {
      await _pump(
        tester,
        size: const Size(390, 800),
        locale: const Locale('he'),
      );
      final conj = tester.getRect(_row('conj'));
      final soft = tester.getRect(_row('soft'));
      final hard = tester.getRect(_row('hard'));
      expect(conj.top, soft.top);
      expect(conj.left, greaterThanOrEqualTo(soft.right));
      expect(soft.left, greaterThanOrEqualTo(hard.right));
      expect(conj.right, moreOrLessEquals(390, epsilon: 0.01));
    });

    testWidgets('Hebrew desktop puts each swatch at the right of its text', (
      tester,
    ) async {
      await _pump(tester, locale: const Locale('he'));
      for (final id in _ids) {
        expect(
          tester.getRect(_swatch(id)).left,
          greaterThan(tester.getRect(_label(id)).left),
          reason: id,
        );
      }
    });
  });

  testWidgets(
    'each row is one semantics node (the exact label match fails if the text adds its own)',
    (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      for (final label in [
        'Conjunction',
        'Sextile, Trine',
        'Square, Opposition',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      for (final id in _ids) {
        expect(tester.getSemantics(_row(id)).label, isNotEmpty, reason: id);
      }
      handle.dispose();
    },
  );

  test('the pair string joins two names', () async {
    final en = await ZodiannLocalizations.delegate.load(const Locale('en'));
    final he = await ZodiannLocalizations.delegate.load(const Locale('he'));
    expect(en.aspectLegendPair('A', 'B'), 'A, B');
    expect(he.aspectLegendPair('A', 'B'), 'A, B');
  });
}
