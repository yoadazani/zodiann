import 'package:astro_core/astro_core.dart'
    show Body, BodyMotion, EphemerisResult, EphemerisSuccess, ZodiacPosition;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import '../canvas/sign_element.dart';
import '../state/wheel_state.dart';
import '../time/wheel_positions.dart';
import 'positions_rows.dart';

/// Stands for "no value" in a cell of a body whose position failed. A
/// placeholder, not copy: it is the same in every language.
const String _noValue = '—';

/// The positions table (ZOD-WHL-018, WH-15, MASTER §7.3): a row for each body
/// with its glyph and name, sign, position and motion. The row of the body
/// under the pointer is selected (DESIGN_DECISIONS D8).
///
/// [results] is the screen's own positions (`WheelScreen` computes them once
/// per moment); the table never asks the port. It watches the screen's state
/// only for the selected body, so a drag that keeps the same body selected
/// rebuilds nothing.
///
/// Tapping a row with a position pauses playback and turns the wheel until that
/// body is under the pointer (ZOD-WHL-019, WH-13), at once when the system
/// asks for reduced motion. The target is read from [results] after the next
/// frame, so they must be built from the state's moment.
///
/// Needs a bounded width and sits in a panel that clips (`Clip.antiAlias`), as
/// `ZodiannTable` says. The layout follows the screen's width, not the
/// table's.
class WheelPositionsTable extends ConsumerStatefulWidget {
  /// A table over [results], one row for each body.
  const WheelPositionsTable({super.key, required this.results});

  /// The result for each body. A body that is missing or failed has a row with
  /// no position.
  final Map<Body, EphemerisResult> results;

  @override
  ConsumerState<WheelPositionsTable> createState() =>
      _WheelPositionsTableState();
}

class _WheelPositionsTableState extends ConsumerState<WheelPositionsTable> {
  /// Pauses, then turns to [body] where it is at the paused moment. A playback
  /// step, or a date committed by this same touch, may have moved the moment
  /// since the table was last built.
  void _snapToBody(Body body, {required bool animate}) {
    final controller = ref.read(wheelStateProvider.notifier)..pause();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.results[body] case EphemerisSuccess(:final position)) {
          controller.snapTo(position.longitude, animate: animate);
        }
      })
      // A post-frame callback alone asks for no frame.
      ..scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final results = widget.results;
    // Android's "Remove animations" and iOS's "Reduce Motion" are two flags.
    final animate =
        !(MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.reduceMotionOf(context));
    final longitudes = wheelLongitudes(results);
    final selected = ref.watch(
      wheelStateProvider.select(
        (state) => bodyUnderPointer(longitudes, state.pointerLongitude),
      ),
    );
    final strings = ZodiannLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    // The kit's compact range is `max-width: 1100px`, inclusive.
    final density = width <= ZodiannBreakpoints.desktop
        ? ZodiannTableDensity.compact
        : ZodiannTableDensity.regular;
    // Below the tablet breakpoint the Motion column and the sign names go and
    // the retrograde mark moves beside the position (wheel.html, 700 px).
    final phone = width < ZodiannBreakpoints.tablet;
    // The kit's `.tbl` sizes its columns from their content; these shares
    // approximate what Chrome measured there (test/fixtures/positions_table).
    return ZodiannTable(
      density: density,
      columns: [
        ZodiannTableColumn(
          label: strings.tableColumnBody,
          flex: phone ? 4.9 : 3.1,
        ),
        ZodiannTableColumn(
          label: strings.tableColumnSign,
          flex: phone ? 1.85 : 2.6,
        ),
        ZodiannTableColumn(
          label: strings.tableColumnPosition,
          flex: phone ? 3.2 : 1.75,
        ),
        if (!phone)
          ZodiannTableColumn(label: strings.tableColumnMotion, flex: 2.55),
      ],
      rows: [
        for (final row in positionsRows(results))
          ZodiannTableRow(
            key: ValueKey(row.body),
            selected: row.body == selected,
            // No position, nowhere to turn to: the row stays read-only.
            onTap: row.position == null
                ? null
                : () => _snapToBody(row.body, animate: animate),
            semanticLabel: row.position == null
                ? null
                : strings.wheelSnapToBody(strings.bodyName(row.body)),
            cells: [
              _BodyCell(body: row.body),
              _SignCell(position: row.position, showName: !phone),
              _PositionCell(
                position: row.position,
                motion: phone ? row.motion : null,
              ),
              if (!phone) _MotionCell(motion: row.motion),
            ],
          ),
      ],
    );
  }
}

/// A glyph centred in a box of [box], in [color].
class _GlyphBox extends StatelessWidget {
  const _GlyphBox({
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

class _BodyCell extends StatelessWidget {
  const _BodyCell({required this.body});

  final Body body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ZodiannSize.positionsBodyGap,
      children: [
        _GlyphBox(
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

class _SignCell extends StatelessWidget {
  const _SignCell({required this.position, required this.showName});

  final ZodiacPosition? position;

  /// Whether the sign's name is written. Without it (the phone) the glyph is
  /// all that shows, so the cell speaks the name instead.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final sign = position?.sign;
    if (sign == null) return const ExcludeSemantics(child: Text(_noValue));
    final theme = Theme.of(context);
    final name = ZodiannLocalizations.of(context).signName(sign);
    final glyph = _GlyphBox(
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

class _PositionCell extends StatelessWidget {
  const _PositionCell({required this.position, required this.motion});

  final ZodiacPosition? position;

  /// The motion to mark after the position (the phone, which has no Motion
  /// column), or null for none.
  final BodyMotion? motion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.extension<ZodiannTextStyles>()!.body.copyWith(
      fontWeight: FontWeight.w500,
      color: theme.extension<ZodiannSurfaces>()!.text,
    );
    final position = this.position;
    if (position == null) {
      return Semantics(
        label: ZodiannLocalizations.of(context).wheelPositionNone,
        child: ExcludeSemantics(child: Text(_noValue, style: style)),
      );
    }
    final degree = Text(
      position.degreeMinute,
      textDirection: TextDirection.ltr,
      style: style,
    );
    final word = switch (motion) {
      BodyMotion.retrograde => ZodiannLocalizations.of(
        context,
      ).motionRetrograde,
      BodyMotion.meanRetrograde => ZodiannLocalizations.of(context).motionMean,
      _ => null,
    };
    if (word == null) return degree;
    final styles = theme.extension<ZodiannTextStyles>()!;
    // The kit's `.retro` takes the cell's size: the phone is compact, 13.
    final mark = styles.glyph.copyWith(
      fontSize: styles.small.fontSize,
      fontWeight: FontWeight.w600,
      color: theme.extension<AspectColors>()!.hard,
    );
    // A position with its mark that does not fit the column scales down: a
    // number is never cut.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: ZodiannSpace.s1,
        children: [
          degree,
          // The Motion column is gone, so the mark speaks the word.
          Semantics(
            label: word,
            child: ExcludeSemantics(
              child: Text(ZodiannGlyphs.retrograde, style: mark),
            ),
          ),
        ],
      ),
    );
  }
}

class _MotionCell extends StatelessWidget {
  const _MotionCell({required this.motion});

  final BodyMotion? motion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final strings = ZodiannLocalizations.of(context);
    final base = styles.small.copyWith(color: surfaces.text);
    return switch (motion) {
      null => const ExcludeSemantics(child: Text(_noValue)),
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
