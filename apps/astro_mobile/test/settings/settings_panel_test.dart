// ZOD-SET-001: a Settings panel (head, rows with hairlines between them) and
// a full-width block inside it (Visible bodies, Aspect orbs, Ephemeris
// source), measured as rectangles.
import 'package:astro_mobile/src/settings/settings_block.dart';
import 'package:astro_mobile/src/settings/settings_panel.dart';
import 'package:astro_mobile/src/settings/settings_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

final _rule = find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('settings-panel-rule-'),
);

Widget _chips({int count = 11}) => Wrap(
  spacing: 8,
  runSpacing: 8,
  children: [
    for (var i = 0; i < count; i++)
      FixedControl(key: ValueKey('chip$i'), width: 96),
  ],
);

void main() {
  group('SettingsBlock', () {
    testWidgets('the gap under the title is 12 at every width', (tester) async {
      for (final width in [390.0, 834.0, 1440.0]) {
        await pumpAt(
          tester,
          SettingsBlock(
            title: 'Aspect orbs',
            hint: 'Allowed deviation from the exact angle',
            child: const FixedControl(key: ValueKey('child'), width: 100),
          ),
          width: width,
        );
        final title = tester.getBottomLeft(
          find.byKey(const ValueKey('settings-row-label')),
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('child'))).dy - title.dy,
          12,
          reason: '$width',
        );
      }
    });

    testWidgets('padding matches a row: 20 / 16 and 16 / 12 (phone)', (
      tester,
    ) async {
      await pumpAt(
        tester,
        SettingsBlock(
          title: 'Visible bodies',
          child: const FixedControl(key: ValueKey('child'), width: 100),
        ),
        width: 834,
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('child'))).dx, 20);
      final block = find.byType(SettingsBlock);
      expect(
        tester.getTopLeft(find.text('Visible bodies')).dy -
            tester.getTopLeft(block).dy,
        16,
      );
      await pumpAt(
        tester,
        SettingsBlock(
          title: 'Visible bodies',
          child: const FixedControl(key: ValueKey('child'), width: 100),
        ),
        width: 390,
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('child'))).dx, 16);
      expect(
        tester.getTopLeft(find.text('Visible bodies')).dy -
            tester.getTopLeft(block).dy,
        12,
      );
    });

    for (final (width, scale) in [(320.0, 2.0), (390.0, 1.0), (834.0, 2.0)]) {
      testWidgets(
        'a wrapping run of 11 controls stays inside the block at '
        '$width x$scale, 8 apart (stand-ins; the real chips are in settings_row_controls_test.dart)',
        (tester) async {
          await pumpAt(
            tester,
            SettingsPanel(
              title: 'Wheel and computation',
              children: [
                SettingsBlock(title: 'Visible bodies', child: _chips()),
              ],
            ),
            width: width,
            textScale: scale,
            height: 3000,
          );
          expect(tester.takeException(), isNull);
          final panel = tester.getRect(find.byType(SettingsPanel));
          final rects = [
            for (var i = 0; i < 11; i++)
              tester.getRect(find.byKey(ValueKey('chip$i'))),
          ];
          for (final r in rects) {
            expect(r.left, greaterThanOrEqualTo(panel.left));
            expect(r.right, lessThanOrEqualTo(panel.right));
          }
          for (var i = 1; i < rects.length; i++) {
            final a = rects[i - 1];
            final b = rects[i];
            final sameRun = (a.top - b.top).abs() < 1;
            final gap = sameRun ? b.left - a.right : b.top - a.bottom;
            expect(gap.abs(), greaterThanOrEqualTo(minTargetGap));
          }
        },
      );
    }
  });

  group('SettingsPanel', () {
    testWidgets('shows its title and fills the width', (tester) async {
      await pumpAt(
        tester,
        const SettingsPanel(title: 'Appearance', children: []),
        width: 834,
      );
      expect(find.text('Appearance'), findsOneWidget);
      expect(tester.getSize(find.byType(SettingsPanel)).width, 834);
    });

    testWidgets('an empty panel (head only) builds without an exception', (
      tester,
    ) async {
      await pumpAt(
        tester,
        const SettingsPanel(title: 'Your data', children: []),
        width: 390,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ZodiannPanelHead), findsOneWidget);
    });

    testWidgets('a hairline sits between children and none after the last', (
      tester,
    ) async {
      await pumpAt(
        tester,
        SettingsPanel(
          title: 'Language and region',
          children: [
            SettingsRow(
              label: 'One',
              control: const FixedControl(key: ValueKey('a'), width: 80),
            ),
            SettingsRow(
              label: 'Two',
              control: const FixedControl(key: ValueKey('b'), width: 80),
            ),
            SettingsRow(
              label: 'Three',
              control: const FixedControl(key: ValueKey('c'), width: 80),
            ),
          ],
        ),
        width: 834,
      );
      final rules = _rule;
      expect(rules, findsNWidgets(2));
      for (final r in tester.widgetList(rules).toList().asMap().keys) {
        expect(tester.getSize(rules.at(r)).height, 1);
      }
      // One rule between row one and row two, none below the last row.
      final aBottom = tester.getRect(find.byKey(const ValueKey('a'))).bottom;
      final bTop = tester.getRect(find.byKey(const ValueKey('b'))).top;
      final firstRule = tester.getRect(rules.at(0));
      expect(firstRule.top, greaterThan(aBottom));
      expect(firstRule.bottom, lessThan(bTop));
      final lastRule = tester.getRect(rules.at(1));
      final cBottom = tester.getRect(find.byKey(const ValueKey('c'))).bottom;
      expect(cBottom, greaterThan(lastRule.bottom));
    });

    testWidgets('rows in a panel keep their controls 8 apart (phone, 2.0x)', (
      tester,
    ) async {
      await pumpAt(
        tester,
        SettingsPanel(
          title: 'Square defaults',
          children: [
            SettingsRow(
              label: 'Default mode',
              placement: SettingsControlPlacement.endBelowOnPhone,
              control: const FixedControl(key: ValueKey('a'), width: 200),
            ),
            SettingsRow(
              label: 'Default size',
              placement: SettingsControlPlacement.endBelowOnPhone,
              control: const FixedControl(key: ValueKey('b'), width: 200),
            ),
          ],
        ),
        width: 320,
        textScale: 2,
      );
      final gap =
          tester.getTopLeft(find.byKey(const ValueKey('b'))).dy -
          tester.getBottomLeft(find.byKey(const ValueKey('a'))).dy;
      expect(gap, greaterThanOrEqualTo(minTargetGap));
    });
  });
}
