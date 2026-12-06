// ZOD-WHL-018: the positions table on desktop and tablet (four columns).
// Expected strings are literals. Column shares and density come from the kit
// (wheel.html `.pos-panel`, kit.css `.tbl`, `.body-cell`, `.sign-cell`).
import 'package:astro_core/astro_core.dart' show Body, ZodiacSign;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/fake_port.dart';
import '../support/table_harness.dart';

Finder _row(Body body) => find.byKey(ValueKey(body));

/// The plain text of every `Text` in [row], in tree order.
List<String> _texts(WidgetTester tester, Finder row) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: row, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Whether [body]'s row is announced as selected. The row's own `Semantics` is
/// the first one inside it: its key sits on a widget with no node of its own.
bool _selected(WidgetTester tester, Body body) {
  final node = find
      .descendant(of: _row(body), matching: find.byType(Semantics))
      .first;
  return isSemantics(
    hasSelectedState: true,
    isSelected: true,
  ).matches(tester.getSemantics(node), <dynamic, dynamic>{});
}

/// The size of the text a plain `Text` in [finder] inherits from its row.
double? _inheritedSize(WidgetTester tester, Finder finder) =>
    DefaultTextStyle.of(tester.element(finder)).style.fontSize;

List<Body> _selectedBodies(WidgetTester tester) => [
  for (final body in Body.values)
    if (_selected(tester, body)) body,
];

void main() {
  group('rows', () {
    testWidgets('eleven rows, in Body order', (tester) async {
      await pumpPositionsTable(tester, results: kitResults());
      expect(find.byType(ZodiannTableRow), findsNWidgets(11));
      final order = tester
          .widgetList<ZodiannTableRow>(find.byType(ZodiannTableRow))
          .map((row) => (row.key! as ValueKey<Body>).value);
      expect(order, Body.values);
    });

    testWidgets('each row shows its body, sign, position and motion', (
      tester,
    ) async {
      await pumpPositionsTable(tester, results: kitResults());
      expect(_texts(tester, _row(Body.sun)), [
        ZodiannGlyphs.body(Body.sun),
        'Sun',
        ZodiannGlyphs.signs[ZodiacSign.scorpio.index],
        'Scorpio',
        '17°03′',
        'Direct',
      ]);
      final mercury = _texts(tester, _row(Body.mercury));
      expect(mercury.sublist(0, 5), [
        ZodiannGlyphs.body(Body.mercury),
        'Mercury',
        ZodiannGlyphs.signs[ZodiacSign.scorpio.index],
        'Scorpio',
        '6°11′',
      ]);
      expect(mercury[5], '${ZodiannGlyphs.retrograde} Retrograde');
      final node = _texts(tester, _row(Body.node));
      expect(node[4], '26°19′');
      expect(node[5], '${ZodiannGlyphs.retrograde} Mean');
      expect(_texts(tester, _row(Body.pluto)).last, 'Direct');
    });

    testWidgets('the header names the four columns', (tester) async {
      await pumpPositionsTable(tester, results: kitResults());
      for (final label in ['Body', 'Sign', 'Position', 'Motion']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('the position reads left to right and the motion is 13', (
      tester,
    ) async {
      await pumpPositionsTable(tester, results: kitResults());
      final position = tester.widget<Text>(
        find.descendant(of: _row(Body.sun), matching: find.text('17°03′')),
      );
      expect(position.textDirection, TextDirection.ltr);
      expect(position.style!.fontWeight, FontWeight.w500);
      expect(position.style!.fontSize, 14);
      final motion = tester.widget<Text>(
        find.descendant(of: _row(Body.sun), matching: find.text('Direct')),
      );
      expect(motion.style!.fontSize, 13);
    });
  });

  group('failed bodies', () {
    testWidgets('keep their row, with a dash and a spoken reason', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final results = computeWheelPositions(
        FakePort(failing: {Body.moon}),
        DateTime.utc(2026),
      );
      await pumpPositionsTable(tester, results: results);
      expect(find.byType(ZodiannTableRow), findsNWidgets(11));
      expect(_texts(tester, _row(Body.moon)), [
        ZodiannGlyphs.body(Body.moon),
        'Moon',
        '—',
        '—',
        '—',
      ]);
      expect(
        find.descendant(
          of: _row(Body.moon),
          matching: find.bySemanticsLabel('No position'),
        ),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('ten failures still give eleven rows', (tester) async {
      final results = computeWheelPositions(
        FakePort(failing: {...Body.values}..remove(Body.pluto)),
        DateTime.utc(2026),
      );
      await pumpPositionsTable(tester, results: results);
      expect(find.byType(ZodiannTableRow), findsNWidgets(11));
      // Ten failed bodies, three cells each (sign, position, motion).
      expect(find.text('—'), findsNWidgets(30));
    });
  });

  group('selection', () {
    testWidgets('follows the pointer', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPositionsTable(tester, results: kitResults(), pointer: 227.05);
      // Sun 227.05, Moon 228.69: both near, the Sun is nearer.
      expect(_selectedBodies(tester), [Body.sun]);
      await setTablePointer(tester, 228.5);
      expect(_selectedBodies(tester), [Body.moon]);
      await setTablePointer(tester, 227.05 + 2.9);
      expect(_selectedBodies(tester), [Body.moon]);
      handle.dispose();
    });

    testWidgets('no row is selected with no body near', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPositionsTable(tester, results: kitResults(), pointer: 100);
      expect(_selectedBodies(tester), isEmpty);
      // Sun 227.05 + 3.1 = 230.15: the Sun is out of the orb, the Moon
      // (228.69) is 1.46 away.
      await setTablePointer(tester, 230.15);
      expect(_selectedBodies(tester), [Body.moon]);
      await setTablePointer(tester, 233.0);
      expect(_selectedBodies(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('a drag within one selection rebuilds nothing', (tester) async {
      await pumpPositionsTable(tester, results: kitResults(), pointer: 227.05);
      var tables = 0;
      var rows = 0;
      debugPrintRebuildDirtyWidgets = true;
      final previous = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        if (element.widget is WheelPositionsTable) tables++;
        if (element.widget is ZodiannTableRow) rows++;
      };
      addTearDown(() {
        debugPrintRebuildDirtyWidgets = false;
        debugOnRebuildDirtyWidget = previous;
      });
      // 227.05 -> 227.5: the Sun stays the nearest, so nothing changes.
      await setTablePointer(tester, 227.5);
      expect(tables, 0);
      expect(rows, 0);
      // A new selection does rebuild: the rows show it.
      await setTablePointer(tester, 228.7);
      expect(tables, greaterThan(0));
    });
  });

  group('layout', () {
    testWidgets('exactly 1100 is compact, 1101 is regular', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: const Size(1100, 900),
      );
      final compact = tester.getSize(_row(Body.sun)).height;
      final name = find.descendant(
        of: _row(Body.sun),
        matching: find.text('Sun'),
      );
      expect(_inheritedSize(tester, name), 13);
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: const Size(1101, 900),
      );
      expect(_inheritedSize(tester, name), 14);
      expect(tester.getSize(_row(Body.sun)).height, compact);
    });

    testWidgets('700 keeps all four columns', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: const Size(700, 900),
        panelWidth: 460,
      );
      expect(find.text('Motion'), findsOneWidget);
      expect(find.text('Scorpio'), findsWidgets);
    });

    testWidgets('Hebrew puts Body at the right edge and keeps the position '
        'left to right', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        locale: const Locale('he'),
      );
      final panel = tester.getRect(find.byType(WheelPositionsTable));
      final body = tester.getRect(find.text('גוף'));
      final motion = tester.getRect(find.text('תנועה'));
      expect(body.right, greaterThan(panel.center.dx));
      expect(motion.right, lessThan(body.left));
      final position = tester.widget<Text>(
        find.descendant(of: _row(Body.sun), matching: find.text('17°03′')),
      );
      expect(position.textDirection, TextDirection.ltr);
    });
  });

  group('phone', () {
    const phone = Size(390, 900);

    testWidgets('drops the Motion column and the sign names', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: phone,
        panelWidth: 360,
      );
      for (final label in ['Body', 'Sign', 'Position']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Motion'), findsNothing);
      expect(find.text('Direct'), findsNothing);
      expect(find.text('Scorpio'), findsNothing);
      expect(find.text('Leo'), findsNothing);
    });

    testWidgets('puts ℞ after the position of a retrograde body and the node', (
      tester,
    ) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: phone,
        panelWidth: 360,
      );
      final scorpio = ZodiannGlyphs.signs[ZodiacSign.scorpio.index];
      expect(_texts(tester, _row(Body.sun)), [
        ZodiannGlyphs.body(Body.sun),
        'Sun',
        scorpio,
        '17°03′',
      ]);
      expect(_texts(tester, _row(Body.mercury)), [
        ZodiannGlyphs.body(Body.mercury),
        'Mercury',
        scorpio,
        '6°11′',
        ZodiannGlyphs.retrograde,
      ]);
      expect(_texts(tester, _row(Body.node)).last, ZodiannGlyphs.retrograde);
      expect(_texts(tester, _row(Body.pluto)).last, '2°52′');
    });

    testWidgets('still speaks the sign and the motion', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: phone,
        panelWidth: 360,
      );
      Finder spoken(Body body, String label) => find.descendant(
        of: _row(body),
        // The cell's node merges the position and the word, so match a part.
        matching: find.bySemanticsLabel(RegExp(RegExp.escape(label))),
      );
      expect(spoken(Body.sun, 'Scorpio'), findsWidgets);
      expect(spoken(Body.mercury, 'Retrograde'), findsWidgets);
      expect(spoken(Body.node, 'Mean'), findsWidgets);
      expect(spoken(Body.sun, 'Retrograde'), findsNothing);
      handle.dispose();
    });

    testWidgets('699 is a phone and 700 a tablet', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: const Size(699, 900),
        panelWidth: 460,
      );
      expect(find.text('Motion'), findsNothing);
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: const Size(700, 900),
        panelWidth: 460,
      );
      expect(find.text('Motion'), findsOneWidget);
    });

    testWidgets('Hebrew keeps Body at the right edge', (tester) async {
      await pumpPositionsTable(
        tester,
        results: kitResults(),
        size: phone,
        panelWidth: 360,
        locale: const Locale('he'),
      );
      expect(find.text('תנועה'), findsNothing);
      final panel = tester.getRect(find.byType(WheelPositionsTable));
      expect(
        tester.getRect(find.text('גוף')).right,
        greaterThan(panel.center.dx),
      );
      expect(find.text('עקרב'), findsNothing);
    });
  });

  group('large text', () {
    for (final (label, size, width) in [
      ('phone at 320', const Size(320, 900), 300.0),
      ('tablet at 700', const Size(700, 900), 460.0),
    ]) {
      testWidgets('text scale 2 does not overflow on the $label', (
        tester,
      ) async {
        await pumpPositionsTable(
          tester,
          results: kitResults(),
          size: size,
          panelWidth: width,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(ZodiannTableRow), findsNWidgets(11));
      });
    }
  });
}
