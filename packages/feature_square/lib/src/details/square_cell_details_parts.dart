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
        DateFormatRule,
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

/// The most of the phone's head its number takes, so the tags keep the rest.
const double _numberShare = 0.55;

/// How the details' parts are arranged (MASTER §8.1; `square.html`'s three
/// widths).
enum SquareCellDetailsLayout {
  /// The desktop's side column: everything stacked.
  column,

  /// The tablet's strip: the head in its own column, the rows in pairs.
  strip,

  /// The phone: stacked, with the number beside the tags.
  compact,
}

Widget _rule(ZodiannSurfaces s) => ColoredBox(
  color: s.lineSoft,
  child: const SizedBox(height: ZodiannSize.hairline),
);

/// "Cell", the number, the highlight tag and, on today's cell, the Today tag,
/// above a rule. It needs a [SquareTodayHost] above it.
class SquareCellHead extends StatelessWidget {
  /// The head for [facts].
  const SquareCellHead({
    super.key,
    required this.facts,
    this.layout = SquareCellDetailsLayout.column,
  });

  /// The cell shown.
  final SquareCellFacts facts;

  /// The strip has no rule below: its rule is beside it. On a phone the
  /// number and the tags share a line.
  final SquareCellDetailsLayout layout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final l = ZodiannLocalizations.of(context);
    final compact = layout == SquareCellDetailsLayout.compact;
    final label = Text(
      l.squareDetailsCell,
      style: styles.label.copyWith(fontWeight: FontWeight.w400, color: s.text2),
    );
    // A number too wide for a narrow panel shrinks, never breaks. In its own
    // column it sits at the left in both languages.
    final number = Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          formatCellNumber(facts.n),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          softWrap: false,
          style: styles.displayReadout.copyWith(
            height: _numberHeight,
            color: s.text,
            fontSize: compact ? ZodiannSize.squareDetailsNumberPhone : null,
          ),
        ),
      ),
    );
    final tags = Wrap(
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
              ? ZodiannTag(variant: ZodiannTagVariant.today, label: l.tagToday)
              : const SizedBox.shrink(),
        ),
      ],
    );
    final body = Padding(
      padding: EdgeInsets.all(
        compact ? ZodiannSpace.s4 : ZodiannLayout.of(context).panelPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: compact
            ? [
                label,
                LayoutBuilder(
                  builder: (context, constraints) => Row(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * _numberShare,
                        ),
                        child: number,
                      ),
                      const SizedBox(width: ZodiannSpace.s4),
                      Expanded(child: tags),
                    ],
                  ),
                ),
              ]
            : [
                label,
                const SizedBox(height: _numberGap),
                number,
                const SizedBox(height: ZodiannSpace.s3),
                tags,
              ],
      ),
    );
    if (layout == SquareCellDetailsLayout.strip) return body;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [body, _rule(s)],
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
    required this.stepHours,
    required this.zone,
    this.layout = SquareCellDetailsLayout.column,
  });

  /// The phone's band is tighter.
  final SquareCellDetailsLayout layout;

  /// The cell shown.
  final SquareCellFacts facts;

  /// Numbers, dates, or date and time.
  final SquareMode mode;

  /// The moment in the centre cell.
  final OffsetDateTime anchor;

  /// The hours one cell spans in date and time mode.
  final int stepHours;

  /// The zone date-and-time mode shows its moment in.
  final LocalTimeZone zone;

  @override
  Widget build(BuildContext context) {
    final lines = squareCellDateLines(
      ZodiannLocalizations.of(context),
      mode: mode,
      anchor: anchor,
      n: facts.n,
      stepHours: stepHours,
      zone: zone,
      rule: DateFormatRule.of(context),
    );
    if (lines == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final compact = layout == SquareCellDetailsLayout.compact;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: s.bgRaised,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact
                  ? ZodiannSpace.s4
                  : ZodiannLayout.of(context).panelPadding,
              vertical: compact ? ZodiannSpace.s3 : ZodiannSpace.s4,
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

/// The rows of SQ-17, label at the start and value at the end: eight in numbers
/// mode, six in the date modes, where a cell's number squared and its root say
/// nothing about its date.
class SquareCellRows extends StatelessWidget {
  /// The rows for [facts].
  const SquareCellRows({
    super.key,
    required this.facts,
    required this.mode,
    this.layout = SquareCellDetailsLayout.column,
  });

  /// The cell shown.
  final SquareCellFacts facts;

  /// Numbers, dates, or date and time.
  final SquareMode mode;

  /// The strip sets the rows in pairs.
  final SquareCellDetailsLayout layout;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    final l = ZodiannLocalizations.of(context);
    final pad = ZodiannLayout.of(context).panelPadding;
    final rows = <_Row>[
      if (mode == SquareMode.numbers) ...[
        _Row(l.squareDetailsSquared, squareSquaredText(facts.n), ltr: true),
        _Row(l.squareDetailsRoot, squareRootText(facts.n), ltr: true),
      ],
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
    // Two to a line, each half with its own end padding. Equal halves keep
    // the labels aligned without intrinsic measurement (a row uses
    // `LayoutBuilder`).
    Widget half(Widget row) => Expanded(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: ZodiannSpace.s6),
        child: row,
      ),
    );
    final lines = layout == SquareCellDetailsLayout.strip
        ? <Widget>[
            for (var i = 0; i < rows.length; i += 2)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [half(rows[i]), half(rows[i + 1])],
              ),
          ]
        : <Widget>[...rows];
    return Padding(
      padding: layout == SquareCellDetailsLayout.compact
          ? const EdgeInsetsDirectional.fromSTEB(
              ZodiannSpace.s4,
              ZodiannSpace.s1,
              ZodiannSpace.s4,
              ZodiannSpace.s3,
            )
          : EdgeInsetsDirectional.fromSTEB(
              pad,
              ZodiannSpace.s2,
              pad,
              ZodiannSpace.s4,
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, line) in lines.indexed) ...[if (i > 0) _rule(s), line],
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
    // The value text is forced left to right, so `start` is its physical left
    // and `end` its physical right. In Hebrew the label is at the right, so the
    // value takes `start` (the left); `end` would put it beside its label.
    final valueText = Text(
      value,
      style: valueStyle,
      textDirection: ltr ? TextDirection.ltr : null,
      textAlign: !ltr
          ? TextAlign.end
          : rtl
          ? TextAlign.start
          : TextAlign.end,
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
      padding: EdgeInsetsDirectional.fromSTEB(pad, 0, pad, pad),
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
