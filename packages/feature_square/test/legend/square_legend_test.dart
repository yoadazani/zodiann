import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');

const _ids = ['axis', 'diagonal', 'eighth', 'center', 'today', 'selected'];

/// The first and last characters of a left-to-right isolate.
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);

Finder _item(String id) => find.byKey(ValueKey('square-legend-$id'));
Finder _swatch(String id) => find.byKey(ValueKey('square-legend-$id-swatch'));
final _rule = find.byKey(const ValueKey('square-legend-rule'));

Finder _topLine = find.descendant(
  of: find.byType(SquareLegend),
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).border is Border &&
        ((w.decoration as BoxDecoration).border! as Border).top.width > 0,
  ),
);

Rect _rect(WidgetTester tester, Finder finder) => tester.getRect(finder);

ThemeData _theme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SquareLegend)));

Text _text(WidgetTester tester, Finder of, String contains) => tester.widget(
  find.descendant(of: of, matching: find.textContaining(contains)),
);

const _boundary = ValueKey('boundary');

Future<void> _pumpLegend(
  WidgetTester tester, {
  Size size = const Size(1200, 800),
  Locale locale = _en,
  ThemeMode themeMode = ThemeMode.dark,
  Widget child = const SquareLegend(),
}) => pumpSquare(
  tester,
  RepaintBoundary(key: _boundary, child: child),
  size: size,
  locale: locale,
  themeMode: themeMode,
);

void main() {
  setUpAll(loadCellFonts);

  testWidgets('six items in the kit\'s order', (tester) async {
    await _pumpLegend(tester);
    final lefts = [for (final id in _ids) _rect(tester, _item(id)).left];
    expect(lefts, [...lefts]..sort());
    expect(lefts.toSet(), hasLength(6));
  });

  testWidgets('Hebrew starts at the right', (tester) async {
    await _pumpLegend(tester, locale: _he);
    final lefts = [for (final id in _ids) _rect(tester, _item(id)).left];
    expect(lefts, [...lefts]..sort((a, b) => b.compareTo(a)));
    expect(lefts.toSet(), hasLength(6));
  });

  for (final themeMode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('swatches carry the design\'s colours, ${themeMode.name}', (
      tester,
    ) async {
      await _pumpLegend(tester, themeMode: themeMode);
      final colors = _theme(tester).extension<SquareColors>()!;
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_boundary),
      );
      final (data, width) = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return (bytes!, width);
      }))!;
      final origin = _rect(tester, find.byKey(_boundary)).topLeft;
      int pixel(String id, int x, int y) {
        final at = _rect(tester, _swatch(id)).topLeft - origin;
        final i = ((at.dy.round() + y) * width + at.dx.round() + x) * 4;
        return (data.getUint8(i) << 16) |
            (data.getUint8(i + 1) << 8) |
            data.getUint8(i + 2);
      }

      void expectToken(String id, int x, int y, String token) {
        expect(
          pixel(id, x, y),
          colors.tokens[token]!.toARGB32() & 0xFFFFFF,
          reason: '$id ($x, $y) $token',
        );
      }

      expectToken('axis', 4, 4, 'axis-fill');
      expectToken('diagonal', 4, 4, 'diag-fill');
      expectToken('eighth', 4, 4, 'eighth-fill');
      expectToken('eighth', 11, 11, 'eighth-fill');
      expectToken('center', 1, 11, 'center');
      expectToken('center', 3, 11, 'cell-fill');
      expectToken('today', 1, 11, 'today');
      expectToken('today', 3, 11, 'cell-fill');
      expectToken('selected', 1, 11, 'sel-outer');
      expectToken('selected', 3, 11, 'sel-inner');
      expectToken('selected', 11, 11, 'cell-fill');
    });
  }

  testWidgets('marks', (tester) async {
    await _pumpLegend(tester);
    final colors = _theme(tester).extension<SquareColors>()!;
    for (final (id, mark, ink) in [
      ('axis', '+', colors.axisInk),
      ('diagonal', '×', colors.diagInk),
    ]) {
      final text = _text(tester, _swatch(id), mark);
      expect(text.data, mark);
      expect(text.style!.color, ink);
      expect(text.style!.fontSize, 11);
      expect(text.style!.fontWeight, FontWeight.w600);
    }
    for (final id in ['eighth', 'center', 'today', 'selected']) {
      expect(
        find.descendant(of: _swatch(id), matching: find.byType(Text)),
        findsNothing,
        reason: id,
      );
    }
  });

  testWidgets('text styles', (tester) async {
    await _pumpLegend(tester);
    final surfaces = _theme(tester).extension<ZodiannSurfaces>()!;
    final l10n = lookupZodiannLocalizations(_en);
    void expectStyle(Text text, double size, FontWeight weight, Color color) {
      expect(text.style!.fontSize, size, reason: text.data);
      expect(text.style!.fontWeight, weight, reason: text.data);
      expect(text.style!.color, color, reason: text.data);
    }

    for (final (id, name) in [
      ('axis', l10n.squareLegendAxis),
      ('diagonal', l10n.squareLegendDiagonal),
      ('eighth', l10n.squareLegendEighth),
    ]) {
      expectStyle(
        _text(tester, _item(id), name),
        13,
        FontWeight.w500,
        surfaces.text,
      );
    }
    for (final (id, name) in [
      ('center', l10n.squareLegendCenter),
      ('today', l10n.squareLegendToday),
      ('selected', l10n.squareLegendSelected),
    ]) {
      expectStyle(
        _text(tester, _item(id), name),
        13,
        FontWeight.w400,
        surfaces.text2,
      );
    }
    for (final (id, angles) in [
      ('axis', l10n.squareLegendAxisAngles),
      ('diagonal', l10n.squareLegendDiagonalAngles),
      ('eighth', l10n.squareLegendEighthAngles),
    ]) {
      expectStyle(
        _text(tester, _item(id), angles),
        13,
        FontWeight.w400,
        surfaces.text2,
      );
    }
    expectStyle(
      tester.widget<Text>(_rule),
      12,
      FontWeight.w400,
      surfaces.text2,
    );
  });

  for (final locale in [_en, _he]) {
    testWidgets('angle lists are isolated, ${locale.languageCode}', (
      tester,
    ) async {
      await _pumpLegend(tester, locale: locale);
      final l10n = lookupZodiannLocalizations(locale);
      for (final (id, angles) in [
        ('axis', l10n.squareLegendAxisAngles),
        ('diagonal', l10n.squareLegendDiagonalAngles),
      ]) {
        expect(_text(tester, _item(id), angles).data, '$_lri$angles$_pdi');
      }
      expect(
        _text(tester, _item('eighth'), l10n.squareLegendEighthAngles).data,
        l10n.squareLegendEighthAngles,
      );
      // English is drawn as written; the Hebrew rule is isolated at render time
      // (ZOD-L10-006, pinned exactly in square_legend_bidi_test.dart).
      final rule = tester.widget<Text>(_rule).data;
      if (locale == _en) {
        expect(rule, l10n.squareLegendAngleRule);
      } else {
        expect(rule, isNot(l10n.squareLegendAngleRule));
        expect(rule, contains(_lri));
      }
    });
  }

  testWidgets('spacing: desktop', (tester) async {
    await _pumpLegend(tester);
    final legend = _rect(tester, find.byType(SquareLegend));
    final line = _rect(tester, _topLine);
    final border =
        (tester.widget<DecoratedBox>(_topLine).decoration as BoxDecoration)
                .border!
            as Border;
    expect(border.top.width, 1);
    expect(
      border.top.color,
      _theme(tester).extension<ZodiannSurfaces>()!.lineSoft,
    );
    expect(line.top, legend.top + 16);
    expect(line.left, legend.left);
    final first = _rect(tester, _item('axis'));
    expect(first.top, line.top + 1 + 16);
    expect(first.left, legend.left);
    expect(_rect(tester, _item('diagonal')).left - first.right, 20);
    expect(_rect(tester, _rule).top - first.bottom, 12);
  });

  testWidgets('spacing: desktop, wrapped', (tester) async {
    await _pumpLegend(
      tester,
      child: const SizedBox(width: 700, child: SquareLegend()),
    );
    final rects = [for (final id in _ids) _rect(tester, _item(id))];
    final firstRun = rects.first;
    final second = rects.firstWhere((r) => r.top > firstRun.top);
    expect(second.top - firstRun.bottom, 12);
  });

  testWidgets('spacing: phone', (tester) async {
    await _pumpLegend(tester, size: const Size(390, 844));
    final legend = _rect(tester, find.byType(SquareLegend));
    expect(legend.width, 390);
    expect(_rect(tester, _topLine).left, 16);
    expect(_rect(tester, _topLine).right, 390 - 16);
    final rects = [for (final id in _ids) _rect(tester, _item(id))];
    final first = rects.first;
    expect(first.left, 16);
    final beside = [
      for (var i = 1; i < rects.length; i++)
        if (rects[i].top == rects[i - 1].top)
          rects[i].left - rects[i - 1].right,
    ];
    expect(beside, isNotEmpty);
    expect(beside, everyElement(moreOrLessEquals(16, epsilon: 0.01)));
    final second = rects.firstWhere((r) => r.top > first.top);
    expect(second.top - first.bottom, 8);
  });

  testWidgets('swatch geometry', (tester) async {
    await _pumpLegend(tester);
    for (final id in _ids) {
      expect(tester.getSize(_swatch(id)), const Size(22, 22), reason: id);
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(of: _swatch(id), matching: find.byType(DecoratedBox))
            .first,
      );
      expect(
        (box.decoration as BoxDecoration).borderRadius,
        ZodiannRadius.legendSwatch,
        reason: id,
      );
      final label = find.descendant(
        of: _item(id),
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.data != '+' && w.data != '×',
        ),
      );
      expect(
        _rect(tester, label.first).left - _rect(tester, _swatch(id)).right,
        8,
        reason: id,
      );
    }
  });

  testWidgets('the swatch is a fixed graphic', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpLegend(tester);
    for (final id in _ids) {
      expect(tester.getSize(_swatch(id)), const Size(22, 22), reason: id);
    }
    for (final (id, mark) in [('axis', '+'), ('diagonal', '×')]) {
      expect(_text(tester, _swatch(id), mark).textScaler, TextScaler.noScaling);
    }
  });

  for (final width in [390.0, 320.0]) {
    for (final locale in [_en, _he]) {
      testWidgets(
        '200 percent text at ${width.toInt()}, ${locale.languageCode}',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await _pumpLegend(
            tester,
            size: Size(width, 844),
            locale: locale,
            child: const SingleChildScrollView(child: SquareLegend()),
          );
          expect(tester.takeException(), isNull);
          final legend = _rect(tester, find.byType(SquareLegend));
          for (final finder in [..._ids.map(_item), _rule]) {
            final r = _rect(tester, finder);
            expect(
              r.left,
              greaterThanOrEqualTo(legend.left),
              reason: '$finder',
            );
            expect(r.right, lessThanOrEqualTo(legend.right), reason: '$finder');
          }
        },
      );
    }
  }

  testWidgets('screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpLegend(tester);
    final l10n = lookupZodiannLocalizations(_en);
    for (final (id, parts) in [
      ('axis', [l10n.squareLegendAxis, l10n.squareLegendAxisAngles]),
      (
        'diagonal',
        [l10n.squareLegendDiagonal, l10n.squareLegendDiagonalAngles],
      ),
      ('eighth', [l10n.squareLegendEighth, l10n.squareLegendEighthAngles]),
      ('center', [l10n.squareLegendCenter]),
      ('today', [l10n.squareLegendToday]),
      ('selected', [l10n.squareLegendSelected]),
    ]) {
      final node = tester.getSemantics(_item(id));
      for (final part in parts) {
        expect(node.label, contains(part), reason: id);
      }
      expect(node.label, isNot(contains('+')), reason: id);
      expect(node.label, isNot(contains('×')), reason: id);
      expect(node.childrenCount, 0, reason: id);
    }
    expect(tester.getSemantics(_rule).label, l10n.squareLegendAngleRule);
    semantics.dispose();
  });
}
