import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannLocalizations, ZodiannSurfaces, ZodiannTextStyles;

import '../state/square_derived.dart';
import '../state/square_state.dart';

/// The line under the Square controls: the actual cell count and the
/// dimensions, "289 cells, 17 × 17" (SQ-10, ZOD-SQR-003; kit `.cells-line b`:
/// small, medium weight, `text`).
///
/// It rebuilds only when the size changes. The rule above it and the selected
/// cell's number beside it are ZOD-SQR-019's, which also places
/// `SquareTodaySummary` (ZOD-SQR-009).
class SquareCellsSummary extends ConsumerWidget {
  /// The summary line.
  const SquareCellsSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final style = theme.extension<ZodiannTextStyles>()!.small.copyWith(
      color: theme.extension<ZodiannSurfaces>()!.text,
      fontWeight: FontWeight.w500,
    );
    final size = ref.watch(squareStateProvider.select((s) => s.size));
    return Text(
      ZodiannLocalizations.of(context)
          .squareCellsSummary(squareCellCount(size), size),
      style: style,
    );
  }
}
