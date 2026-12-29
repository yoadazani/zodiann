import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import '../board/square_board.dart';
import '../canvas/square_grid_geometry.dart';
import '../layout/square_axis_frame.dart';
import '../layout/square_cell_size.dart';
import '../legend/square_legend.dart';
import '../state/square_state.dart';
import '../today/square_today_host.dart';

/// The padding round the square in the image: [ZodiannSpace.s6] on every side.
const double _padding = ZodiannSpace.s6;

/// The narrowest the image is, so a small square is not a thumbnail.
const double _minimumWidth = 720;

/// The height the legend gets under the square, its own top rule and padding
/// included. It is fixed so that the image's size is known before anything is
/// drawn; a test checks that the legend fits it in English and in Hebrew at the
/// narrowest width.
const double squareExportLegendHeight = 128;

/// The size of the image of a square of [side] x [side] cells in [mode]
/// (ZOD-XLS-015, D7): the whole grid at [squareExportCellSize], inside the
/// compass frame, with the padding round it and the legend under it. The width
/// is at least 720.
Size squareExportSize(SquareMode mode, int side) {
  final grid = SquareGridGeometry(
    side: side,
    cellSize: squareExportCellSize(mode),
  ).gridSize;
  const band = ZodiannSize.squareAxisBand;
  // The band and the padding on each side of the grid.
  final inset = band + _padding;
  return Size(
    math.max(_minimumWidth, grid + inset + inset),
    grid + inset + inset + squareExportLegendHeight,
  );
}

/// The square panel as the image export draws it (ZOD-XLS-015): the whole grid
/// of the screen's current state (not the part scrolled into view) inside its
/// compass frame, with the legend under it, on the theme's `surface`.
///
/// It is the screen's own board and legend, from the same providers: the mode,
/// size, anchor, highlights, today's mark and the selected cell are as shown.
/// There is nothing to touch: no focus, ring, gesture, semantics or scroll.
/// Whatever theme it is built under is the one it draws in, so the caller picks
/// the theme of the image.
class SquareExportView extends ConsumerWidget {
  /// The export view of the Square screen's current state.
  const SquareExportView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (mode, side) = ref.watch(
      squareStateProvider.select((s) => (s.mode, s.size)),
    );
    final size = squareExportSize(mode, side);
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    // The width is fixed, so the legend chooses its layout from it and not
    // from the window the app happens to be in.
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(size: Size(size.width, media.size.height)),
      child: SizedBox.fromSize(
        size: size,
        child: ColoredBox(
          key: const Key('square-export-surface'),
          color: surfaces.surface,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: SquareTodayHost(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: SquareAxisFrame(
                      child: SquareBoard(
                        cellSize: squareExportCellSize(mode),
                        interactive: false,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: squareExportLegendHeight,
                    child: const SquareLegend(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
