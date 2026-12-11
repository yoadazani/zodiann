import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannBreakpoint;

import '../state/square_state.dart';
import 'square_cell_size.dart';

/// Works out the cell size for the width it is given (SQ-20) and builds with
/// it. Place it outside the square's horizontal scroll view: inside it the
/// width is unbounded and there is nothing to fit.
///
/// The breakpoint follows the view's width; the fit follows this widget's.
class SquareCellSizer extends ConsumerWidget {
  /// A sizer that builds with the sizing for its width.
  const SquareCellSizer({
    super.key,
    this.reservedWidth = 0,
    required this.builder,
  });

  /// Width inside the sizer's box that is not the grid's: the axis bands and
  /// any horizontal padding inside the scroll view.
  final double reservedWidth;

  /// Builds the square for [SquareCellSizing].
  final Widget Function(BuildContext context, SquareCellSizing sizing) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (mode, side) = ref.watch(
      squareStateProvider.select((s) => (s.mode, s.size)),
    );
    final breakpoint = ZodiannBreakpoint.forWidth(
      MediaQuery.sizeOf(context).width,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        assert(
          constraints.hasBoundedWidth,
          'SquareCellSizer needs a bounded width: place it outside the '
          "square's horizontal scroll view.",
        );
        return builder(
          context,
          squareCellSizing(
            mode: mode,
            side: side,
            breakpoint: breakpoint,
            availableWidth: math.max(0.0, constraints.maxWidth - reservedWidth),
          ),
        );
      },
    );
  }
}
