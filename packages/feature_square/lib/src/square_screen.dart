import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBreakpoint,
        ZodiannBreakpoints,
        ZodiannLayout,
        ZodiannPanel,
        ZodiannSize,
        ZodiannSpace;

import 'controls/square_controls_panel.dart';
import 'details/square_cell_details.dart';
import 'details/square_cell_details_parts.dart';
import 'layout/square_scroller.dart';
import 'layout/square_steady_slot.dart';
import 'layout/square_sticky_row.dart';
import 'legend/square_legend.dart';
import 'state/square_state.dart';
import 'today/square_today_host.dart';

/// The Gann Square of Nine screen (ZOD-SQR-020, MASTER §8.1): the controls,
/// the square and the selected cell's details, arranged for the view's width.
///
/// The square's panel holds the square and, below it, its legend.
///
/// A cell is always selected, today's by default, so the details are never
/// empty. From 1100 they are a column at the square's end that stays in view.
/// Below that they sit above the square, as a strip on a tablet (D14) and in
/// one column on a phone. Their height differs between cells, so they are in a
/// [SquareSteadySlot]: a tap does not move the square.
///
/// The page is one vertical, non-lazy scroll view: "Show up to today" scrolls
/// it to a cell even while the square is off screen. The top `MediaQuery`
/// padding the app shell gives its body is the top bar's height. The controls,
/// the square and the details each have a [GlobalKey], created once, so a
/// resize across a breakpoint moves them instead of rebuilding them.
class SquareScreen extends ConsumerStatefulWidget {
  /// The Square screen.
  const SquareScreen({super.key});

  @override
  ConsumerState<SquareScreen> createState() => _SquareScreenState();
}

class _SquareScreenState extends ConsumerState<SquareScreen> {
  final _scroller = SquareScrollerController();
  final _controlsKey = GlobalKey(debugLabel: 'square controls');
  final _squareKey = GlobalKey(debugLabel: 'square panel');
  final _detailsKey = GlobalKey(debugLabel: 'square details');

  @override
  Widget build(BuildContext context) {
    // What makes the details a new panel rather than another cell's.
    final shown = ref.watch(
      squareStateProvider.select((s) => (s.mode, s.size, s.anchor)),
    );
    return SquareTodayHost(
      child: Builder(builder: (context) => _page(context, shown)),
    );
  }

  Widget _page(BuildContext context, Object shown) {
    // Only the size and the padding, so nothing else in `MediaQuery` rebuilds
    // the page.
    final width = MediaQuery.sizeOf(context).width;
    final padding = MediaQuery.paddingOf(context);
    final resetKey = (
      width,
      shown,
      MediaQuery.textScalerOf(context),
      Localizations.localeOf(context),
    );
    final layout = ZodiannLayout.of(context);
    final breakpoint = ZodiannBreakpoint.forWidth(width);
    final phone = breakpoint == ZodiannBreakpoint.phone;

    final controls = SquareControlsPanel(
      key: _controlsKey,
      onReveal: _scroller.reveal,
    );
    final square = ZodiannPanel(
      key: _squareKey,
      // The kit's `.sq-panel`: none at the sides on a phone, so the square
      // scrolls edge to edge inside the panel.
      bodyPadding: phone
          ? const EdgeInsets.only(top: ZodiannSpace.s3, bottom: ZodiannSpace.s4)
          : EdgeInsets.all(layout.panelPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SquareScroller(controller: _scroller),
          const SquareLegend(),
        ],
      ),
    );
    final details = SquareCellDetails(
      key: _detailsKey,
      layout: switch (breakpoint) {
        ZodiannBreakpoint.phone => SquareCellDetailsLayout.compact,
        ZodiannBreakpoint.tablet => SquareCellDetailsLayout.strip,
        ZodiannBreakpoint.desktop => SquareCellDetailsLayout.column,
      },
    );

    final Widget body;
    if (breakpoint == ZodiannBreakpoint.desktop) {
      body = SquareSteadySlot(
        resetKey: resetKey,
        above: false,
        child: SquareStickyRow(
          main: square,
          side: details,
          sideWidth: ZodiannSize.squareDetailsColumn,
          gap: layout.panelGap,
          topInset: padding.top + layout.panelGap,
          bottomInset: padding.bottom,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SquareSteadySlot(
            resetKey: resetKey,
            above: true,
            child: Padding(
              padding: EdgeInsets.only(bottom: layout.panelGap),
              child: details,
            ),
          ),
          square,
        ],
      );
    }

    // The system's side and bottom insets are kept clear outside the content
    // box; the top inset is the top bar's height, kept inside it so the page
    // starts below the bar.
    return SizedBox.expand(
      child: SingleChildScrollView(
        child: SquareSteadyPage(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              0,
              padding.right,
              padding.bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ZodiannBreakpoints.contentMaxWidth,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    layout.gutter,
                    padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
                    layout.gutter,
                    ZodiannSpace.s6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      controls,
                      SizedBox(height: layout.panelGap),
                      body,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
