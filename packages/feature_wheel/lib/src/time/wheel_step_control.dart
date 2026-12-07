import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLayout,
        ZodiannLocalizations,
        ZodiannSegment,
        ZodiannSegmentedControl,
        ZodiannSize,
        ZodiannSurfaces,
        ZodiannTextStyles;

import '../state/wheel_state.dart';

/// The Time panel's step size (WH-11, MASTER §7.3): a "Step" label over a
/// full-width Hour / Day / Week / 30 days segmented control (ZOD-WHL-015).
///
/// It reads and sets `wheelStateProvider`'s step. On a phone the four
/// segments share the row with the kit's tight padding; above it they are as
/// wide as their labels, from the start edge. ZOD-WHL-025 places it between
/// the date field and the transport row.
class WheelStepControl extends ConsumerWidget {
  /// The label and the control.
  const WheelStepControl({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final step = ref.watch(wheelStateProvider.select((s) => s.step));
    // The field label's look (kit `.field > .label`).
    final labelStyle = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The control's group carries the same word, so it is read once.
        ExcludeSemantics(child: Text(l.wheelTimeStep, style: labelStyle)),
        const SizedBox(height: ZodiannSize.stepLabelGap),
        ZodiannSegmentedControl<WheelStep>(
          segments: [
            ZodiannSegment(value: WheelStep.hour, label: l.wheelTimeStepHour),
            ZodiannSegment(value: WheelStep.day, label: l.wheelTimeStepDay),
            ZodiannSegment(value: WheelStep.week, label: l.wheelTimeStepWeek),
            ZodiannSegment(
              value: WheelStep.thirtyDays,
              label: l.wheelTimeStepThirtyDays,
            ),
          ],
          value: step,
          onChanged: ref.read(wheelStateProvider.notifier).setStep,
          semanticLabel: l.wheelTimeStep,
          tightSegments: ZodiannLayout.of(context) == ZodiannLayout.phone,
        ),
      ],
    );
  }
}
