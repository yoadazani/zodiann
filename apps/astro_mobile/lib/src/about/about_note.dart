import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A note block on the About screen (ZOD-ABT-006; kit `about.html` `.note`):
/// a panel holding an icon and, beside it, a bold title over a short text.
///
/// The Privacy block is one; the "Not advice" notice (ZOD-ABT-005) is the
/// same shape with another icon. The icon is decorative (the title names the
/// block). The row mirrors in Hebrew by direction alone; the title and text
/// wrap and are never truncated.
class AboutNote extends StatelessWidget {
  /// A note with an [icon], a [title] and a [text].
  const AboutNote({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
  });

  /// The leading icon, drawn in the accent-strong colour.
  final ZodiannIconData icon;

  /// The bold title.
  final String title;

  /// The text under the title.
  final String text;

  // The kit's `.note p { line-height: 1.55 }`: not a token role (the nearest,
  // `small`, is 1.45), so the rule is applied to the small role.
  static const double _textHeight = 1.55;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;

    return ZodiannPanel(
      // The kit sets `.note { padding: var(--s5) }` with no phone override, so
      // it is 20 here on a phone too (not the layout's 16).
      bodyPadding: const EdgeInsets.all(ZodiannSpace.s5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZodiannIcon(icon, color: surfaces.accentStrong),
          const SizedBox(width: ZodiannSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The kit's `<b>` is bold (700); IBM Plex is bundled to 600,
                // the heaviest weight, which the body role is raised to.
                Text(
                  title,
                  style: styles.body.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: ZodiannSpace.s1),
                Text(
                  text,
                  style: styles.small.copyWith(
                    color: surfaces.text2,
                    height: _textHeight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
