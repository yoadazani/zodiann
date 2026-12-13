import 'dart:math' as math;

import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show CompassDirection;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');
const _locales = [_en, _he];
const _band = 24.0;
const _child = ValueKey('child');

/// The four labelled edges.
const _edges = [
  CompassDirection.west,
  CompassDirection.north,
  CompassDirection.east,
  CompassDirection.south,
];

const _texts = {
  'en': ['0° W', '90° N', '180° E', '270° S'],
  'he': ['0° מע׳', '90° צפ׳', '180° מז׳', '270° דר׳'],
};

const _spoken = {
  'en': ['0° west', '90° north', '180° east', '270° south'],
  'he': ['0° מערב', '90° צפון', '180° מזרח', '270° דרום'],
};

Future<void> _pump(
  WidgetTester tester,
  Locale locale, {
  Size child = const Size(300, 200),
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1,
}) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: SquareAxisFrame(
          child: SizedBox(
            key: _child,
            width: child.width,
            height: child.height,
          ),
        ),
      ),
    ),
    locale: locale,
    themeMode: themeMode,
  );
  await tester.pumpAndSettle();
}

Finder _bandOf(CompassDirection edge) => find.byKey(ValueKey(edge));

Finder _textOf(CompassDirection edge) =>
    find.descendant(of: _bandOf(edge), matching: find.byType(RichText));

Rect _frame(WidgetTester tester) =>
    tester.getRect(find.byType(SquareAxisFrame));

/// The band of each edge around the child's rect [c], in [_edges]' order.
List<Rect> _bands(Rect c) => [
  Rect.fromLTRB(c.left - _band, c.top, c.left, c.bottom),
  Rect.fromLTRB(c.left, c.top - _band, c.right, c.top),
  Rect.fromLTRB(c.right, c.top, c.right + _band, c.bottom),
  Rect.fromLTRB(c.left, c.bottom, c.right, c.bottom + _band),
];

/// Every label lies inside its band and its glyphs fit its box. The band's
/// tight constraints keep the box inside even when the text overflows, so the
/// intrinsic sizes are what show an overflow.
void _expectFits(WidgetTester tester) {
  final bands = _bands(tester.getRect(find.byKey(_child)));
  for (final (i, edge) in _edges.indexed) {
    final text = tester.getRect(_textOf(edge));
    expect(
      bands[i].inflate(0.01).expandToInclude(text),
      bands[i].inflate(0.01),
      reason: edge.name,
    );
    final p = tester.renderObject<RenderParagraph>(_textOf(edge));
    expect(
      p.getMaxIntrinsicWidth(double.infinity),
      lessThanOrEqualTo(p.size.width + 0.01),
      reason: edge.name,
    );
    expect(
      p.getMaxIntrinsicHeight(double.infinity),
      lessThanOrEqualTo(p.size.height + 0.01),
      reason: edge.name,
    );
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('each label is on its physical edge', (tester) async {
    for (final locale in _locales) {
      await _pump(tester, locale);
      final child = tester.getRect(find.byKey(_child));
      expect(_frame(tester), child.inflate(_band), reason: '$locale');
      final bands = _bands(child);
      for (final (i, edge) in _edges.indexed) {
        final reason = '$locale ${edge.name}';
        expect(tester.getRect(_bandOf(edge)), bands[i], reason: reason);
        final center = tester.getRect(_textOf(edge)).center;
        expect(center.dx, moreOrLessEquals(bands[i].center.dx, epsilon: 0.5));
        expect(center.dy, moreOrLessEquals(bands[i].center.dy, epsilon: 0.5));
      }
    }
  });

  testWidgets('west reads upwards, east downwards', (tester) async {
    for (final locale in _locales) {
      await _pump(tester, locale);
      Finder turned(CompassDirection edge) => find.descendant(
        of: _bandOf(edge),
        matching: find.byType(RotatedBox),
      );
      int turns(CompassDirection edge) =>
          tester.widget<RotatedBox>(turned(edge)).quarterTurns;
      expect(turns(CompassDirection.west), 3, reason: '$locale');
      expect(turns(CompassDirection.east), 1, reason: '$locale');
      expect(turned(CompassDirection.north), findsNothing);
      expect(turned(CompassDirection.south), findsNothing);
    }
  });

  testWidgets('degree then letter', (tester) async {
    for (final locale in _locales) {
      await _pump(tester, locale);
      final expected = _texts[locale.languageCode]!;
      for (final (i, edge) in _edges.indexed) {
        expect(
          tester.widget<RichText>(_textOf(edge)).text.toPlainText(),
          expected[i],
          reason: '$locale ${edge.name}',
        );
      }
      // "90° " is four characters; the letter follows it on screen too.
      final p = tester.renderObject<RenderParagraph>(
        _textOf(CompassDirection.north),
      );
      double left(int at) => p
          .getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + 1),
          )
          .single
          .left;
      expect(left(0), lessThan(left(4)), reason: '$locale');
    }
  });

  testWidgets('colours, size and weights', (tester) async {
    for (final themeMode in [ThemeMode.dark, ThemeMode.light]) {
      await _pump(tester, _en, themeMode: themeMode);
      final theme = Theme.of(tester.element(find.byType(SquareAxisFrame)));
      final axis = theme.extension<SquareColors>()!.axis;
      final text3 = theme.extension<ZodiannSurfaces>()!.text3;
      final outer =
          tester.widget<RichText>(_textOf(CompassDirection.north)).text
              as TextSpan;
      expect(outer.style!.fontSize, 11);
      expect(outer.style!.color, text3);
      expect(outer.style!.fontWeight, FontWeight.w400);
      final spans = (outer.children!.single as TextSpan).children!
          .cast<TextSpan>();
      expect(spans.first.style!.color, axis, reason: '$themeMode');
      expect(spans.first.style!.fontWeight, FontWeight.w500);
      expect(spans.last.style, isNull);
    }
  });

  testWidgets('screen readers hear the direction', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final locale in _locales) {
      await _pump(tester, locale);
      for (final label in _spoken[locale.languageCode]!) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
    }
    semantics.dispose();
  });

  testWidgets('large text keeps the band', (tester) async {
    for (final locale in _locales) {
      await _pump(tester, locale, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(
        _frame(tester),
        tester.getRect(find.byKey(_child)).inflate(_band),
      );
      for (final edge in _edges) {
        final text = tester.widget<RichText>(_textOf(edge));
        expect(text.textScaler.scale(11), 16.5);
      }
      _expectFits(tester);
    }
  });

  testWidgets('the smallest square holds its labels', (tester) async {
    await _pump(tester, _he, child: const Size(118, 118), textScale: 2);
    expect(tester.takeException(), isNull);
    _expectFits(tester);
  });

  // NFR-X5. The square sits on a panel, whose colour is `surface`.
  test('contrast on the panel', () {
    for (final theme in [ZodiannTheme.graphite, ZodiannTheme.porcelain]) {
      final surfaces = theme.extension<ZodiannSurfaces>()!;
      for (final color in [
        theme.extension<SquareColors>()!.axis,
        surfaces.text3,
      ]) {
        expect(
          _contrast(color, surfaces.surface),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} $color',
        );
      }
    }
  });
}
