import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../app_version.dart';

/// The About screen's hero (ZOD-ABT-001; MASTER §9, `screens/05-*`, kit
/// `.hero`): the logo at 132, the "Zodiann" wordmark, the version line and the
/// one-sentence purpose.
///
/// From tablet width up it is a row, the logo at the start and the text 32
/// beside it; on a phone a column, the logo above the text with 16 between.
/// The text block is the wordmark (56/300, phone 40), the version line (the
/// version in `text-2`, then the build date in `text-3`, 12 apart) and the
/// purpose (16 with line height 1.6, phone 14; at most `62ch` wide). The row
/// mirrors in Hebrew by direction alone.
///
/// [buildDate] is the date the app was built as `YYYY.MM.DD`, or null when the
/// build has none (a debug or profile build, `flutter run`): then the version
/// stands alone, with no placeholder. The build number is never shown.
class AboutHero extends StatelessWidget {
  /// The hero, with the app's [buildDate] (null when it has none).
  const AboutHero({super.key, required this.buildDate});

  /// The build date as `YYYY.MM.DD`, or null.
  final String? buildDate;

  // The kit's `.hero p { max-width: 62ch }`: CSS `ch` is the advance of "0".
  static const int _purposeCharacters = 62;

  // The glyph whose advance is CSS `ch`; a measuring probe, never shown.
  static const String _zero = '0';

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final phone = ZodiannLayout.of(context) == ZodiannLayout.phone;

    // The purpose at 16 / 1.6 is not a token role (the nearest, `body`, is 14
    // / 1.45), so it is the kit rule applied to the body role: family and
    // colour stay the token's.
    final purposeStyle = styles.body.copyWith(
      fontSize: phone ? null : 16,
      height: 1.6,
    );
    final zero = TextPainter(
      text: TextSpan(text: _zero, style: purposeStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final purposeMaxWidth = _purposeCharacters * zero.width;
    zero.dispose();

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.appTitle,
          style: phone ? styles.heroWordmarkPhone : styles.heroWordmark,
        ),
        const SizedBox(height: ZodiannSpace.s2),
        Wrap(
          spacing: ZodiannSpace.s3,
          runSpacing: ZodiannSpace.s1,
          children: [
            Text(
              l.aboutVersion(BidiIsolate.ltr(context, appVersion)),
              style: styles.body.copyWith(color: surfaces.text2),
            ),
            if (buildDate != null)
              Text(
                l.aboutBuildDate(BidiIsolate.unit(context, buildDate!)),
                style: styles.body.copyWith(color: surfaces.text3),
              ),
          ],
        ),
        const SizedBox(height: ZodiannSpace.s4),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: purposeMaxWidth),
          child: Text(l.aboutPurpose, style: purposeStyle),
        ),
      ],
    );

    const logo = ZodiannLogo(size: ZodiannSize.logoAbout);
    if (phone) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZodiannSpace.s1,
          vertical: ZodiannSpace.s5,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            logo,
            const SizedBox(height: ZodiannSpace.s4),
            text,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZodiannSpace.s4,
        vertical: ZodiannSpace.s8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          logo,
          const SizedBox(width: ZodiannSpace.s8),
          Flexible(child: text),
        ],
      ),
    );
  }
}
