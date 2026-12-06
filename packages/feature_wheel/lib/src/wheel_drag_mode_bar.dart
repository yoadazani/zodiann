import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannSegment,
        ZodiannSegmentedControl,
        ZodiannSpace,
        ZodiannSurfaces,
        ZodiannTextStyles;

import 'state/wheel_state.dart';

/// The wheel panel head's drag-mode control (WH-9, MASTER §7.3): the "Rotate
/// wheel" / "Change date" segmented control and a one-line hint that follows
/// the mode (ZOD-WHL-010).
///
/// It reads and sets `wheelStateProvider`'s drag mode. ZOD-WHL-025 places it
/// in the panel head; where the hint does not fit beside the control it drops
/// to its own line.
class WheelDragModeBar extends ConsumerWidget {
  /// The drag-mode control and its hint.
  const WheelDragModeBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final mode = ref.watch(wheelStateProvider.select((s) => s.dragMode));
    final hintStyle = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      fontWeight: FontWeight.w400,
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: ZodiannSpace.s3,
      runSpacing: ZodiannSpace.s2,
      children: [
        ZodiannSegmentedControl<WheelDragMode>(
          segments: [
            ZodiannSegment(
              value: WheelDragMode.rotateWheel,
              label: l.wheelDragRotate,
              icon: ZodiannIcons.rotate,
            ),
            ZodiannSegment(
              value: WheelDragMode.changeDate,
              label: l.wheelDragChangeDate,
              icon: ZodiannIcons.datewheel,
            ),
          ],
          value: mode,
          onChanged: ref.read(wheelStateProvider.notifier).setDragMode,
        ),
        Text(
          mode == WheelDragMode.rotateWheel
              ? l.wheelDragRotateHint
              : l.wheelDragChangeDateHint,
          style: hintStyle,
        ),
      ],
    );
  }
}
