import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannPanelHead,
        ZodiannSegment,
        ZodiannSegmentedControl,
        ZodiannSurfaces,
        ZodiannTextStyles;

import 'state/wheel_state.dart';

/// The wheel panel's head (WH-9, MASTER §7.3): the "Rotate wheel" / "Change
/// date" segmented control at the start, and a one-line hint at the end edge
/// that follows the mode (ZOD-WHL-010).
///
/// It is a `ZodiannPanelHead`, so the hint sits at the end edge as the kit's
/// `.panel-head .end` does and drops below the control on a phone. It reads
/// and sets `wheelStateProvider`'s drag mode. ZOD-WHL-025 puts it at the top
/// of the wheel `ZodiannPanel`.
class WheelDragModeBar extends ConsumerWidget {
  /// The drag-mode control and its hint.
  const WheelDragModeBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final mode = ref.watch(wheelStateProvider.select((s) => s.dragMode));
    // 12 regular `text-2` (kit `.drag-hint`): `label` is 12 medium and no role
    // is 12 regular, so one inline `copyWith` rather than a new role.
    final hintStyle = theme.extension<ZodiannTextStyles>()!.label.copyWith(
      fontWeight: FontWeight.w400,
      color: theme.extension<ZodiannSurfaces>()!.text2,
    );
    return ZodiannPanelHead(
      leading: ZodiannSegmentedControl<WheelDragMode>(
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
      end: Text(
        mode == WheelDragMode.rotateWheel
            ? l.wheelDragRotateHint
            : l.wheelDragChangeDateHint,
        style: hintStyle,
      ),
    );
  }
}
