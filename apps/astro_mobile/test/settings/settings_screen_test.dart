// ZOD-SET-001: the Settings screen's grid. Two columns from 1100 (MASTER §6),
// one below; the panels in the design's order; the content capped at 1180.
// Reference rectangles come from settings.html, not from pixels: a 1180
// content box less 24 gutters is 1132, so 556-wide columns at x 154 to 710 and
// 730 to 1286 at 1440.
import 'package:astro_mobile/src/settings/settings_panel.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

const _titlesEn = [
  'Language and region',
  'Appearance',
  'Square defaults',
  'Your data',
  'Wheel and computation',
];
const _titlesHe = [
  'שפה ואזור',
  'מראה',
  'ברירות מחדל לריבוע',
  'הנתונים שלך',
  'גלגל וחישוב',
];

Rect _panel(WidgetTester tester, int i) =>
    tester.getRect(find.byType(SettingsPanel).at(i));

Future<void> _pump(
  WidgetTester tester,
  double width, {
  double height = 1200,
  Locale locale = const Locale('en'),
}) => pumpAt(
  tester,
  const SettingsScreen(),
  width: width,
  height: height,
  locale: locale,
  scroll: false,
);

void main() {
  testWidgets('the five panels are in the design order, with the kit titles', (
    tester,
  ) async {
    await _pump(tester, 834);
    expect(find.byType(SettingsPanel), findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      expect(
        find.descendant(
          of: find.byType(SettingsPanel).at(i),
          matching: find.text(_titlesEn[i]),
        ),
        findsOneWidget,
        reason: _titlesEn[i],
      );
    }
    await _pump(tester, 834, locale: const Locale('he'));
    for (var i = 0; i < 5; i++) {
      expect(
        find.descendant(
          of: find.byType(SettingsPanel).at(i),
          matching: find.text(_titlesHe[i]),
        ),
        findsOneWidget,
        reason: _titlesHe[i],
      );
    }
  });

  for (final width in [834.0, 1440.0]) {
    testWidgets('at $width the Your data panel holds its three rows', (
      tester,
    ) async {
      await _pump(tester, width);
      final panel = find.byType(SettingsPanel).at(3);
      for (final text in [
        'Export backup',
        'Import backup',
        'Delete all data',
      ]) {
        expect(
          find.descendant(of: panel, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
    });
  }

  group('desktop: two columns', () {
    for (final width in [1100.0, 1440.0]) {
      testWidgets('at $width the Wheel panel is alone in the end column', (
        tester,
      ) async {
        await _pump(tester, width);
        final left = [for (var i = 0; i < 4; i++) _panel(tester, i)];
        final wheel = _panel(tester, 4);
        final content = width.clamp(0, 1180) - 48; // two 24 gutters
        final origin = (width - width.clamp(0, 1180)) / 2 + 24;
        final column = (content - 20) / 2;
        for (final r in left) {
          expect(r.left, closeTo(origin, 1));
          expect(r.width, closeTo(column, 1));
        }
        expect(wheel.left, closeTo(origin + column + 20, 1));
        expect(wheel.width, closeTo(column, 1));
        expect(wheel.top, left.first.top);
        for (var i = 1; i < 4; i++) {
          expect(left[i].top - left[i - 1].bottom, closeTo(20, 0.01));
        }
      });
    }

    testWidgets('at 1440: 556-wide columns at x 154 to 710 and 730 to 1286', (
      tester,
    ) async {
      await _pump(tester, 1440);
      expect(_panel(tester, 0).left, closeTo(154, 1));
      expect(_panel(tester, 0).right, closeTo(710, 1));
      expect(_panel(tester, 4).left, closeTo(730, 1));
      expect(_panel(tester, 4).right, closeTo(1286, 1));
    });

    testWidgets('content is capped at 1180 and centred at 2000', (
      tester,
    ) async {
      await _pump(tester, 2000);
      expect(_panel(tester, 0).left, closeTo(434, 1));
      expect(_panel(tester, 4).right, closeTo(2000 - 434, 1));
    });

    testWidgets('Hebrew: the start column is on the right', (tester) async {
      await _pump(tester, 1440, locale: const Locale('he'));
      expect(_panel(tester, 0).right, closeTo(1286, 1));
      expect(_panel(tester, 4).left, closeTo(154, 1));
    });
  });

  group('one column', () {
    for (final (width, gutter, gap) in [
      (1099.0, 24.0, 20.0),
      (834.0, 24.0, 20.0),
      (700.0, 24.0, 20.0),
      (699.0, 16.0, 16.0),
      (390.0, 16.0, 16.0),
    ]) {
      testWidgets('at $width: stacked in order, gutter $gutter, gap $gap', (
        tester,
      ) async {
        await _pump(tester, width, height: 2000);
        for (var i = 0; i < 5; i++) {
          final r = _panel(tester, i);
          expect(r.left, gutter, reason: 'panel $i');
          expect(r.width, width - 2 * gutter, reason: 'panel $i');
          if (i > 0) {
            expect(r.top - _panel(tester, i - 1).bottom, gap, reason: '$i');
          }
        }
      });
    }

    testWidgets('a phone head is 52 high (MASTER §4), a tablet head 56', (
      tester,
    ) async {
      await _pump(tester, 390);
      expect(tester.getSize(find.byType(ZodiannPanelHead).first).height, 52);
      await _pump(tester, 834);
      expect(tester.getSize(find.byType(ZodiannPanelHead).first).height, 56);
    });
  });

  testWidgets('the page scrolls when taller than the viewport', (tester) async {
    await _pump(tester, 390, height: 300);
    final before = _panel(tester, 0).top;
    // From the page margin, so the drag never starts on a control.
    await tester.dragFrom(const Offset(4, 150), const Offset(0, -150));
    await tester.pump();
    expect(_panel(tester, 0).top, lessThan(before));
  });

  testWidgets('side and bottom insets stay clear; the top inset starts '
      'the page below the bar', (tester) async {
    tester.view.devicePixelRatio = 1;
    await pumpAt(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: const EdgeInsets.fromLTRB(10, 60, 12, 20)),
          child: const SettingsScreen(),
        ),
      ),
      width: 834,
      height: 2000,
      scroll: false,
    );
    expect(_panel(tester, 0).left, 10 + 24);
    expect(_panel(tester, 0).right, 834 - 12 - 24);
    expect(_panel(tester, 0).top, 60 + 24);
    final page = tester.getRect(find.byKey(const ValueKey('settings-page')));
    expect(page.bottom - _panel(tester, 4).bottom, 24 + 20);
  });

  testWidgets('a phone starts 12 below the top bar, not 24', (tester) async {
    await _pump(tester, 390);
    expect(_panel(tester, 0).top, 12);
  });

  testWidgets(
    'the panels (the filled ones and the empty ones) lay out at 320 px and 2.0 text scale, EN and HE',
    (tester) async {
      for (final locale in const [Locale('en'), Locale('he')]) {
        await pumpAt(
          tester,
          const SettingsScreen(),
          width: 320,
          height: 1200,
          locale: locale,
          textScale: 2,
          scroll: false,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
