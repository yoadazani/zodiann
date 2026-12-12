import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import '../board/square_board.dart';
import 'square_cell_sizer.dart';

/// The gap between the hint's icons and text (`.scroll-hint`).
const double _hintGap = 6;

/// The square in its own sideways scroll, so the page never scrolls sideways
/// (NFR-C2), with the phone's swipe hint above it (MASTER §8.1).
///
/// It needs a `SquareTodayHost` above it and a bounded width.
class SquareScroller extends StatefulWidget {
  /// The square and its scroll.
  const SquareScroller({super.key});

  @override
  State<SquareScroller> createState() => _SquareScrollerState();
}

class _SquareScrollerState extends State<SquareScroller> {
  final _scroll = ScrollController();

  @override
  void dispose() {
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
      reservedWidth: 2 * padding,
      builder: (context, sizing) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Always a child, so the scroll view keeps its place in the list.
          phone && sizing.scrolls
              ? const _SwipeHint()
              : const SizedBox.shrink(),
          LayoutBuilder(
            // Left to right around the scroll view itself: it then starts at
            // the left in Hebrew too (SQ-21).
            builder: (context, constraints) => Directionality(
              textDirection: TextDirection.ltr,
              child: SingleChildScrollView(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.fromLTRB(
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
                    child: SquareBoard(
                      cellSize: sizing.cellSize,
                      labelFontSize: sizing.labelFontSize,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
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
      padding: const EdgeInsets.fromLTRB(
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
