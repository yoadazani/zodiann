import 'dart:io';
import 'dart:ui' as ui;

import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_wheel_fonts.dart';
import '../support/readout_harness.dart';

const _bodies = {Body.sun: 227.05, Body.moon: 228.69, Body.mercury: 216.20};

final _degree = find.byKey(const ValueKey('readout-degree'));
final _glyph = find.byKey(const ValueKey('readout-glyph'));
final _sign = find.byKey(const ValueKey('readout-sign'));

Finder _chip(Body body) => find.byKey(ValueKey(body));

Text _text(WidgetTester tester, Finder finder) => tester.widget<Text>(finder);

String _data(WidgetTester tester, Finder finder) => _text(tester, finder).data!;

/// The strings of [body]'s chip: glyph, name, position.
List<String> _chipStrings(WidgetTester tester, Body body) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: _chip(body), matching: find.byType(Text)),
  ))
    text.data!,
];

List<Body> _shown() => [
  for (final body in Body.values)
    if (_chip(body).evaluate().isNotEmpty) body,
];

/// Whether two widgets share a line.
bool _sameLine(WidgetTester tester, Finder a, Finder b) {
  final first = tester.getRect(a);
  final second = tester.getRect(b);
  return first.top < second.bottom && second.top < first.bottom;
}

void _expectInside(WidgetTester tester, List<Finder> parts) {
  final readout = tester.getRect(find.byType(UnderPointerReadout));
  for (final part in parts) {
    final rect = tester.getRect(part);
    expect(
      rect.left,
      greaterThanOrEqualTo(readout.left - 0.01),
      reason: '$part',
    );
    expect(
      rect.right,
      lessThanOrEqualTo(readout.right + 0.01),
      reason: '$part',
    );
  }
}

final class _Observer extends ProviderObserver {
  final added = <Object>[];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    added.add(context.provider);
  }
}

void main() {
  setUpAll(() async {
    await loadWheelGlyphFonts();
    // Regular and SemiBold, then Light: real widths, bold ones included.
    await loadWheelBodyFonts();
    await loadWheelLightFonts();
  });

  testWidgets('reads the position under the pointer', (tester) async {
    await pumpReadout(tester, longitudes: _bodies, pointer: 228);
    expect(_data(tester, _degree), '18°00′');
    expect(_data(tester, _glyph), ZodiannGlyphs.signs[7]);
    expect(_data(tester, _sign), 'Scorpio');
    expect(find.text('Under the pointer'), findsOneWidget);
    expect(find.text('Within 3° of the pointer'), findsOneWidget);
  });

  testWidgets('lists the bodies within 3 degrees', (tester) async {
    await pumpReadout(tester, longitudes: _bodies, pointer: 228);
    expect(_shown(), [Body.sun, Body.moon]);
    expect(_chipStrings(tester, Body.sun), [
      ZodiannGlyphs.body(Body.sun),
      'Sun',
      '17°03′',
    ]);
    expect(_chipStrings(tester, Body.moon), [
      ZodiannGlyphs.body(Body.moon),
      'Moon',
      '18°41′',
    ]);
    expect(
      tester.getRect(_chip(Body.sun)).left,
      lessThan(tester.getRect(_chip(Body.moon)).left),
    );
  });

  testWidgets('updates as the pointer longitude changes', (tester) async {
    await pumpReadout(tester, longitudes: _bodies, pointer: 228);
    await setPointer(tester, 216);
    expect(_data(tester, _degree), '6°00′');
    expect(_shown(), [Body.mercury]);
    expect(_chipStrings(tester, Body.mercury).last, '6°11′');
    await setPointer(tester, 100);
    expect(_data(tester, _degree), '10°00′');
    expect(_data(tester, _sign), 'Cancer');
    expect(_shown(), isEmpty);
  });

  testWidgets('a chip comes and goes at the 3 degree line', (tester) async {
    await pumpReadout(tester, longitudes: {Body.moon: 103}, pointer: 100);
    expect(_shown(), [Body.moon]);
    await setPointer(tester, 99.999);
    expect(_shown(), isEmpty);
    await setPointer(tester, 100);
    expect(_shown(), [Body.moon]);
  });

  testWidgets('updates when the longitudes change', (tester) async {
    await pumpReadout(tester, longitudes: _bodies, pointer: 228);
    await pumpReadout(
      tester,
      longitudes: {..._bodies, Body.moon: 250},
      pointer: 228,
    );
    expect(_shown(), [Body.sun]);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('keeps its height with no chip, at scale $scale', (
      tester,
    ) async {
      await pumpReadout(
        tester,
        longitudes: {Body.sun: 227},
        pointer: 227,
        textScale: scale,
      );
      final withChip = tester.getSize(find.byType(UnderPointerReadout)).height;
      await setPointer(tester, 100);
      expect(_shown(), isEmpty);
      expect(tester.getSize(find.byType(UnderPointerReadout)).height, withChip);
    });
  }

  testWidgets('a screen reader hears no hidden chip', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReadout(tester, longitudes: _bodies, pointer: 100);
    expect(find.bySemanticsLabel(RegExp('Sun')), findsNothing);
    // Positive control: the same finder sees a shown chip.
    await setPointer(tester, 227);
    expect(find.bySemanticsLabel(RegExp('Sun')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a chip is one node, without the glyphs', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpReadout(tester, longitudes: _bodies, pointer: 227);
    final label = tester
        .getSemantics(find.bySemanticsLabel(RegExp('Sun')))
        .label;
    expect(label, contains('Sun'));
    expect(label, contains('17°03′'));
    expect(label, isNot(contains(ZodiannGlyphs.body(Body.sun))));
    expect(find.bySemanticsLabel(RegExp(ZodiannGlyphs.signs[7])), findsNothing);
    semantics.dispose();
  });

  testWidgets('rounds down at a sign boundary', (tester) async {
    await pumpReadout(tester, pointer: 29.9999999);
    expect(_data(tester, _degree), '29°59′');
    expect(_data(tester, _sign), 'Aries');
  });

  for (final (width, degree, name) in [
    (1100.0, 44.0, 26.0),
    (1099.0, 38.0, 26.0),
    (700.0, 38.0, 26.0),
    (699.0, 34.0, 20.0),
  ]) {
    testWidgets('sizes at a view $width wide', (tester) async {
      await pumpReadout(tester, size: Size(width, 1000));
      expect(_text(tester, _degree).style!.fontSize, degree);
      expect(_text(tester, _degree).style!.fontWeight, FontWeight.w300);
      expect(_text(tester, _sign).style!.fontSize, name);
      expect(_text(tester, _glyph).style!.fontSize, 30);
    });
  }

  testWidgets('the view picks the size, not the box', (tester) async {
    await pumpReadout(tester, size: const Size(1099, 1000), boxWidth: 250);
    expect(_text(tester, _degree).style!.fontSize, 38);
  });

  testWidgets('wraps the sign under the degree when narrow', (tester) async {
    await pumpReadout(
      tester,
      size: const Size(900, 1000),
      boxWidth: 201,
      pointer: 257.05,
    );
    expect(
      tester.getRect(_sign).top,
      greaterThanOrEqualTo(tester.getRect(_degree).bottom),
    );
    expect(_sameLine(tester, _glyph, _sign), isTrue);
    // The degree keeps its size.
    expect(
      tester.getRect(_degree).width,
      closeTo(tester.getSize(_degree).width, 0.01),
    );
    expect(tester.takeException(), isNull);

    await pumpReadout(tester, pointer: 257.05);
    expect(_sameLine(tester, _degree, _glyph), isTrue);
    expect(_sameLine(tester, _degree, _sign), isTrue);
  });

  testWidgets('wraps under bold text', (tester) async {
    Future<bool> oneLine({required bool bold}) async {
      await pumpReadout(
        tester,
        size: const Size(900, 1000),
        boxWidth: 250,
        pointer: 228,
        boldText: bold,
      );
      expect(tester.takeException(), isNull);
      return _sameLine(tester, _degree, _sign);
    }

    expect(await oneLine(bold: false), isTrue);
    expect(await oneLine(bold: true), isFalse);
  });

  for (final language in ['en', 'he']) {
    testWidgets('scales a line that cannot fit ($language)', (tester) async {
      await pumpReadout(
        tester,
        size: const Size(900, 1000),
        boxWidth: 201,
        textScale: 2,
        longitudes: {Body.mercury: 257.05},
        pointer: 257.05,
        locale: Locale(language),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_degree).width,
        lessThan(tester.getSize(_degree).width),
      );
      _expectInside(tester, [_degree, _glyph, _sign, _chip(Body.mercury)]);
    });

    testWidgets('320 wide at text scale 2.0 ($language)', (tester) async {
      await pumpReadout(
        tester,
        size: const Size(320, 800),
        textScale: 2,
        longitudes: _bodies,
        pointer: 228,
        locale: Locale(language),
      );
      expect(tester.takeException(), isNull);
      // One line: the number never breaks.
      expect(tester.getSize(_degree).height, lessThan(34 * 2 * 1.5));
      _expectInside(tester, [_degree, _glyph, _sign]);
    });
  }

  for (final (name, theme, brightness) in [
    ('graphite', ZodiannTheme.graphite, Brightness.dark),
    ('porcelain', ZodiannTheme.porcelain, Brightness.light),
  ]) {
    testWidgets('$name colours', (tester) async {
      final zodiac = theme.extension<ZodiacColors>()!;
      final surfaces = theme.extension<ZodiannSurfaces>()!;
      await pumpReadout(
        tester,
        longitudes: _bodies,
        pointer: 228,
        brightness: brightness,
      );
      expect(_text(tester, _glyph).style!.color, zodiac.water);
      expect(_text(tester, _sign).style!.color, surfaces.text2);
      final glyph = find.descendant(
        of: _chip(Body.sun),
        matching: find.text(ZodiannGlyphs.body(Body.sun)),
      );
      expect(
        _text(tester, glyph).style!.color,
        theme.extension<BodyColors>()!.sun,
      );
      final box =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: _chip(Body.sun),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(box.color, surfaces.bgRaised);
      expect((box.border! as Border).top.color, surfaces.line);
      expect((box.border! as Border).top.width, 1);
      expect(tester.getSize(_chip(Body.sun)).height, 32);

      await setPointer(tester, 5);
      expect(_text(tester, _glyph).style!.color, zodiac.fire);
    });
  }

  testWidgets('Hebrew reads right to left, with the digits unchanged', (
    tester,
  ) async {
    await pumpReadout(
      tester,
      longitudes: _bodies,
      pointer: 227.05,
      locale: const Locale('he'),
    );
    expect(find.text('מתחת למחוג'), findsOneWidget);
    expect(find.text('בטווח 3° מהמחוג'), findsOneWidget);
    expect(_data(tester, _sign), 'עקרב');
    expect(_chipStrings(tester, Body.sun)[1], 'שמש');
    expect(_data(tester, _degree), '17°03′');
    expect(_text(tester, _degree).textDirection, TextDirection.ltr);
    final position = find.descendant(
      of: _chip(Body.sun),
      matching: find.text('17°03′'),
    );
    expect(_text(tester, position).textDirection, TextDirection.ltr);
    expect(
      tester.getRect(_degree).left,
      greaterThan(tester.getRect(_sign).right),
    );
    expect(
      tester.getRect(_chip(Body.sun)).left,
      greaterThan(tester.getRect(_chip(Body.moon)).right),
    );
  });

  testWidgets('all 11 bodies together wrap, and none is dropped', (
    tester,
  ) async {
    await pumpReadout(
      tester,
      size: const Size(360, 1200),
      longitudes: {for (final body in Body.values) body: 100},
      pointer: 100,
    );
    expect(tester.takeException(), isNull);
    expect(_shown(), Body.values);
    final tops = {
      for (final body in Body.values) tester.getRect(_chip(body)).top,
    };
    expect(tops.length, greaterThan(1));
  });

  // ☉ comes from a fallback font: without a strut it takes that font's
  // metrics and sits well above the other glyphs (as in ZOD-WHL-004).
  testWidgets('chip glyphs from either font are centred alike', (tester) async {
    const size = Size(600, 200);
    await pumpReadout(tester, size: size, longitudes: _bodies, pointer: 227.05);
    final pixels = (await tester.runAsync(() async {
      final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & size);
      return image.toByteData();
    }))!;

    /// The glyph ink's vertical centre, relative to its chip's.
    double offsetOf(Body body) {
      final box = tester.getRect(
        find.descendant(
          of: _chip(body),
          matching: find.text(ZodiannGlyphs.body(body)),
        ),
      );
      final chip = tester.getRect(_chip(body));
      int at(int x, int y) => pixels.getUint8((y * 600 + x) * 4);
      final fill = at(chip.left.ceil() + 4, chip.center.dy.round());
      double? top;
      var bottom = 0.0;
      for (var y = chip.top.ceil() + 2; y < chip.bottom.floor() - 2; y++) {
        for (var x = box.left.floor(); x < box.right.ceil(); x++) {
          if ((at(x, y) - fill).abs() < 40) continue;
          top ??= y.toDouble();
          bottom = y + 1;
        }
      }
      return (top! + bottom) / 2 - chip.center.dy;
    }

    expect(offsetOf(Body.sun), closeTo(offsetOf(Body.moon), 1.5));
  });

  // A name cut to "Mo…" is useless to the very reader who enlarged the text.
  for (final language in ['en', 'he']) {
    testWidgets('no chip cuts or splits a body name ($language)', (
      tester,
    ) async {
      await pumpReadout(
        tester,
        size: const Size(900, 2000),
        boxWidth: 201,
        textScale: 2,
        boldText: true,
        longitudes: {for (final body in Body.values) body: 100},
        pointer: 100,
        locale: Locale(language),
      );
      expect(tester.takeException(), isNull);
      for (final body in Body.values) {
        final name = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find
                .descendant(of: _chip(body), matching: find.byType(Text))
                .at(1),
            matching: find.byType(RichText),
          ),
        );
        expect(name.didExceedMaxLines, isFalse, reason: body.name);
        // At least as wide as its longest word, so no word is split.
        expect(
          name.size.width,
          greaterThanOrEqualTo(
            name.getMinIntrinsicWidth(double.infinity) - 0.5,
          ),
          reason: body.name,
        );
        _expectInside(tester, [_chip(body)]);
      }
    });
  }

  testWidgets('adds no provider of its own (ARCH-3)', (tester) async {
    final observer = _Observer();
    await pumpReadout(tester, longitudes: _bodies, observers: [observer]);
    expect(
      observer.added.where(
        (p) =>
            p != wheelClockProvider &&
            p != wheelTimeZoneProvider &&
            p != wheelEphemerisProvider &&
            p != wheelRestoreProvider,
      ),
      [wheelStateProvider],
      reason: 'one state provider, plus the injected clock, zone and ephemeris source',
    );
  });

  // A visual check, not an assertion: set WHEEL_PNG_DIR to write the images.
  final dir = Platform.environment['WHEEL_PNG_DIR'];
  for (final (name, size, locale) in [
    ('desktop_en', const Size(1200, 200), const Locale('en')),
    ('desktop_he', const Size(1200, 200), const Locale('he')),
    ('phone_he', const Size(390, 200), const Locale('he')),
  ]) {
    testWidgets('render check: readout $name', skip: dir == null, (
      tester,
    ) async {
      await pumpReadout(
        tester,
        size: size,
        longitudes: _bodies,
        pointer: 227.05,
        locale: locale,
      );
      await tester.runAsync(() async {
        final layer =
            tester.binding.renderViews.first.debugLayer! as OffsetLayer;
        final image = await layer.toImage(Offset.zero & size);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/readout_$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
