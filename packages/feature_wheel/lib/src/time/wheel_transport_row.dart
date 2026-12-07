import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannIconButton,
        ZodiannIconButtonVariant,
        ZodiannLocalizations,
        ZodiannPlayButton,
        ZodiannSize,
        ZodiannSpace,
        iconBack,
        iconFwd;

import '../state/wheel_state.dart';
import 'wheel_time_zone_label.dart';

/// The Time panel's transport row (WH-11, MASTER §7.3; ZOD-WHL-016, 017):
/// back, play, forward, then the device's time zone at the end.
///
/// Back and forward move the moment by one selected step. Play starts and
/// stops [WheelController.play]; stepping while it plays does not stop it. A
/// button whose step would leave the supported date range is disabled, play
/// only while it is not playing. The row follows the reading direction, so in
/// Hebrew back is on the right and points right (L-4).
class WheelTransportRow extends ConsumerStatefulWidget {
  /// The transport row.
  const WheelTransportRow({super.key});

  @override
  ConsumerState<WheelTransportRow> createState() => _WheelTransportRowState();
}

class _WheelTransportRowState extends ConsumerState<WheelTransportRow> {
  final FocusNode _back = FocusNode();
  final FocusNode _play = FocusNode();
  final FocusNode _forward = FocusNode();

  /// Where the focus rests when its button disables: the gap after Back,
  /// which does nothing when activated and is not a Tab stop.
  final FocusNode _rest = FocusNode(skipTraversal: true);

  @override
  void dispose() {
    _back.dispose();
    _play.dispose();
    _forward.dispose();
    _rest.dispose();
    super.dispose();
  }

  /// A screen-reader tap sends no pointer event, so a focused text field is
  /// left here, which applies its typed value before the button acts.
  void _leaveTextField() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorStateOfType<EditableTextState>() != null) {
      focus!.unfocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
    }
  }

  void _step(int units) {
    _leaveTextField();
    ref.read(wheelStateProvider.notifier).stepBy(units);
  }

  void _togglePlayback() {
    _leaveTextField();
    final controller = ref.read(wheelStateProvider.notifier);
    ref.read(wheelStateProvider).playing
        ? controller.pause()
        : controller.play();
  }

  static bool _canBack(WheelState s) => s.canStepBy(-1);
  static bool _canPlay(WheelState s) => s.playing || s.canStepBy(1);
  static bool _canForward(WheelState s) => s.canStepBy(1);

  /// A button that disables while it has the focus hands it to [_rest].
  /// Otherwise it falls back to the step control, where Enter changes the step,
  /// or, if just dropped, Tab restarts from the top of the screen.
  void _releaseFocus(FocusNode node, bool Function(WheelState) enabled) =>
      ref.listen(wheelStateProvider.select(enabled), (_, can) {
        if (!can && node.hasFocus) _rest.requestFocus();
      });

  @override
  Widget build(BuildContext context) {
    _releaseFocus(_back, _canBack);
    _releaseFocus(_play, _canPlay);
    _releaseFocus(_forward, _canForward);
    final l10n = ZodiannLocalizations.of(context);
    final canBack = ref.watch(wheelStateProvider.select(_canBack));
    final canPlay = ref.watch(wheelStateProvider.select(_canPlay));
    final canForward = ref.watch(wheelStateProvider.select(_canForward));
    final playing = ref.watch(wheelStateProvider.select((s) => s.playing));
    return Row(
      children: [
        ZodiannIconButton(
          icon: iconBack(),
          focusNode: _back,
          semanticLabel: l10n.wheelTimeStepBack,
          variant: ZodiannIconButtonVariant.boxed,
          onPressed: canBack ? () => _step(-1) : null,
        ),
        // After Back in reading order, so from here Tab goes on to Play (past it
        // when it is disabled) and Shift+Tab to Back.
        Focus(
          focusNode: _rest,
          includeSemantics: false,
          child: const SizedBox(
            width: ZodiannSpace.s3,
            height: ZodiannSize.playButton,
          ),
        ),
        ZodiannPlayButton(
          playing: playing,
          focusNode: _play,
          semanticLabel: playing ? l10n.wheelTimePause : l10n.wheelTimePlay,
          onPressed: canPlay ? _togglePlayback : null,
        ),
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
