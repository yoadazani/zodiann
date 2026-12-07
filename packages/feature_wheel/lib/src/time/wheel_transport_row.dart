import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannIconButton,
        ZodiannIconButtonVariant,
        ZodiannLocalizations,
        ZodiannSize,
        ZodiannSpace,
        iconBack,
        iconFwd;

import '../state/wheel_state.dart';
import 'wheel_time_zone_label.dart';

/// The Time panel's transport row (WH-11, MASTER §7.3; ZOD-WHL-016): back,
/// play, forward, then the device's time zone at the end.
///
/// A tap moves the moment by one selected step. A button whose step would
/// leave the supported date range is disabled. The row follows the reading
/// direction, so in Hebrew back is on the right and points right (L-4).
class WheelTransportRow extends ConsumerStatefulWidget {
  /// The transport row.
  const WheelTransportRow({super.key});

  @override
  ConsumerState<WheelTransportRow> createState() => _WheelTransportRowState();
}

class _WheelTransportRowState extends ConsumerState<WheelTransportRow> {
  final FocusNode _back = FocusNode();
  final FocusNode _forward = FocusNode();

  /// Where the focus rests when its button disables: the gap between the
  /// buttons, which does nothing when activated and is not a Tab stop.
  final FocusNode _rest = FocusNode(skipTraversal: true);

  @override
  void dispose() {
    _back.dispose();
    _forward.dispose();
    _rest.dispose();
    super.dispose();
  }

  void _step(int units) {
    // A screen-reader tap sends no pointer event, so a focused text field is
    // left here, which applies its typed value before the step.
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorStateOfType<EditableTextState>() != null) {
      focus!.unfocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
    ref.read(wheelStateProvider.notifier).stepBy(units);
  }

  /// A button that disables while it has the focus hands it to [_rest].
  /// Otherwise it falls back to the step control, where Enter changes the step,
  /// or, if just dropped, Tab restarts from the top of the screen.
  void _releaseFocus(FocusNode node, int units) => ref.listen(
    wheelStateProvider.select((s) => s.canStepBy(units)),
    (_, can) {
      if (!can && node.hasFocus) _rest.requestFocus();
    },
  );

  @override
  Widget build(BuildContext context) {
    _releaseFocus(_back, -1);
    _releaseFocus(_forward, 1);
    final l10n = ZodiannLocalizations.of(context);
    final canBack = ref.watch(
      wheelStateProvider.select((s) => s.canStepBy(-1)),
    );
    final canForward = ref.watch(
      wheelStateProvider.select((s) => s.canStepBy(1)),
    );
    return Row(
      children: [
        ZodiannIconButton(
          icon: iconBack(),
          focusNode: _back,
          semanticLabel: l10n.wheelTimeStepBack,
          variant: ZodiannIconButtonVariant.boxed,
          onPressed: canBack ? () => _step(-1) : null,
        ),
        // Between the buttons in reading order, so Tab and Shift+Tab go on from
        // here to Forward or Back.
        Focus(
          focusNode: _rest,
          includeSemantics: false,
          child: const SizedBox(
            width: ZodiannSpace.s3,
            height: ZodiannSize.playButton,
          ),
        ),
        // The play button's place (ZOD-WHL-017).
        const SizedBox.square(dimension: ZodiannSize.playButton),
        const SizedBox(width: ZodiannSpace.s3),
        ZodiannIconButton(
          icon: iconFwd(),
          focusNode: _forward,
          semanticLabel: l10n.wheelTimeStepForward,
          variant: ZodiannIconButtonVariant.boxed,
          onPressed: canForward ? () => _step(1) : null,
        ),
        const SizedBox(width: ZodiannSpace.s3),
        const Expanded(child: WheelTimeZoneLabel()),
      ],
    );
  }
}
