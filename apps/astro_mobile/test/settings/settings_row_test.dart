// ZOD-SET-001: one Settings row (label and hint at the start, control at the
// end; a segmented control drops below the label on a phone), measured as
// rectangles. Touch targets stay at least 44 x 44 with at least 8 between
// two targets, at narrow widths and at 2.0 text scale.
import 'package:astro_mobile/src/settings/settings_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'settings_harness.dart';

const _control = ValueKey('control');
const _label = ValueKey('settings-row-label');

Finder get _controlFinder => find.byKey(_control);
Finder get _labelFinder => find.byKey(_label);

Widget _row({
  String label = 'Language',
  String? hint,
  double controlWidth = 200,
  SettingsControlPlacement placement = SettingsControlPlacement.end,
  bool danger = false,
  Widget? control,
}) => SettingsRow(
  label: label,
  hint: hint,
  placement: placement,
  danger: danger,
  control: control ?? FixedControl(key: _control, width: controlWidth),
);

void main() {
  group('beside the label', () {
    testWidgets('EN: label at the start edge, control at the end edge', (
      tester,
    ) async {
      await pumpAt(tester, _row(), width: 834);
      expect(tester.getTopLeft(_labelFinder).dx, 20);
      expect(tester.getTopRight(_controlFinder).dx, 834 - 20);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HE: mirrored', (tester) async {
      await pumpAt(tester, _row(), width: 834, locale: const Locale('he'));
      expect(tester.getTopRight(_labelFinder).dx, 834 - 20);
      expect(tester.getTopLeft(_controlFinder).dx, 20);
    });

    testWidgets('padding is 16 / 20 on a tablet and 12 / 16 on a phone', (
      tester,
    ) async {
      await pumpAt(tester, _row(), width: 834);
      final row = find.byType(SettingsRow);
      expect(
        tester.getTopLeft(_controlFinder).dy - tester.getTopLeft(row).dy,
        16,
      );
      expect(
        tester.getBottomRight(row).dy -
            tester.getBottomRight(_controlFinder).dy,
        16,
      );
      await pumpAt(tester, _row(), width: 390);
      expect(tester.getTopRight(_controlFinder).dx, 390 - 16);
      expect(
        tester.getTopLeft(_controlFinder).dy - tester.getTopLeft(row).dy,
        12,
      );
    });

    testWidgets(
      'the label takes exactly the remainder: row less 16 less the control',
      (tester) async {
        await pumpAt(
          tester,
          _row(label: 'A long label ' * 8, controlWidth: 250),
          width: 834,
        );
        // content 834 - 40 = 794; 794 - 16 - 250.
        expect(tester.getSize(_labelFinder).width, closeTo(528, 1));
      },
    );

    testWidgets(
      'a segmented control wider than half the row stays beside the label',
      (tester) async {
        await pumpAt(
          tester,
          _row(
            placement: SettingsControlPlacement.endBelowOnPhone,
            controlWidth: 500,
          ),
          width: 834,
        );
        // 794 - 16 - 500 = 278 >= 120.
        expect(
          tester.getTopLeft(_controlFinder).dy,
          lessThan(tester.getBottomLeft(_labelFinder).dy),
        );
        expect(tester.getSize(_controlFinder).width, 500);
        expect(tester.getSize(_labelFinder).width, closeTo(278, 1));
      },
    );
  });

  group('below the label', () {
    testWidgets(
      'a phone endBelowOnPhone control: below, 16 apart, full width',
      (tester) async {
        await pumpAt(
          tester,
          _row(placement: SettingsControlPlacement.endBelowOnPhone),
          width: 390,
        );
        expect(
          tester.getTopLeft(_controlFinder).dy -
              tester.getBottomLeft(_labelFinder).dy,
          16,
        );
        expect(tester.getTopLeft(_controlFinder).dx, 16);
        expect(tester.getSize(_controlFinder).width, 390 - 32);
      },
    );

    testWidgets('on a tablet it falls below only when it would leave the '
        'label under 120', (tester) async {
      // 794 - 16 - 700 = 78 < 120.
      await pumpAt(
        tester,
        _row(
          placement: SettingsControlPlacement.endBelowOnPhone,
          controlWidth: 700,
        ),
        width: 834,
      );
      expect(
        tester.getTopLeft(_controlFinder).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(_labelFinder).dy + 16),
      );
      expect(tester.getSize(_controlFinder).width, 794);
      // 794 - 16 - 650 = 128 >= 120: beside.
      await pumpAt(
        tester,
        _row(
          placement: SettingsControlPlacement.endBelowOnPhone,
          controlWidth: 650,
        ),
        width: 834,
      );
      expect(
        tester.getTopLeft(_controlFinder).dy,
        lessThan(tester.getBottomLeft(_labelFinder).dy),
      );
    });
  });

  group('an end control on a phone', () {
    testWidgets('stays beside the label, which wraps beside it', (
      tester,
    ) async {
      await pumpAt(
        tester,
        _row(label: 'Playback and automatic rotation ' * 3, controlWidth: 150),
        width: 390,
      );
      expect(tester.getTopRight(_controlFinder).dx, 390 - 16);
      // 358 - 16 - 150.
      expect(tester.getSize(_labelFinder).width, closeTo(192, 1));
      expect(
        tester.getTopLeft(_controlFinder).dx,
        greaterThan(tester.getTopRight(_labelFinder).dx),
      );
    });

    testWidgets(
      'a long read-only value wraps and stays end-aligned at 2.0 text scale',
      (tester) async {
        await pumpAt(
          tester,
          _row(
            label: 'Reduced motion',
            hint: 'Playback and automatic rotation jump without animation',
            control: const Text(
              'Follows the system setting',
              key: _control,
              textAlign: TextAlign.end,
            ),
          ),
          width: 390,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getTopRight(_controlFinder).dx, 390 - 16);
        // 358 - 16 - 120 at most.
        expect(tester.getSize(_controlFinder).width, lessThanOrEqualTo(222));
        expect(tester.getSize(_labelFinder).width, greaterThanOrEqualTo(120));
      },
    );
  });

  group('touch targets', () {
    testWidgets('a button in an end row keeps its size; the row fits it', (
      tester,
    ) async {
      for (final (width, scale) in [(834.0, 1.0), (390.0, 2.0), (320.0, 2.0)]) {
        await pumpAt(
          tester,
          _row(
            label: 'Delete all data',
            hint: 'Removes settings and all saved squares from this device',
            danger: true,
            control: ZodiannButton(
              key: _control,
              label: 'Delete',
              variant: ZodiannButtonVariant.danger,
              onPressed: () {},
            ),
          ),
          width: width,
          textScale: scale,
        );
        final size = tester.getSize(_controlFinder);
        expect(size.width, greaterThanOrEqualTo(minTarget), reason: '$width');
        expect(size.height, greaterThanOrEqualTo(minTarget), reason: '$width');
        expect(
          tester.getSize(find.byType(SettingsRow)).height,
          greaterThanOrEqualTo(minTarget),
        );
        expect(tester.takeException(), isNull, reason: '$width x$scale');
      }
    });

    testWidgets('two rows leave at least 8 between their controls', (
      tester,
    ) async {
      for (final width in [834.0, 390.0, 320.0]) {
        await pumpAt(
          tester,
          Column(
            children: [
              _row(
                placement: SettingsControlPlacement.endBelowOnPhone,
                control: const FixedControl(key: ValueKey('a'), width: 200),
              ),
              _row(
                placement: SettingsControlPlacement.endBelowOnPhone,
                control: const FixedControl(key: ValueKey('b'), width: 200),
              ),
            ],
          ),
          width: width,
          textScale: 2,
        );
        final gap =
            tester.getTopLeft(find.byKey(const ValueKey('b'))).dy -
            tester.getBottomLeft(find.byKey(const ValueKey('a'))).dy;
        expect(gap, greaterThanOrEqualTo(minTargetGap), reason: '$width');
      }
    });

    testWidgets('a control is never shrunk below 44 x 44 when stacked', (
      tester,
    ) async {
      await pumpAt(
        tester,
        _row(
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: const FixedControl(key: _control, width: 80),
        ),
        width: 320,
        textScale: 2,
      );
      expect(tester.getSize(_controlFinder).height, 44);
    });
  });

  group('no overflow', () {
    for (final locale in const [Locale('en'), Locale('he')]) {
      for (final (width, scale) in [(320.0, 2.0), (834.0, 2.0), (390.0, 1.0)]) {
        testWidgets(
          '${locale.languageCode} at $width x$scale: every row shape',
          (tester) async {
            await pumpAt(
              tester,
              Column(
                children: [
                  _row(
                    label: 'Language',
                    placement: SettingsControlPlacement.endBelowOnPhone,
                    control: ZodiannSegmentedControl<int>(
                      key: const ValueKey('seg'),
                      segments: const [
                        ZodiannSegment(value: 0, label: 'System'),
                        ZodiannSegment(value: 1, label: 'עברית'),
                        ZodiannSegment(value: 2, label: 'English'),
                      ],
                      value: 2,
                      onChanged: (_) {},
                    ),
                  ),
                  _row(
                    label: 'Time zone',
                    hint: '4-hour steps are measured in absolute time',
                    control: const Text(
                      'Device, Asia/Jerusalem (UTC+2)',
                      textAlign: TextAlign.end,
                    ),
                  ),
                  _row(
                    label: 'Export backup',
                    hint: 'One JSON file with your settings and saved squares',
                    control: ZodiannButton(
                      key: const ValueKey('button'),
                      label: 'Export',
                      onPressed: () {},
                    ),
                  ),
                  _row(
                    label: 'Delete all data',
                    danger: true,
                    control: ZodiannButton(
                      key: const ValueKey('danger'),
                      label: 'Delete',
                      variant: ZodiannButtonVariant.danger,
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
              width: width,
              locale: locale,
              textScale: scale,
              height: 4000,
            );
            expect(tester.takeException(), isNull);
            for (final key in ['seg', 'button', 'danger']) {
              final size = tester.getSize(find.byKey(ValueKey(key)));
              expect(size.height, greaterThanOrEqualTo(minTarget), reason: key);
              expect(size.width, greaterThanOrEqualTo(minTarget), reason: key);
            }
            // At least 8 between touch targets, in reading order.
            final tops = [
              for (final key in ['seg', 'button', 'danger'])
                tester.getRect(find.byKey(ValueKey(key))),
            ];
            for (var i = 1; i < tops.length; i++) {
              expect(
                tops[i].top - tops[i - 1].bottom,
                greaterThanOrEqualTo(minTargetGap),
              );
            }
          },
        );
      }
    }
  });

  testWidgets('danger tints the label with the danger token', (tester) async {
    await pumpAt(
      tester,
      _row(label: 'Delete all data', danger: true),
      width: 834,
    );
    final text = tester.widget<Text>(find.text('Delete all data'));
    final surfaces = Theme.of(tester.element(find.byType(SettingsRow)))
        .extension<ZodiannSurfaces>()!;
    expect(text.style!.color, surfaces.danger);
  });
}
