import 'package:astro_core/astro_core.dart' show Body, ZodiacPosition;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// One body near the pointer: its glyph, name and position in a passive pill
/// (wheel.html `.near .chip`). Not a control: `ZodiannBodyChip` is the
/// toggleable one.
///
/// A screen reader reads it as one node, name then position; the glyph is
/// decorative.
class PointerChip extends StatelessWidget {
  /// A chip for [body] at [longitude].
  const PointerChip({super.key, required this.body, required this.longitude});

  /// Which body.
  final Body body;

  /// Its ecliptic longitude, in degrees.
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final text = styles.small.copyWith(color: surfaces.text);
    final glyph = styles.glyph.copyWith(
      fontSize: ZodiannSize.pointerChipGlyph,
      color: theme.extension<BodyColors>()!.of(body),
    );
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(
          minHeight: ZodiannSize.pointerChipHeight,
        ),
        // The container adds the 1 px border to this padding, as the kit's
        // padding sits inside its border.
        padding: const EdgeInsetsDirectional.only(
          start: ZodiannSize.pointerChipPaddingStart,
          end: ZodiannSize.pointerChipPaddingEnd,
        ),
        decoration: BoxDecoration(
          color: surfaces.bgRaised,
          borderRadius: ZodiannRadius.chip,
          border: Border.all(color: surfaces.line, width: ZodiannSize.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: ZodiannSpace.s2,
          children: [
            ExcludeSemantics(
              child: Text(
                ZodiannGlyphs.body(body),
                style: glyph,
                // Keeps a glyph from a fallback font (☉) on the primary
                // font's baseline, as the wheel's body markers do.
                strutStyle: StrutStyle.fromTextStyle(
                  glyph,
                  forceStrutHeight: true,
                ),
              ),
            ),
            // The position moves under the name when both do not fit on one
            // line, and a long name wraps: neither is ever cut.
            Flexible(
              child: Wrap(
                spacing: ZodiannSpace.s2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    ZodiannLocalizations.of(context).bodyName(body),
                    style: text,
                  ),
                  Text(
                    ZodiacPosition.fromLongitude(longitude).degreeMinute,
                    textDirection: TextDirection.ltr,
                    style: text.copyWith(color: surfaces.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
