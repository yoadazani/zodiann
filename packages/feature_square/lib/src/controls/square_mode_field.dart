import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;

import '../state/square_state.dart';

import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLayout,
        ZodiannLocalizations,
        ZodiannSegment,
        ZodiannSegmentedControl,
        ZodiannSize,
        ZodiannSurfaces,
        ZodiannTextStyles;

/// The Square screen's Mode field (SQ-1, ZOD-SQR-001): a "Mode" label over a
/// Numbers / Dates / Date and time segmented control (kit `.field` with a
/// `.seg`).
///
/// It reads and sets the mode on `squareStateProvider` and rebuilds only when
/// the mode changes. Switching keeps the size and the selected cell; the
/// state owns that rule. On a phone the control fills the field with tight
/// segments (the kit's `.controls .seg` rule); the row's own wrapping is
/// ZOD-SQR-019.
class SquareModeField extends ConsumerWidget {
  /// The mode label and control.
  const SquareModeField({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    // 12 medium `text-2` (kit `.field > .label`).
    final labelStyle = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    final mode = ref.watch(squareStateProvider.select((s) => s.mode));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ZodiannSize.fieldGap,
      children: [
        Text(l.squareModeLabel, style: labelStyle),
        ZodiannSegmentedControl<SquareMode>(
          segments: [
            ZodiannSegment(
              value: SquareMode.numbers,
              label: l.squareModeNumbers,
            ),
            ZodiannSegment(value: SquareMode.dates, label: l.squareModeDates),
            ZodiannSegment(
              value: SquareMode.datetime,
              label: l.squareModeDateTime,
            ),
          ],
          value: mode,
          onChanged: ref.read(squareStateProvider.notifier).setMode,
          semanticLabel: l.squareModeLabel,
          tightSegments: ZodiannLayout.of(context) == ZodiannLayout.phone,
        ),
      ],
    );
  }
}
