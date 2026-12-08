// ZOD-WHL-021: the crossings as a table (wide) or a two-line list.
import 'dart:math' as math;

import 'package:astro_core/astro_core.dart' show Body, Crossing;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossings_harness.dart';
import '../support/fake_zone.dart';

const _phone = Size(390, 844);

/// Sun reaching 0° Sagittarius at 07:36 in UTC+2.
Crossing _sun([DateTime? at]) => Crossing(
  timeUtc: at ?? DateTime.utc(2026, 11, 22, 5, 36),
  body: Body.sun,
  degree: 240,
  retrograde: false,
);

final _mercury = Crossing(
  timeUtc: DateTime.utc(2026, 12, 4, 17, 5),
  body: Body.mercury,
  degree: 240,
  retrograde: true,
);

final _node = Crossing(
  timeUtc: DateTime.utc(2027, 1, 3, 14, 18),
  body: Body.node,
  degree: 330,
  retrograde: true,
);

List<Crossing> _many(int count) => [
  for (var i = 0; i < count; i++)
    _sun(DateTime.utc(2026, 1, 1).add(Duration(days: i))),
];

Finder _text(String text) => find.textContaining(text, findRichText: true);

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(_text(text).first);

/// Whether the paragraph holding [text] is on one line and not cut.
void _expectWhole(WidgetTester tester, String text) {
  final paragraph = _paragraph(tester, text);
  final length = paragraph.text.toPlainText().length;
  final tops = {
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: length),
    ))
      box.top.round(),
  };
  expect(tops, hasLength(1), reason: '$text breaks');
  expect(paragraph.didExceedMaxLines, isFalse, reason: '$text is cut');
  expect(
    paragraph.size.width,
    greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5),
    reason: '$text is narrower than its content',
  );
}

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

/// The merged semantics of the one row shown.
final _item = find.descendant(
  of: find.byType(WheelCrossingResults),
  matching: find.byType(MergeSemantics),
);

final _fade = find.byKey(WheelCrossingResults.fadeKey);

void main() {
  for (final width in [390.0, 1000.0, 1100.0]) {
    testWidgets('at $width the rows are a two-line list', (tester) async {
      await pumpCrossingResults(tester, [_sun()], window: Size(width, 900));

      expect(find.byType(ZodiannTableHeader), findsNothing);
      expect(find.text('Sun → Sagittarius'), findsOneWidget);
      expect(find.text('0°'), findsOneWidget);
    });
  }

  for (final width in [1101.0, 1440.0]) {
    testWidgets('at $width the rows are a five-column table', (tester) async {
      await pumpCrossingResults(tester, [_sun()], window: Size(width, 900));

      for (final label in [
        'Local date and time',
        'Body',
        'Sign',
        'Degree',
        'Motion',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Sun'), findsOneWidget);
      expect(find.text('Sagittarius'), findsOneWidget);
      expect(find.text('0°'), findsOneWidget);
    });
  }

  for (final window in [_phone, const Size(1440, 900)]) {
    testWidgets('local date and time, English, at ${window.width}', (
      tester,
    ) async {
      await pumpCrossingResults(tester, [_sun()], window: window);

      expect(_text('22/11/2026'), findsOneWidget);
      expect(_text('07:36'), findsOneWidget);
    });

    testWidgets('local date and time, Hebrew, at ${window.width}', (
      tester,
    ) async {
      await pumpCrossingResults(
        tester,
        [_sun()],
        window: window,
        locale: const Locale('he'),
      );

      expect(_text('22.11.2026'), findsOneWidget);
      expect(_text('07:36'), findsOneWidget);
    });
  }

  testWidgets('the Hebrew list joins the names with a left arrow', (
    tester,
  ) async {
    await pumpCrossingResults(
      tester,
      [_sun()],
      window: _phone,
      locale: const Locale('he'),
    );

    expect(find.text('שמש ← קשת'), findsOneWidget);
  });

  testWidgets('in Hebrew the list reads date then time', (tester) async {
    await pumpCrossingResults(
      tester,
      [_sun()],
      window: _phone,
      locale: const Locale('he'),
    );

    expect(
      tester.getTopLeft(_text('22.11.2026')).dx,
      lessThan(tester.getTopLeft(_text('07:36')).dx),
    );
  });

  testWidgets('in Hebrew the table reads date then time', (tester) async {
    await pumpCrossingResults(tester, [_sun()], locale: const Locale('he'));

    final cell = _paragraph(tester, '07:36');
    expect(cell.text.toPlainText(), '22.11.2026  07:36');
    expect(cell.textDirection, TextDirection.ltr);
  });

  testWidgets('each row is shown at its own offset', (tester) async {
    await pumpCrossingResults(tester, [
      _sun(DateTime.utc(2026, 7, 1, 9)),
      _sun(DateTime.utc(2026, 12, 1, 9)),
    ], zone: RuleZone.israel2026());

    expect(_text('12:00'), findsOneWidget);
    expect(_text('11:00'), findsOneWidget);
  });

  testWidgets('the table writes the motion', (tester) async {
    await pumpCrossingResults(tester, [_sun(), _mercury, _node]);

    expect(find.text('Direct'), findsOneWidget);
    expect(_text('${ZodiannGlyphs.retrograde} Retrograde'), findsOneWidget);
    expect(_text('${ZodiannGlyphs.retrograde} Mean'), findsOneWidget);
  });

  testWidgets('the list marks only the retrograde rows', (tester) async {
    await pumpCrossingResults(tester, [
      _sun(),
      _mercury,
      _node,
    ], window: _phone);

    expect(find.text(ZodiannGlyphs.retrograde), findsNWidgets(2));
  });

  testWidgets('the rows keep the given order', (tester) async {
    await pumpCrossingResults(tester, [_node, _sun(), _mercury]);

    double top(String text) => tester.getTopLeft(_text(text)).dy;
    expect(top('03/01/2027'), lessThan(top('22/11/2026')));
    expect(top('22/11/2026'), lessThan(top('04/12/2026')));
  });

  testWidgets('the columns start where the reference has them', (tester) async {
    await pumpCrossingResults(tester, [_sun()], width: 1390, left: 25);

    for (final (label, x) in [
      ('Local date and time', 41.0),
      ('Body', 386.0),
      ('Sign', 678.0),
      ('Degree', 983.0),
      ('Motion', 1160.0),
    ]) {
      expect(
        tester.getTopLeft(find.text(label)).dx,
        closeTo(x, 4),
        reason: label,
      );
    }
  });

  testWidgets('a list row is as high as the kit one', (tester) async {
    await pumpCrossingResults(tester, [_sun(), _mercury], window: _phone);

    final first = tester.getTopLeft(find.text('Sun → Sagittarius')).dy;
    final second = tester.getTopLeft(find.text('Mercury → Sagittarius')).dy;
    expect(second - first, closeTo(61, 3));
  });

  testWidgets('2,500 rows build only what shows, 590 high', (tester) async {
    await pumpCrossingResults(tester, _many(2500));

    expect(tester.getSize(find.byType(WheelCrossingResults)).height, 590);
    expect(find.byType(ZodiannTableRow).evaluate().length, lessThan(40));
  });

  testWidgets('a short table takes only its height and has no fade', (
    tester,
  ) async {
    await pumpCrossingResults(tester, _many(3));

    expect(
      tester.getSize(find.byType(WheelCrossingResults)).height,
      lessThan(590),
    );
    expect(_fade, findsNothing);
  });

  for (final window in [_phone, const Size(1440, 900)]) {
    testWidgets('the fade lasts while rows remain, at ${window.width}', (
      tester,
    ) async {
      await pumpCrossingResults(tester, _many(60), window: window);
      await tester.pump();
      expect(_fade, findsOneWidget);

      _position(tester).jumpTo(_position(tester).maxScrollExtent);
      await tester.pump();
      await tester.pump();
      _position(tester).jumpTo(_position(tester).maxScrollExtent);
      await tester.pump();

      expect(_fade, findsNothing);
      final area = tester.getRect(find.byType(WheelCrossingResults));
      final last = tester.getRect(_text('01/03/2026'));
      expect(last.bottom, lessThanOrEqualTo(area.bottom));
    });
  }

  testWidgets('a drag that starts on the fade scrolls', (tester) async {
    await pumpCrossingResults(tester, _many(60), window: _phone);
    await tester.pump();

    await tester.dragFrom(tester.getCenter(_fade), const Offset(0, -200));
    await tester.pump();

    expect(_position(tester).pixels, greaterThan(100));
  });

  for (final window in [_phone, const Size(1440, 900)]) {
    testWidgets('screen padding adds no gap above the rows at '
        '${window.width}', (tester) async {
      Future<double> firstTop(EdgeInsets padding) async {
        await pumpCrossingResults(
          tester,
          [_sun()],
          window: window,
          padding: padding,
        );
        return tester.getTopLeft(_text('22/11/2026')).dy;
      }

      final plain = await firstTop(EdgeInsets.zero);
      final padded = await firstTop(const EdgeInsets.only(top: 80, bottom: 34));
      expect(padded, plain);
    });

    testWidgets('a row is read as one item at ${window.width}', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCrossingResults(tester, [_mercury], window: window);

      final node = tester.getSemantics(_item);
      for (final part in ['04/12/2026', 'Mercury', 'Retrograde', '0°']) {
        expect(node.getSemanticsData().label, contains(part), reason: part);
      }
      expect(node.getSemanticsData().label, isNot(contains('℞')));
      handle.dispose();
    });
  }

  testWidgets('the list speaks the mark of the node as mean', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCrossingResults(tester, [_node], window: _phone);

    expect(
      tester.getSemantics(_item).getSemanticsData().label,
      contains('Mean'),
    );
    handle.dispose();
  });

  for (final (locale, date) in [
    (const Locale('en'), '04/12/2026'),
    (const Locale('he'), '4.12.2026'),
  ]) {
    testWidgets('320 wide with doubled text keeps the date whole, '
        '${locale.languageCode}', (tester) async {
      await pumpCrossingResults(
        tester,
        [_mercury],
        window: const Size(320, 700),
        locale: locale,
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      _expectWhole(tester, date);
      _expectWhole(tester, '19:05');
      expect(_paragraph(tester, date).textDirection, TextDirection.ltr);
      expect(_paragraph(tester, '0°').textDirection, TextDirection.ltr);
      if (locale.languageCode == 'he') {
        final edge = tester.getRect(_text('←')).right;
        final dateBox = tester.getRect(_text(date));
        final time = tester.getRect(_text('19:05'));
        expect(math.max(dateBox.right, time.right), closeTo(edge, 1));
      }
    });
  }

  testWidgets('a narrow table with doubled text cuts no date', (tester) async {
    await pumpCrossingResults(
      tester,
      [_sun()],
      window: const Size(1101, 800),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    _expectWhole(tester, '22/11/2026');
    _expectWhole(tester, '07:36');
  });

  group('a tap (ZOD-WHL-022)', () {
    for (final window in [_phone, const Size(1440, 900)]) {
      testWidgets('reports the tapped row at ${window.width}', (tester) async {
        final selected = <Crossing>[];
        await pumpCrossingResults(
          tester,
          [_sun(), _mercury, _node],
          window: window,
          onSelected: selected.add,
        );

        await tester.tap(_text('04/12/2026'));
        await tester.pump();

        expect(selected, [_mercury]);
      });

      testWidgets('Enter and Space select a row at ${window.width}', (
        tester,
      ) async {
        final first = _sun();
        final selected = <Crossing>[];
        await pumpCrossingResults(
          tester,
          [first, _mercury],
          window: window,
          onSelected: selected.add,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();

        expect(selected, [first, first]);
      });

      for (final (locale, action) in [
        (const Locale('en'), 'Show on wheel'),
        (const Locale('he'), 'הצגה על הגלגל'),
      ]) {
        testWidgets('a row is a button named "$action" at ${window.width}', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          await pumpCrossingResults(
            tester,
            [_mercury],
            window: window,
            locale: locale,
          );

          final node = tester.getSemantics(_item);
          expect(node, isSemantics(isButton: true, hasTapAction: true));
          expect(node.getSemanticsData().label, contains(action));
          expect(node.getSemanticsData().label, contains('0°'));
          handle.dispose();
        });
      }

      testWidgets('a drag on a row scrolls and selects nothing at '
          '${window.width}', (tester) async {
        final selected = <Crossing>[];
        await pumpCrossingResults(
          tester,
          _many(100),
          window: window,
          onSelected: selected.add,
        );

        await tester.drag(_text('03/01/2026'), const Offset(0, -200));
        await tester.pumpAndSettle();

        expect(_position(tester).pixels, greaterThan(0));
        expect(selected, isEmpty);
      });
    }

    final surfaces = ZodiannTheme.graphite.extension<ZodiannSurfaces>()!;
    final hoverFill = find.byWidgetPredicate(
      (w) => w is ColoredBox && w.color == surfaces.surface2,
    );
    final focusRing = find.byWidgetPredicate((w) {
      if (w is! DecoratedBox) return false;
      final decoration = w.decoration;
      if (decoration is! BoxDecoration) return false;
      final border = decoration.border;
      return border is Border && border.top.color == surfaces.focus;
    });

    testWidgets('a hovered list row alone is filled', (tester) async {
      await pumpCrossingResults(tester, [_sun(), _mercury], window: _phone);
      expect(hoverFill, findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_text('04/12/2026')));
      await tester.pump();

      expect(hoverFill, findsOneWidget);
      final fill = tester.getRect(hoverFill);
      expect(fill.contains(tester.getCenter(_text('04/12/2026'))), isTrue);
      expect(fill.contains(tester.getCenter(_text('22/11/2026'))), isFalse);
    });

    testWidgets('a list row focused by keyboard has a ring inside it', (
      tester,
    ) async {
      await pumpCrossingResults(tester, [_sun(), _mercury], window: _phone);
      expect(focusRing, findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(focusRing, findsOneWidget);
      final ring = tester.getRect(focusRing);
      final area = tester.getRect(find.byType(WheelCrossingResults));
      expect(ring.contains(tester.getCenter(_text('22/11/2026'))), isTrue);
      expect(ring.left, greaterThanOrEqualTo(area.left));
      expect(ring.right, lessThanOrEqualTo(area.right));
      expect(ring.top, greaterThanOrEqualTo(area.top));
    });
  });
}
