import 'package:material_ui/material_ui.dart';

import '../icons/zodiann_icon.dart';
import '../icons/zodiann_icon_data.dart';
import '../theme/tokens/zodiann_dimensions.dart';
import '../theme/tokens/zodiann_states.dart';
import '../theme/zodiann_surfaces.dart';
import '../theme/zodiann_text_styles.dart';

/// Which banner (MASTER.md §10 "Feedback").
enum ZodiannBannerVariant {
  /// `accent-soft` fill and `accent-line` border: the SQ-6 messages and the
  /// ΔT and range warnings (R-2).
  neutral,

  /// `danger-soft` fill and a `danger` border: unavailable storage (NFR-R1).
  danger,
}

/// An inline banner (ZOD-UI-012; kit.css `.banner`): an icon and a message
/// that wraps, in a box that takes its parent's width.
///
/// [message] is a localized string from the caller (L-8), and so is the
/// choice of [icon]: the component sheet uses `info` for a plain notice and
/// `alert` for a warning. The icon and the words carry the meaning, never
/// colour alone (NFR-X4).
///
/// The banner is one semantics node, a live region labelled with [message],
/// so a screen reader announces a banner that appears.
class ZodiannBanner extends StatelessWidget {
  /// A banner of [variant] showing [icon] and [message].
  const ZodiannBanner({
    super.key,
    required this.variant,
    required this.icon,
    required this.message,
  });

  /// Which banner.
  final ZodiannBannerVariant variant;

  /// The leading icon, drawn 16 px in the variant's icon colour.
  final ZodiannIconData icon;

  /// The localized text.
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final danger = variant == ZodiannBannerVariant.danger;
    final fill = danger ? s.dangerSoft : s.accentSoft;
    final border = danger
        ? s.danger.withValues(alpha: ZodiannStates.bannerDangerBorderOpacity)
        : s.accentLine;
    // kit.css `.banner svg` is `accent-strong` for both variants: the inline
    // red on the sheet's danger banner colours its wrapper, not the icon.
    final iconColor = s.accentStrong;

    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: ZodiannRadius.control,
          border: Border.all(color: border, width: ZodiannSize.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: ZodiannSpace.s3,
            horizontal: ZodiannSpace.s4,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  top: ZodiannSize.bannerIconNudge,
                ),
                child: ZodiannIcon(
                  icon,
                  size: ZodiannSize.iconSmall,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: ZodiannSpace.s3),
              Expanded(
                child: Text(
                  message,
                  style: styles.small.copyWith(color: s.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
