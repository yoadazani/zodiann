import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannPanel, ZodiannSize, ZodiannSurfaces;

import '../state/square_clock.dart';
import '../state/square_derived.dart';
import '../state/square_state.dart';
import '../today/square_today_host.dart';
import 'square_cell_details_parts.dart';
import 'square_cell_facts.dart';

/// The details of the selected cell: head, date, rows and the highlight in a
/// sentence (ZOD-SQR-012, SQ-17; ZOD-SQR-013, SQ-18).
///
/// It shows the tapped cell, or today's until one is tapped
/// (`squareShownCell`), so it is never empty. It needs a `SquareTodayHost`
/// above it. ZOD-SQR-020 places it.
class SquareCellDetails extends ConsumerWidget {
  /// The panel.
  const SquareCellDetails({
    super.key,
    this.layout = SquareCellDetailsLayout.column,
  });

  /// Column, tablet strip or phone.
  final SquareCellDetailsLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (picked, mode, anchor, size, stepHours) = ref.watch(
      squareStateProvider.select(
        (s) => (s.pickedCell, s.mode, s.anchor, s.size, s.stepHours),
      ),
    );
    final zone = ref.watch(squareTimeZoneProvider);
    return ValueListenableBuilder<int?>(
      valueListenable: SquareTodayHost.of(context),
      builder: (context, today, _) => _panel(
        context,
        cell: squareShownCell(picked: picked, today: today, size: size),
        mode: mode,
        anchor: anchor,
        stepHours: stepHours,
        zone: zone,
      ),
    );
  }

  Widget _panel(
    BuildContext context, {
    required int cell,
    required SquareMode mode,
    required OffsetDateTime anchor,
    required int stepHours,
    required LocalTimeZone zone,
  }) {
    final facts = SquareCellFacts.of(cell);
    final head = SquareCellHead(facts: facts, layout: layout);
    final rest = <Widget>[
      // Built again on each return, so a changed time zone shows.
      ValueListenableBuilder<int>(
        valueListenable: SquareTodayHost.resumesOf(context),
        builder: (context, _, _) => SquareCellDate(
          facts: facts,
          mode: mode,
          anchor: anchor,
          stepHours: stepHours,
          zone: zone,
          layout: layout,
        ),
      ),
      SquareCellRows(facts: facts, mode: mode, layout: layout),
      SquareCellLine(facts: facts),
    ];
    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      child: layout == SquareCellDetailsLayout.strip
          ? _strip(context, head, rest)
          : _stack([head, ...rest]),
    );
  }

  static Widget _stack(List<Widget> children) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  /// The head in its column at the start, the rest beside it, and a rule
  /// between. The rule is a positioned line, not a stretched child, because
  /// the panel's height is unbounded.
  static Widget _strip(BuildContext context, Widget head, List<Widget> rest) {
    final s = Theme.of(context).extension<ZodiannSurfaces>()!;
    const rule = ZodiannSize.squareDetailsHeadColumn - ZodiannSize.hairline;
    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: rule, child: head),
            const SizedBox(width: ZodiannSize.hairline),
            Expanded(child: _stack(rest)),
          ],
        ),
        PositionedDirectional(
          start: rule,
          top: 0,
          bottom: 0,
          width: ZodiannSize.hairline,
          child: ColoredBox(
            key: const ValueKey('square-details-strip-rule'),
            color: s.lineSoft,
          ),
        ),
      ],
    );
  }
}
