import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show DateFormatRule, SquareColors, ZodiannSurfaces, ZodiannTextStyles;

import 'square_border_layer.dart';
import 'square_cell_semantics.dart';
import 'square_focus_layer.dart';
import 'square_grid_geometry.dart';
import 'square_grid_layer.dart';
import 'square_highlight_layer.dart';
import 'square_label_cache.dart';
import 'square_labels_layer.dart';
import 'square_layer.dart';
import 'square_marks_layer.dart';
import 'square_painter.dart';
import 'square_view.dart';
import 'square_view_tracker.dart';

/// The square's single canvas (ARCH-5, L-6): one [RepaintBoundary] around one
/// [CustomPaint], in a fixed left-to-right island so the grid never mirrors.
/// A 61 × 61 square is 3,721 cells drawn by one painter, not 3,721 widgets.
///
/// It is exactly the grid's size ([SquareGridGeometry.gridSize]); the choice
/// of [cellSize] (SQ-20) and the horizontal scroll are the caller's. It takes
/// plain values rather than the screen's state, so the screen reads the
/// provider (ARCH-3).
///
/// The text is drawn at fixed pixel sizes: system text scale does not change
/// the cells (the cell size is what responds to the screen).
class SquareCanvas extends StatefulWidget {
  /// A canvas drawing a [side] × [side] square in [mode].
  const SquareCanvas({
    super.key,
    required this.mode,
    required this.side,
    required this.anchor,
    required this.stepHours,
    required this.zone,
    this.zoneRevision = 0,
    required this.cellSize,
    this.labelFontSize,
    this.selectedCell,
    this.todayCell,
    this.focusedCell,
    this.onCellTap,
    this.semantics,
    this.layers = const [
      SquareGridLayer(),
      SquareHighlightLayer(),
      SquareFocusLayer(),
      SquareBorderLayer(),
      SquareLabelsLayer(),
      SquareMarksLayer(),
    ],
  });

  /// Numbers, dates, or date and time.
  final SquareMode mode;

  /// The side, odd, 3 to 61.
  final int side;

  /// The moment in the centre cell.
  final OffsetDateTime anchor;

  /// The hours one cell spans (date and time mode).
  final int stepHours;

  /// The zone date and time cells are shown in.
  final LocalTimeZone zone;

  /// Raised to lay the labels out again when [zone] may now answer
  /// differently (the device's time zone changed).
  final int zoneRevision;

  /// The side of one cell's own area, in logical pixels.
  final double cellSize;

  /// The size of the cells' text, or null for the theme's cell style.
  final double? labelFontSize;

  /// The selected cell's number, or null for no selection. A number outside
  /// the square draws nothing.
  final int? selectedCell;

  /// Today's cell number, or null. It may be beyond the square, and then
  /// nothing is drawn for it. The canvas draws it in every mode, so numbers
  /// mode, which has no today (SQ-7), passes null.
  final int? todayCell;

  /// The cell with the keyboard focus, or null for none.
  final int? focusedCell;

  /// Called with a cell's number when it is tapped (SQ-16); a tap on a gap or
  /// the border calls nothing. The report comes when the finger lifts, so a
  /// drag that scrolls the square selects nothing. The detector adds no
  /// semantics: one tap action for the whole grid would pick an arbitrary
  /// cell.
  final ValueChanged<int>? onCellTap;

  /// Each cell's screen-reader node, or null for none.
  final SquareCellSemantics? semantics;

  /// The paint steps, bottom first.
  final List<SquareLayer> layers;

  @override
  State<SquareCanvas> createState() => _SquareCanvasState();
}

class _SquareCanvasState extends State<SquareCanvas> {
  SquareLabelCache? _cache;
  final SquareViewState _view = SquareViewState();

  /// The cache for [key], kept while the key is equal and otherwise replaced.
  /// The key includes the text style, which comes from the theme, so this runs
  /// in `build`: a theme or locale change does not call `didUpdateWidget`. The
  /// replaced cache is disposed after the frame, never while a painter built
  /// from it can still paint.
  SquareLabelCache _cacheFor(
    SquareLabelCache Function() create,
    SquareLabelKey key,
    SquareColors colors,
    Color centerInk,
  ) {
    final current = _cache;
    if (current != null && current.key == key) {
      if (current.style != key.style ||
          !identical(current.colors, colors) ||
          current.centerInk != centerInk) {
        current.recolor(key.style, colors, centerInk);
      }
      return current;
    }
    final next = create();
    if (current != null) {
      // A change of the side or the cell size keeps the laid-out text.
      next.adoptFrom(current);
      SchedulerBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return _cache = next;
  }

  @override
  void dispose() {
    _cache?.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<SquareColors>()!;
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final w = widget;
    final monthFirst = DateFormatRule.of(context).monthFirst;
    final style = theme.extension<ZodiannTextStyles>()!.cell.copyWith(
      color: colors.cellInk,
      fontSize: w.labelFontSize,
    );
    final geometry = SquareGridGeometry(side: w.side, cellSize: w.cellSize);
    final key = SquareLabelKey(
      mode: w.mode,
      side: w.side,
      cellSize: w.cellSize,
      anchor: w.anchor,
      stepHours: w.stepHours,
      zone: w.zone,
      zoneRevision: w.zoneRevision,
      monthFirst: monthFirst,
      style: style,
    );
    final cache = _cacheFor(
      () => SquareLabelCache(
        geometry: geometry,
        mode: w.mode,
        anchor: w.anchor,
        stepHours: w.stepHours,
        zone: w.zone,
        zoneRevision: w.zoneRevision,
        monthFirst: monthFirst,
        style: style,
        colors: colors,
        centerInk: surfaces.text,
      ),
      key,
      colors,
      surfaces.text,
    );
    Widget grid = SquareViewTracker(
      state: _view,
      child: CustomPaint(
        size: Size.square(geometry.gridSize),
        painter: SquarePainter(
          view: _view,
          colors: colors,
          surfaces: surfaces,
          labels: cache,
          layers: w.layers,
          selectedCell: w.selectedCell,
          todayCell: w.todayCell,
          focusedCell: w.focusedCell,
          semantics: w.semantics,
        ),
      ),
    );
    final onCellTap = w.onCellTap;
    if (onCellTap != null) {
      grid = GestureDetector(
        excludeFromSemantics: true,
        onTapUp: (details) {
          final cell = geometry.cellAt(details.localPosition);
          if (cell != null) onCellTap(cell);
        },
        child: grid,
      );
    }
    return RepaintBoundary(
      child: Directionality(textDirection: TextDirection.ltr, child: grid),
    );
  }
}
