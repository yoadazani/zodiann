import 'package:material_ui/material_ui.dart';

import '../icons/zodiann_icon.dart';
import '../icons/zodiann_icons.g.dart';
import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/zodiann_surfaces.dart';
import 'zodiann_pressable.dart';

/// The round play button (MASTER §7.3 "Transport", kit.css `.play` and
/// `.play.on`; ZOD-WHL-017): a 48 px `accent` disc with a play glyph, which
/// while [playing] is an `accent` ring with a pause glyph. The two looks swap
/// at once.
///
/// It behaves as `ZodiannButton` does (UI-004 hover, press, keyboard focus
/// ring, disabled at 42 % when [onPressed] is null) through the shared
/// `ZodiannPressable`. [semanticLabel] is its accessible name; the caller
/// names the action a press would take.
///
/// Keep at least 4 px of unclipped space around it for the focus ring.
class ZodiannPlayButton extends StatelessWidget {
  const ZodiannPlayButton({
    super.key,
    required this.playing,
    required this.semanticLabel,
    required this.onPressed,
    this.focusNode,
  });

  /// Whether to draw the pause ring instead of the play disc.
  final bool playing;

  /// The accessible name (the button has no visible label).
  final String semanticLabel;

  /// Called on activation. Null disables the button.
  final VoidCallback? onPressed;

  /// An optional focus node.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    return ZodiannPressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      focusNode: focusNode,
      focusRingRadius: ZodiannSize.playButton / 2,
      child: SizedBox.square(
        dimension: ZodiannSize.playButton,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: playing ? null : s.accent,
            border: playing
                ? Border.all(color: s.accent, width: ZodiannSize.playRing)
                : null,
          ),
          child: Center(
            child: ZodiannIcon(
              playing ? ZodiannIcons.pause : ZodiannIcons.play,
              size: ZodiannSize.icon,
              color: playing ? s.accentStrong : s.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}
