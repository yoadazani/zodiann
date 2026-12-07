import 'package:astro_core/astro_core.dart' show Body, BodyMotion, ZodiacSign;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../canvas/sign_element.dart';

// The glyph-and-name cells the positions table (ZOD-WHL-018) and the degree
// crossings (ZOD-WHL-021) share. Not exported from the package.

/// Stands for "no value" in a cell of a body whose position failed. A
/// placeholder, not copy: it is the same in every language.
const String noValue = '—';

/// A glyph centred in a box of [box], in [color].
class GlyphBox extends StatelessWidget {
  const GlyphBox({
    super.key,
    required this.glyph,
    required this.size,
    required this.box,
    required this.color,
  });

  final String glyph;
  final double size;
  final double box;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context)
        .extension<ZodiannTextStyles>()!
        .glyph
        .copyWith(fontSize: size, color: color);
    return ExcludeSemantics(
      child: SizedBox(
        width: box,
        child: Center(
          child: Text(
            glyph,
            style: style,
            // Keeps a glyph from a fallback font on the primary font's
            // baseline, as the wheel's body markers do.
            strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
          ),
        ),
      ),
    );
  }
}

/// A shared table cell.
class BodyNameCell extends StatelessWidget {
  const BodyNameCell({super.key, required this.body});

  final Body body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ZodiannSize.positionsBodyGap,
      children: [
        GlyphBox(
          glyph: ZodiannGlyphs.body(body),
          size: ZodiannSize.positionsBodyGlyph,
          box: ZodiannSize.positionsBodyGlyphBox,
          color: theme.extension<BodyColors>()!.of(body),
        ),
        Flexible(child: Text(ZodiannLocalizations.of(context).bodyName(body))),
      ],
    );
  }
}

/// A shared table cell.
class SignNameCell extends StatelessWidget {
  const SignNameCell({super.key, required this.sign, required this.showName});

  /// The sign, or null for none.
  final ZodiacSign? sign;

  /// Whether the sign's name is written. Without it (the phone) the glyph is
  /// all that shows, so the cell speaks the name instead.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final sign = this.sign;
    if (sign == null) return const ExcludeSemantics(child: Text(noValue));
    final theme = Theme.of(context);
    final name = ZodiannLocalizations.of(context).signName(sign);
    final glyph = GlyphBox(
      glyph: ZodiannGlyphs.signs[sign.index],
      size: ZodiannSize.positionsSignGlyph,
      box: ZodiannSize.positionsSignGlyphBox,
      color: elementColor(theme.extension<ZodiacColors>()!, elementOf(sign)),
    );
    if (!showName) return Semantics(label: name, child: glyph);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ZodiannSize.positionsSignGap,
      children: [
        glyph,
        Flexible(child: Text(name)),
      ],
    );
  }
}

/// A shared table cell.
class MotionCell extends StatelessWidget {
  const MotionCell({super.key, required this.motion});

  final BodyMotion? motion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final strings = ZodiannLocalizations.of(context);
    final base = styles.small.copyWith(color: surfaces.text);
    return switch (motion) {
      null => const ExcludeSemantics(child: Text(noValue)),
      BodyMotion.direct => Text(
        strings.motionDirect,
        style: base.copyWith(color: surfaces.text2),
      ),
      BodyMotion.retrograde => _marked(context, base, strings.motionRetrograde),
      BodyMotion.meanRetrograde => _marked(context, base, strings.motionMean),
    };
  }

  /// `℞` in `asp-hard` 600, then the [word] (kit `.retro`). The mark is not
  /// spoken: the word says it.
  Widget _marked(BuildContext context, TextStyle base, String word) {
    final theme = Theme.of(context);
    final mark = theme.extension<ZodiannTextStyles>()!.glyph.copyWith(
      fontSize: base.fontSize,
      fontWeight: FontWeight.w600,
      color: theme.extension<AspectColors>()!.hard,
    );
    // A space then the localized word: the text is passed by variable, not as
    // a literal (L-8).
    final spaced = ' $word';
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: ZodiannGlyphs.retrograde, style: mark),
          TextSpan(text: spaced),
        ],
      ),
      semanticsLabel: word,
    );
  }
}
