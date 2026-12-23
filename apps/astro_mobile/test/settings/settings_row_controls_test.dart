// ZOD-SET-001 (review fixes): the row with the real Zodiann controls, not
// fixed-size stand-ins, so text scale and intrinsic sizes actually act on
// them; touch targets stay at least 44 x 44 and 8 apart, and a control is
// never squeezed so far its text is cut.
import 'package:astro_core/astro_core.dart' show Body;
import 'package:astro_mobile/src/settings/settings_block.dart';
import 'package:astro_mobile/src/settings/settings_panel.dart';
import 'package:astro_mobile/src/settings/settings_row.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/page_harness.dart';

const _key = ValueKey('control');

Widget _segmented({Key? key = _key}) => ZodiannSegmentedControl<int>(
  key: key,
  segments: const [
    ZodiannSegment(value: 0, label: 'System'),
    ZodiannSegment(value: 1, label: 'עברית'),
    ZodiannSegment(value: 2, label: 'English'),
  ],
  value: 2,
  onChanged: (_) {},
);

Widget _button(String label, {Key? key = _key, VoidCallback? onPressed}) =>
    ZodiannButton(key: key, label: label, onPressed: onPressed ?? () {});

void main() {
  group('an end control is never squeezed until its text is cut', () {
    for (final (width, scale) in [(320.0, 2.0), (390.0, 2.0)]) {
      testWidgets('a button at $width x$scale shows its whole label', (
        tester,
      ) async {
        await pumpAt(
          tester,
          SettingsRow(
            label: 'Delete all data',
            hint: 'Removes settings and all saved squares from this device',
            danger: true,
            control: _button('Delete'),
          ),
          width: width,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text('Delete'),
        );
        expect(paragraph.didExceedMaxLines, isFalse);
        final size = tester.getSize(find.byKey(_key));
        expect(size.width, greaterThanOrEqualTo(minTarget));
        expect(size.height, greaterThanOrEqualTo(minTarget));
      });
    }

    testWidgets('a read-only value still wraps beside the label', (
      tester,
    ) async {
      await pumpAt(
        tester,
        SettingsRow(
          label: 'Reduced motion',
          control: const Text(
            'Follows the system setting',
            key: _key,
            textAlign: TextAlign.end,
          ),
        ),
        width: 390,
        textScale: 2,
      );
      final label = tester.getRect(
        find.byKey(const ValueKey('settings-row-label')),
      );
      final value = tester.getRect(find.byKey(_key));
      expect(value.left, greaterThanOrEqualTo(label.right));
    });
  });

  group('real controls keep 44 x 44 at 320 px and 2.0 text scale', () {
    testWidgets('segmented control, below its label', (tester) async {
      await pumpAt(
        tester,
        SettingsRow(
          label: 'Language',
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: _segmented(),
        ),
        width: 320,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byKey(_key));
      expect(size.height, greaterThanOrEqualTo(minTarget));
      expect(size.width, 320 - 32);
    });

    testWidgets('a switch in an end row', (tester) async {
      await pumpAt(
        tester,
        SettingsRow(
          label: 'Reduced motion',
          hint: 'Playback and automatic rotation jump without animation',
          control: ZodiannSwitch(
            key: _key,
            value: true,
            onChanged: (_) {},
            semanticLabel: 'Reduced motion',
          ),
        ),
        width: 320,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byKey(_key));
      expect(size.width, greaterThanOrEqualTo(minTarget));
      expect(size.height, greaterThanOrEqualTo(minTarget));
    });

    testWidgets('rows of real controls leave 8 or more between targets', (
      tester,
    ) async {
      for (final (width, scale) in [(320.0, 2.0), (390.0, 1.0), (834.0, 2.0)]) {
        await pumpAt(
          tester,
          SettingsPanel(
            title: 'Your data',
            children: [
              SettingsRow(
                label: 'Language',
                placement: SettingsControlPlacement.endBelowOnPhone,
                control: _segmented(key: const ValueKey('a')),
              ),
              SettingsRow(
                label: 'Export backup',
                control: _button('Export', key: const ValueKey('b')),
              ),
              SettingsRow(
                label: 'Import backup',
                control: _button('Import', key: const ValueKey('c')),
              ),
            ],
          ),
          width: width,
          textScale: scale,
          height: 3000,
        );
        expect(tester.takeException(), isNull, reason: '$width x$scale');
        final rects = [
          for (final k in ['a', 'b', 'c'])
            tester.getRect(find.byKey(ValueKey(k))),
        ];
        for (var i = 0; i < rects.length; i++) {
          expect(rects[i].height, greaterThanOrEqualTo(minTarget));
          if (i > 0) {
            expect(
              rects[i].top - rects[i - 1].bottom,
              greaterThanOrEqualTo(minTargetGap),
              reason: '$width x$scale',
            );
          }
        }
      }
    });

    testWidgets('real body chips wrap in a block, 8 apart, at 2.0 scale', (
      tester,
    ) async {
      final bodies = [
        Body.sun,
        Body.moon,
        Body.mercury,
        Body.venus,
        Body.mars,
        Body.jupiter,
      ];
      await pumpAt(
        tester,
        SettingsPanel(
          title: 'Wheel and computation',
          children: [
            SettingsBlock(
              title: 'Visible bodies',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in bodies)
                    ZodiannBodyChip(
                      key: ValueKey('chip-${b.name}'),
                      body: b,
                      label: b.name,
                      selected: true,
                      onChanged: (_) {},
                    ),
                ],
              ),
            ),
          ],
        ),
        width: 320,
        textScale: 2,
        height: 3000,
      );
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(SettingsPanel));
      for (final b in bodies) {
        final r = tester.getRect(find.byKey(ValueKey('chip-${b.name}')));
        expect(r.height, greaterThanOrEqualTo(minTarget), reason: b.name);
        expect(r.left, greaterThanOrEqualTo(panel.left));
        expect(r.right, lessThanOrEqualTo(panel.right));
      }
    });
  });

  group('intrinsics and unbounded width', () {
    for (final (name, control) in <(String, Widget)>[
      ('text', const Text('Device, Asia/Jerusalem (UTC+2)')),
      ('button', _button('Export', key: null)),
    ]) {
      testWidgets('inside an IntrinsicHeight: $name', (tester) async {
        await pumpAt(
          tester,
          IntrinsicHeight(
            child: SettingsRow(label: 'Time zone', control: control),
          ),
          width: 390,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('inside an IntrinsicWidth the row is not zero wide', (
      tester,
    ) async {
      await pumpAt(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(
            child: SettingsRow(label: 'Time zone', control: _button('Export')),
          ),
        ),
        width: 834,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(SettingsRow)).width, greaterThan(100));
    });

    testWidgets('with unbounded width it takes its natural width', (
      tester,
    ) async {
      await pumpAt(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: Wrap(
            children: [
              SettingsRow(label: 'Time zone', control: _button('Export')),
            ],
          ),
        ),
        width: 834,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('a segmented control on a tablet', () {
    testWidgets('sits beside the label at 834', (tester) async {
      await pumpAt(
        tester,
        SettingsRow(
          label: 'Language',
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: _segmented(),
        ),
        width: 834,
      );
      final label = tester.getRect(
        find.byKey(const ValueKey('settings-row-label')),
      );
      final control = tester.getRect(find.byKey(_key));
      expect(control.left, greaterThanOrEqualTo(label.right));
      expect(control.right, 834 - 20);
    });
  });

  group('taps reach the control', () {
    for (final locale in const [Locale('en'), Locale('he')]) {
      for (final placement in SettingsControlPlacement.values) {
        for (final width in [390.0, 834.0]) {
          testWidgets('${locale.languageCode} ${placement.name} at $width', (
            tester,
          ) async {
            var taps = 0;
            await pumpAt(
              tester,
              SettingsRow(
                label: 'Export backup',
                placement: placement,
                control: _button('Export', onPressed: () => taps++),
              ),
              width: width,
              locale: locale,
            );
            await tester.tap(find.byKey(_key));
            expect(taps, 1);
          });
        }
      }
    }
  });
}
