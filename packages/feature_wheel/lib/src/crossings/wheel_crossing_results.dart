import 'package:astro_core/astro_core.dart'
    show BodyMotion, Crossing, ZodiacPosition;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone, localWallClock;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../canvas/sign_element.dart';
import '../table/glyph_cells.dart';
import '../time/wheel_clock.dart';
import '../time/wheel_time_format.dart';
import 'crossing_filter.dart';
import 'crossing_row.dart';

/// The degree-crossings rows (ZOD-WHL-021, WH-17, WH-18, MASTER §7.3): a
/// five-column table above 1100 px of view width, a two-line list at and below
/// it (DESIGN_DECISIONS D9, NFR-C2).
///
/// The rows are shown in the order given, in the device's zone. They scroll
/// inside at most [ZodiannSize.crossingListMaxHeight], with a fade at the
/// bottom while more remain. Needs a bounded width; [rows] is not empty.
///
/// A row is a button (ZOD-WHL-022, WH-19): a tap, Enter, Space or a screen
/// reader reports it to [onSelected].
class WheelCrossingResults extends ConsumerWidget {
  /// The results over [rows].
  const WheelCrossingResults({
    super.key,
    required this.rows,
    required this.onSelected,
  });

  /// The crossings to show.
  final List<Crossing> rows;

  /// Called with the activated row's crossing.
  final ValueChanged<Crossing> onSelected;

  /// The fade over the bottom of the scroll area.
  static const Key fadeKey = ValueKey<String>('wheel-crossings-fade');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zone = ref.watch(wheelTimeZoneProvider);
    final l10n = ZodiannLocalizations.of(context);
    // The kit's compact range is `max-width: 1100px`, inclusive.
    final wide = MediaQuery.sizeOf(context).width > ZodiannBreakpoints.desktop;
    final columns = [
      ZodiannTableColumn(
        label: l10n.crossingsColumnDateTime,
        flex: ZodiannSize.crossingTableDateFlex,
      ),
      ZodiannTableColumn(
        label: l10n.tableColumnBody,
        flex: ZodiannSize.crossingTableBodyFlex,
      ),
      ZodiannTableColumn(
        label: l10n.tableColumnSign,
        flex: ZodiannSize.crossingTableSignFlex,
      ),
      ZodiannTableColumn(
        label: l10n.crossingsFilterDegree,
        flex: ZodiannSize.crossingTableDegreeFlex,
      ),
      ZodiannTableColumn(
        label: l10n.tableColumnMotion,
        flex: ZodiannSize.crossingTableMotionFlex,
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: ZodiannSize.crossingListMaxHeight,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide) ZodiannTableHeader(columns: columns),
          Flexible(
            child: _FadingScroll(
              child: ListView.builder(
                shrinkWrap: true,
                // Without it the list takes the screen's own padding: the app
                // shell draws behind the top bar.
                padding: EdgeInsets.zero,
                itemCount: rows.length,
                itemBuilder: (context, i) => MergeSemantics(
                  child: wide
                      ? _tableRow(context, columns, rows[i], zone, i)
                      : _ListRow(
                          crossing: rows[i],
                          zone: zone,
                          isLast: i == rows.length - 1,
                          onTap: () => onSelected(rows[i]),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableRow(
    BuildContext context,
    List<ZodiannTableColumn> columns,
    Crossing crossing,
    LocalTimeZone zone,
    int index,
  ) {
    final position = crossingPosition(crossing);
    return ZodiannTableRow(
      columns: columns,
      isLast: index == rows.length - 1,
      onTap: () => onSelected(crossing),
      semanticLabel: ZodiannLocalizations.of(context).crossingsShowOnWheel,
      cells: [
        _DateAndTime(
          wall: localWallClock(crossingDisplayInstant(crossing), zone),
        ),
        BodyNameCell(body: crossing.body),
        SignNameCell(sign: position.sign, showName: true),
        Text(wholeDegree(position.degree), textDirection: TextDirection.ltr),
        MotionCell(motion: crossingMotion(crossing)),
      ],
    );
  }
}

/// Writes [text] on one line, scaled down when it does not fit: a date or a
/// time is never cut. Left to right in either language (L-7), at the start edge
/// of the surrounding direction.
class _Whole extends StatelessWidget {
  const _Whole(this.text);

  final InlineSpan text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text.rich(text, textDirection: TextDirection.ltr),
  );
}

/// The table's first cell: the date, two spaces, the time in `text-3`.
class _DateAndTime extends StatelessWidget {
  const _DateAndTime({required this.wall});

  final DateTime wall;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final date = formatWallDate(wall, hebrew: hebrew);
    // Passed by variable, not as a literal (L-8).
    final time = '  ${formatWallTime(wall)}';
    return _Whole(
      TextSpan(
        text: date,
        children: [
          TextSpan(
            text: time,
            style: TextStyle(color: s.text3),
          ),
        ],
      ),
    );
  }
}

/// A list row (wheel.html `.xrow`): the body's glyph, the date and time over
/// "Body → Sign", then the sign's glyph, the degree and ℞.
class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.crossing,
    required this.zone,
    required this.isLast,
    required this.onTap,
  });

  final Crossing crossing;
  final LocalTimeZone zone;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final l10n = ZodiannLocalizations.of(context);
    final position = crossingPosition(crossing);
    final wall = localWallClock(crossingDisplayInstant(crossing), zone);
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final when = styles.body.copyWith(
      fontWeight: FontWeight.w500,
      color: s.text,
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ZodiannSpace.s4,
        vertical: ZodiannSize.crossingRowPaddingBlock,
      ),
      child: Row(
        spacing: ZodiannSpace.s3,
        children: [
          GlyphBox(
            glyph: ZodiannGlyphs.body(crossing.body),
            size: ZodiannSize.crossingRowGlyph,
            box: ZodiannSize.crossingRowGlyphBox,
            color: theme.extension<BodyColors>()!.of(crossing.body),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ZodiannSize.crossingRowLineGap,
              children: [
                // Date then time, left to right in either language (kit
                // `.when .num`), at the start edge. The line breaks only
                // between the two.
                Wrap(
                  textDirection: TextDirection.ltr,
                  alignment: hebrew ? WrapAlignment.end : WrapAlignment.start,
                  spacing: ZodiannSpace.s2,
                  children: [
                    _Whole(
                      TextSpan(
                        text: formatWallDate(wall, hebrew: hebrew),
                        style: when,
                      ),
                    ),
                    _Whole(
                      TextSpan(
                        text: formatWallTime(wall),
                        style: when.copyWith(color: s.text3),
                      ),
                    ),
                  ],
                ),
                Text(
                  l10n.crossingsRowMove(
                    l10n.bodyName(crossing.body),
                    l10n.signName(position.sign),
                  ),
                  style: styles.label.copyWith(
                    fontWeight: FontWeight.w400,
                    color: s.text2,
                  ),
                ),
              ],
            ),
          ),
          _ListEnd(position: position, motion: crossingMotion(crossing)),
        ],
      ),
    );
    final target = _TappableRow(
      onTap: onTap,
      semanticLabel: l10n.crossingsShowOnWheel,
      child: row,
    );
    if (isLast) return target;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: s.lineSoft, width: ZodiannSize.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: ZodiannSize.hairline),
        child: target,
      ),
    );
  }
}

/// A list row's interaction, as `ZodiannTableRow` has it: a `surface-2` fill on
/// hover, a `focus` ring inside the edge for the keyboard (so no clip hides
/// it), activation by tap, Enter, Space or a screen reader.
class _TappableRow extends StatefulWidget {
  const _TappableRow({
    required this.onTap,
    required this.semanticLabel,
    required this.child,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final Widget child;

  @override
  State<_TappableRow> createState() => _TappableRowState();
}

class _TappableRowState extends State<_TappableRow> {
  bool _hover = false;
  bool _focusRing = false;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    return Semantics(
      container: true,
      button: true,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (v) {
          if (_focusRing != v) setState(() => _focusRing = v);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.onTap,
            child: Stack(
              children: [
                if (_hover)
                  Positioned.fill(child: ColoredBox(color: s.surface2)),
                // Keyed so the fill added above does not rebuild the row.
                KeyedSubtree(
                  key: const ValueKey<String>('wheel-crossing-row'),
                  child: widget.child,
                ),
                if (_focusRing)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: s.focus,
                            width: ZodiannStates.focusRingWidth,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The end of a list row: the sign's glyph, the degree and, for a retrograde
/// body or the node, ℞.
class _ListEnd extends StatelessWidget {
  const _ListEnd({required this.position, required this.motion});

  final ZodiacPosition position;
  final BodyMotion motion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final styles = theme.extension<ZodiannTextStyles>()!;
    final l10n = ZodiannLocalizations.of(context);
    final degree = styles.body.copyWith(
      fontWeight: FontWeight.w500,
      color: theme.extension<ZodiannSurfaces>()!.text,
    );
    final word = switch (motion) {
      BodyMotion.retrograde => l10n.motionRetrograde,
      BodyMotion.meanRetrograde => l10n.motionMean,
      BodyMotion.direct => null,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ZodiannSize.crossingRowEndGap,
      children: [
        GlyphBox(
          glyph: ZodiannGlyphs.signs[position.sign.index],
          size: ZodiannSize.positionsSignGlyph,
          box: ZodiannSize.positionsSignGlyphBox,
          color: elementColor(
            theme.extension<ZodiacColors>()!,
            elementOf(position.sign),
          ),
        ),
        Text(
          wholeDegree(position.degree),
          textDirection: TextDirection.ltr,
          style: degree,
        ),
        // The list has no Motion column, so the mark speaks the word.
        if (word != null)
          Semantics(
            label: word,
            child: ExcludeSemantics(
              child: Text(
                ZodiannGlyphs.retrograde,
                style: styles.glyph.copyWith(
                  fontSize: styles.body.fontSize,
                  fontWeight: FontWeight.w600,
                  color: theme.extension<AspectColors>()!.hard,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// [child], a scroll view, with a fade to `surface` over its bottom edge while
/// there is more to scroll to. The fade takes no touches.
class _FadingScroll extends StatefulWidget {
  const _FadingScroll({required this.child});

  final Widget child;

  @override
  State<_FadingScroll> createState() => _FadingScrollState();
}

class _FadingScrollState extends State<_FadingScroll> {
  bool _more = false;

  bool _update(ScrollMetrics metrics) {
    final more = metrics.extentAfter > 0;
    if (more != _more) setState(() => _more = more);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).extension<ZodiannSurfaces>()!.surface;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _update(n.metrics),
        child: Stack(
          children: [
            widget.child,
            if (_more)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: ZodiannSize.crossingFadeHeight,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: WheelCrossingResults.fadeKey,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [surface.withValues(alpha: 0), surface],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
