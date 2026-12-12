/// The four parts of the cell details (MASTER §8.3; `square.html` `.det-*`),
/// public so that the responsive layout (ZOD-SQR-020) can arrange them.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode, formatCellNumber;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        SquareColors,
        ZodiannLayout,
        ZodiannLocalizations,
        ZodiannRadius,
        ZodiannSize,
        ZodiannSpace,
        ZodiannSurfaces,
        ZodiannTag,
        ZodiannTagVariant,
        ZodiannTextStyles;

import '../today/square_today_host.dart';
import 'square_cell_details_text.dart';
import 'square_cell_facts.dart';

/// Between the "Cell" label and the number (`.det-head .n` top margin).
const double _numberGap = 2;

/// The number's line height (`.det-head .n`).
const double _numberHeight = 1.05;

/// Between the date and the distance (`.det-date-main` bottom margin).
const double _dateGap = 2;

/// Above and below a row (`kit.css` `.dl > dt, .dl > dd`).
const double _rowPadding = 9;

/// The most of a row its label takes, so that a long label never squeezes the
/// value out (the plan's own limit; the kit's grid is `auto 1fr`).
const double _labelShare = 0.55;

/// The accent bar beside the highlight sentence (`.det-line` start border).
const double _accentWidth = 3;

Widget _rule(ZodiannSurfaces s) => ColoredBox(
  color: s.lineSoft,
  child: const SizedBox(height: ZodiannSize.hairline),
);

/// "Cell", the number, the highlight tag and, on today's cell, the Today tag,
/// above a rule. It needs a [SquareTodayHost] above it.
class SquareCellHead extends StatelessWidget {
  /// The head for [facts].
  const SquareCellHead({super.key, required this.facts});

  /// The cell shown.
  final SquareCellFacts facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final l = ZodiannLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.all(ZodiannLayout.of(context).panelPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.squareDetailsCell,
                style: styles.label.copyWith(
                  fontWeight: FontWeight.w400,
                  color: s.text2,
                ),
              ),
              const SizedBox(height: _numberGap),
              // A number too wide for a narrow panel shrinks, never breaks.
              // It sits at the left in both languages.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatCellNumber(facts.n),
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  softWrap: false,
                  style: styles.displayReadout.copyWith(
                    height: _numberHeight,
                    color: s.text,
                  ),
                ),
              ),
              const SizedBox(height: ZodiannSpace.s3),
              Wrap(
                spacing: ZodiannSpace.s2,
                runSpacing: ZodiannSpace.s2,
                children: [
                  ZodiannTag(
                    variant: squareCellTagVariant(facts),
                    label: squareCellTagLabel(l, facts),
                  ),
                  ValueListenableBuilder<int?>(
                    valueListenable: SquareTodayHost.of(context),
                    builder: (context, today, _) => today == facts.n
                        ? ZodiannTag(
                            variant: ZodiannTagVariant.today,
                            label: l.tagToday,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ),
        ),
        _rule(s),
      ],
    );
  }
}

/// The cell's full date and its distance from the anchor, on a raised band
/// above a rule (SQ-18). Takes no room in numbers mode.
class SquareCellDate extends StatelessWidget {
  /// The date of [facts]' cell, counted from [anchor] in [mode].
  const SquareCellDate({
    super.key,
    required this.facts,
    required this.mode,
    required this.anchor,
    required this.zone,
  });

  /// The cell shown.
  final SquareCellFacts facts;

  /// Numbers, dates, or date and time.
  final SquareMode mode;

  /// The moment in the centre cell.
  final OffsetDateTime anchor;

  /// The zone date-and-time mode shows its moment in.
  final LocalTimeZone zone;

  @override
  Widget build(BuildContext context) {
    final lines = squareCellDateLines(
      ZodiannLocalizations.of(context),
      mode: mode,
      anchor: anchor,
      n: facts.n,
      zone: zone,
    );
    if (lines == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: s.bgRaised,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ZodiannLayout.of(context).panelPadding,
              vertical: ZodiannSpace.s4,
            ),
            child: MergeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    lines.date,
                    style: styles.body.copyWith(
                      fontWeight: FontWeight.w500,
                      color: s.text,
                    ),
                  ),
                  const SizedBox(height: _dateGap),
                  Text(
                    lines.distance,
                    style: styles.label.copyWith(
                      fontWeight: FontWeight.w400,
                      color: s.text2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _rule(s),
      ],
    );
  }
}

/// The eight rows of SQ-17, label at the start and value at the end.
class SquareCellRows extends StatelessWidget {
  /// The rows for [facts].
  const SquareCellRows({super.key, required this.facts});

  /// The cell shown.
  final SquareCellFacts facts;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    final l = ZodiannLocalizations.of(context);
    final pad = ZodiannLayout.of(context).panelPadding;
    final rows = <_Row>[
      _Row(l.squareDetailsSquared, squareSquaredText(facts.n), ltr: true),
      _Row(l.squareDetailsRoot, squareRootText(facts.n), ltr: true),
      _Row(l.squareDetailsRing, squareCellRingText(l, facts)),
      _Row(l.squareDetailsAngle, squareCellAngleText(facts), ltr: true),
      _Row(l.squareDetailsDirection, squareCellDirectionText(l, facts)),
      _Row(l.squareDetailsOffset, squareCellOffsetText(l, facts)),
      _Row(l.squareDetailsMultiple45, squareCellYesNo(l, facts.isMultipleOf45)),
      _Row(
        l.squareDetailsMultiple22Half,
        squareCellYesNo(l, facts.isMultipleOf22Half),
      ),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, ZodiannSpace.s2, pad, ZodiannSpace.s4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[if (i > 0) _rule(s), row],
        ],
      ),
    );
  }
}

/// One label and value. [ltr] marks math text that reads left to right in Hebrew
/// too (L-7); it still sits at the row's end.
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.ltr = false});

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final small = theme.extension<ZodiannTextStyles>()!.small;
    final labelStyle = small.copyWith(color: s.text2);
    final valueStyle = small.copyWith(
      color: s.text,
      fontWeight: FontWeight.w500,
    );
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    final labelText = Text(label, style: labelStyle);
    // `TextAlign.end` would resolve against the forced left to right, and put
    // a Hebrew row's value beside its label.
    final valueText = Text(
      value,
      style: valueStyle,
      textDirection: ltr ? TextDirection.ltr : null,
      textAlign: !ltr
          ? TextAlign.end
          : rtl
          ? TextAlign.left
          : TextAlign.right,
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _rowPadding),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scaler = MediaQuery.textScalerOf(context);
            final base = DefaultTextStyle.of(context).style;
            TextPainter measure(
              String text,
              TextStyle style,
              TextDirection d,
            ) => TextPainter(
              text: TextSpan(text: text, style: base.merge(style)),
              textDirection: d,
              textScaler: scaler,
            )..layout();
            final labelPainter = measure(label, labelStyle, direction);
            final valuePainter = measure(
              value,
              valueStyle,
              ltr ? TextDirection.ltr : direction,
            );
            final labelWidth = math.min(
              labelPainter.maxIntrinsicWidth,
              width * _labelShare,
            );
            // A word or number wider than the room beside the label would be
            // cut in two; give the value its own line instead.
            final stacked =
                valuePainter.minIntrinsicWidth >
                width - labelWidth - ZodiannSpace.s4;
            labelPainter.dispose();
            valuePainter.dispose();
            if (stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [labelText, valueText],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width * _labelShare),
                  child: labelText,
                ),
                const SizedBox(width: ZodiannSpace.s4),
                Expanded(child: valueText),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The highlight in a sentence, in a raised box with a bar in the highlight's
/// colour on its start side.
class SquareCellLine extends StatelessWidget {
  /// The sentence for [facts].
  const SquareCellLine({super.key, required this.facts});

  /// The cell shown.
  final SquareCellFacts facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final small = theme.extension<ZodiannTextStyles>()!.small;
    final pad = ZodiannLayout.of(context).panelPadding;
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(ZodiannRadius.md)),
        child: ColoredBox(
          color: s.bgRaised,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  _accentWidth + ZodiannSpace.s4,
                  ZodiannSpace.s3,
                  ZodiannSpace.s4,
                  ZodiannSpace.s3,
                ),
                child: Text(
                  squareCellHighlightLine(
                    ZodiannLocalizations.of(context),
                    facts,
                  ),
                  style: small.copyWith(color: s.text),
                ),
              ),
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: _accentWidth,
                child: ColoredBox(
                  key: const ValueKey('square-cell-accent'),
                  color: squareCellAccent(
                    facts,
                    theme.extension<SquareColors>()!,
                    s,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
