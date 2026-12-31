import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import '../board/square_board.dart';
import '../canvas/square_grid_geometry.dart';
import '../state/square_state.dart';
import 'square_axis_frame.dart';
import 'square_cell_size.dart';
import 'square_cell_sizer.dart';

/// The gap between the hint's icons and text (`.scroll-hint`).
const double _hintGap = 6;

/// How long a reveal takes, when animations are on.
const Duration _revealDuration = Duration(milliseconds: 240);

/// Lets another part of the screen ask the scroller to show a cell.
final class SquareScrollerController {
  _SquareScrollerState? _scroller;

  /// Centres cell [cell] after the next frame, sideways in the square and up or
  /// down in the page (SQ-6). Does nothing when no scroller is attached or the
  /// square has no such cell.
  void reveal(int cell) => _scroller?._reveal(cell);
}

/// The square in its own sideways scroll, so the page never scrolls sideways
/// (NFR-C2), with the phone's swipe hint above it (MASTER §8.1).
///
/// It needs a `SquareTodayHost` above it and a bounded width.
class SquareScroller extends StatefulWidget {
  /// The square and its scroll, which [controller] can move.
  const SquareScroller({super.key, this.controller});

  /// Reveals a cell, or null when nothing needs to.
  final SquareScrollerController? controller;

  @override
  State<SquareScroller> createState() => _SquareScrollerState();
}

class _SquareScrollerState extends State<SquareScroller> {
  final _scroll = ScrollController();
  final _board = GlobalKey();

  /// The cell size last built with.
  double _cellSize = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._scroller = this;
  }

  @override
  void didUpdateWidget(SquareScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    _detach(oldWidget.controller);
    widget.controller?._scroller = this;
  }

  void _detach(SquareScrollerController? controller) {
    if (controller?._scroller == this) controller!._scroller = null;
  }

  void _reveal(int cell) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _scrollTo(cell))
      // A post-frame callback alone asks for no frame.
      ..scheduleFrame();
  }

  /// Runs after a frame, so the side and cell size are the ones now drawn: a
  /// press that reveals has usually just resized the square.
  void _scrollTo(int cell) {
    if (!mounted) return;
    final side = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(squareStateProvider).size;
    final board = _board.currentContext?.findRenderObject();
    final self = context.findRenderObject();
    if (board is! RenderBox || self is! RenderBox) return;
    if (cell < 1 || cell > side * side) return;
    final rect = SquareGridGeometry(
      side: side,
      cellSize: _cellSize,
    ).cellRectFor(cell);
    final animate =
        !(MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.reduceMotionOf(context));
    if (_scroll.hasClients) {
      _centre(_scroll.position, board, rect, animate: animate);
    }
    final page = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (page != null) {
      final inSelf = MatrixUtils.transformRect(
        board.getTransformTo(self),
        rect,
      );
      _centre(page, self, inSelf, animate: animate);
    }
  }

  /// Scrolls [position] so that [rect] of [box] is at its middle, or as near as
  /// the ends allow.
  static void _centre(
    ScrollPosition position,
    RenderObject box,
    Rect rect, {
    required bool animate,
  }) {
    final target = RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, 0.5, rect: rect)
        .offset
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (animate) {
      position.animateTo(
        target,
        duration: _revealDuration,
        curve: Curves.easeInOutCubic,
      );
    } else {
      position.jumpTo(target);
    }
  }

  @override
  void dispose() {
    _detach(widget.controller);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone =
        ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width) ==
        ZodiannBreakpoint.phone;
    // `.sq-scroll` padding: inline on a phone only. The sizer is told the same
    // figure, so its `scrolls` matches the scroll view.
    final padding = phone ? ZodiannSpace.s3 : 0.0;
    return SquareCellSizer(
      // The padding and the two side bands of the compass labels.
      reservedWidth: 2 * padding + 2 * ZodiannSize.squareAxisBand,
      builder: (context, sizing) {
        _cellSize = sizing.cellSize;
        return _layout(sizing, phone: phone, padding: padding);
      },
    );
  }

  Widget _layout(
    SquareCellSizing sizing, {
    required bool phone,
    required double padding,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Always a child, so the scroll view keeps its place in the list.
      phone && sizing.scrolls ? const _SwipeHint() : const SizedBox.shrink(),
      LayoutBuilder(
        // Left to right around the scroll view itself: it then starts at
        // the left in Hebrew too (SQ-21).
        builder: (context, constraints) => Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsetsDirectional.fromSTEB(
              padding,
              0,
              padding,
              ZodiannSpace.s2,
            ),
            child: ConstrainedBox(
              // A square that fits is centred above phone width and starts
              // at the left on a phone, as the kit.
              constraints: BoxConstraints(
                minWidth: phone ? 0 : constraints.maxWidth,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: SquareAxisFrame(
                  // The key stays on the board: a reveal measures its cells.
                  child: SquareBoard(
                    key: _board,
                    cellSize: sizing.cellSize,
                    labelFontSize: sizing.labelFontSize,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// "Swipe the square sideways" with the two chevrons (`.scroll-hint`). It
/// follows the language's direction; the chevrons themselves never mirror.
class _SwipeHint extends StatelessWidget {
  const _SwipeHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    Widget chevron(ZodiannIconData icon) =>
        ZodiannIcon(icon, size: ZodiannSize.iconSmall, color: s.text2);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        ZodiannSpace.s4,
        0,
        ZodiannSpace.s4,
        ZodiannSpace.s3,
      ),
      child: Row(
        children: [
          chevron(ZodiannIcons.chevL),
          const SizedBox(width: _hintGap),
          chevron(ZodiannIcons.chevR),
          const SizedBox(width: _hintGap),
          Flexible(
            child: Text(
              ZodiannLocalizations.of(context).squareScrollHint,
              style: styles.label.copyWith(
                fontWeight: FontWeight.w400,
                color: s.text2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
