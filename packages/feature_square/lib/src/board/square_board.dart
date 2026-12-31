import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_ui/shared_ui.dart'
    show DateFormatRule, ZodiannLocalizations, ZodiannStates;

import '../canvas/square_canvas.dart';
import '../canvas/square_cell_semantics.dart';
import '../canvas/square_grid_geometry.dart';
import '../state/square_clock.dart';
import '../state/square_derived.dart';
import '../state/square_state.dart';
import '../today/square_today_host.dart';
import 'square_cell_labels.dart';
import 'square_cell_step.dart';

/// How long the scroll to a cell takes after an arrow key.
const Duration _showDuration = Duration(milliseconds: 240);

/// The arrows as steps on the grid, `(dx, dy)`. The square is always left to
/// right (SQ-21), so they do not follow the language.
final Map<LogicalKeyboardKey, (int, int)> _steps = {
  LogicalKeyboardKey.arrowLeft: (-1, 0),
  LogicalKeyboardKey.arrowRight: (1, 0),
  LogicalKeyboardKey.arrowUp: (0, -1),
  LogicalKeyboardKey.arrowDown: (0, 1),
};

/// The square on screen: the canvas drawn from the screen's state and today's
/// cell, where a tap selects the cell (ZOD-SQR-010, SQ-16) and the arrow keys
/// move the selection (ZOD-SQR-011, SQ-19). A screen reader gets a node per
/// cell, which it can read and select (NFR-X2).
///
/// It takes the keyboard focus from Tab or a mouse press, not from a touch.
/// Its render box is the grid's own, so a cell's rectangle can be measured
/// against it.
///
/// It needs a `SquareTodayHost` above it. The caller gets [cellSize] and
/// [labelFontSize] from `SquareCellSizer` (SQ-20) and provides the scrolling.
class SquareBoard extends ConsumerStatefulWidget {
  /// A board with cells of [cellSize] logical pixels.
  const SquareBoard({
    super.key,
    required this.cellSize,
    this.labelFontSize,
    this.interactive = true,
  });

  /// The side of one cell's own area.
  final double cellSize;

  /// The size of the cells' text, or null for the theme's cell style.
  final double? labelFontSize;

  /// Whether the board takes taps, the arrow keys and the focus, and gives a
  /// screen reader a node per cell. False draws the grid alone, with no focus
  /// node, listener, ring or semantics: the image export (ZOD-XLS-015) draws
  /// the square as it is shown, with nothing to touch.
  final bool interactive;

  @override
  ConsumerState<SquareBoard> createState() => _SquareBoardState();
}

class _SquareBoardState extends ConsumerState<SquareBoard> {
  final _focus = FocusNode(debugLabel: 'square');
  bool _hadFocus = false;
  bool _showRing = false;

  /// Set while a mouse press is giving the board the focus: the cell under the
  /// pointer is already in view, so nothing scrolls.
  bool _focusingByMouse = false;

  /// Kept while they fit, so a label is built once.
  SquareCellLabels? _labels;

  @override
  void initState() {
    super.initState();
    if (widget.interactive) {
      _focus.addListener(_onFocus);
      FocusManager.instance.addHighlightModeListener(_onHighlightMode);
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  bool get _byKeyboard =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  void _onFocus() {
    final gained = _focus.hasFocus && !_hadFocus;
    _hadFocus = _focus.hasFocus;
    if (gained) {
      final byMouse = _focusingByMouse;
      _focusingByMouse = false;
      // At once, not after the next frame: the traversal has just jumped to
      // the square's far end, and nothing has resized.
      if (!byMouse && _byKeyboard) _scrollTo(_shownCell(), animate: false);
    }
    _syncRing();
  }

  void _onHighlightMode(FocusHighlightMode _) => _syncRing();

  void _syncRing() {
    final show = _focus.hasFocus && _byKeyboard;
    if (show != _showRing) setState(() => _showRing = show);
  }

  /// The selected cell as of now, not as of the last build.
  int _shownCell() {
    final state = ref.read(squareStateProvider);
    return squareShownCell(
      picked: state.pickedCell,
      today: SquareTodayHost.of(context).value,
      size: state.size,
    );
  }

  void _select(int cell) {
    // The square may have shrunk since the tapped frame was drawn.
    final current = ref.read(squareStateProvider).size;
    if (!squareSelectionIsValid(size: current, selectedCell: cell)) return;
    ref.read(squareStateProvider.notifier).select(cell);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = _steps[event.logicalKey];
    if (step == null) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final from = _shownCell();
    final to = squareCellStep(
      from,
      side: ref.read(squareStateProvider).size,
      dx: step.$1,
      dy: step.$2,
    );
    // At an edge nothing changes, and the key is still taken: otherwise the
    // default arrow traversal would leave the square.
    if (to != from) {
      _select(to);
      _showCell(to, animate: true);
    }
    return KeyEventResult.handled;
  }

  // A screen reader's focus jumps: an animation would update every node on
  // every frame of it.
  void _onScreenReaderFocus(int cell) => _showCell(cell, animate: false);

  /// Scrolls, after the next frame, only as far as needed to show [cell].
  void _showCell(int cell, {required bool animate}) {
    if (!mounted) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _scrollTo(cell, animate: animate))
      // A post-frame callback alone asks for no frame.
      ..scheduleFrame();
  }

  void _scrollTo(int cell, {required bool animate}) {
    if (!mounted) return;
    final side = ref.read(squareStateProvider).size;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (cell < 1 || cell > side * side) return;
    final rect = SquareGridGeometry(
      side: side,
      cellSize: widget.cellSize,
    ).cellRectFor(cell).inflate(ZodiannStates.focusRingWidth);
    // The top bar covers the top of the page.
    final padding = MediaQuery.paddingOf(context);
    final still =
        !animate ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context);
    box.showOnScreen(
      rect: Rect.fromLTRB(
        rect.left,
        rect.top - padding.top,
        rect.right,
        rect.bottom + padding.bottom,
      ),
      duration: still ? Duration.zero : _showDuration,
      curve: Curves.easeInOutCubic,
    );
  }

  // On the release, not the press: a focused field's tap-outside would take the
  // focus back.
  void _onPointerUp(PointerUpEvent event) {
    if (event.kind != PointerDeviceKind.mouse || _focus.hasFocus) return;
    _focusingByMouse = true;
    _focus.requestFocus();
    // In case the focus never arrives.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focusingByMouse = false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // A state field that changes a label must be listed here too.
    final (mode, size, anchor, pickedCell, stepHours) = ref.watch(
      squareStateProvider.select(
        (s) => (s.mode, s.size, s.anchor, s.pickedCell, s.stepHours),
      ),
    );
    final zone = ref.watch(squareTimeZoneProvider);

    final resumes = SquareTodayHost.resumesOf(context);
    final l10n = ZodiannLocalizations.of(context);
    final rule = DateFormatRule.of(context);
    // The language's own: the scroller's left-to-right island (SQ-21) hides it
    // from `Directionality` here.
    final direction = WidgetsLocalizations.of(context).textDirection;
    final board = ValueListenableBuilder<int?>(
      valueListenable: SquareTodayHost.of(context),
      builder: (context, todayCell, _) => ValueListenableBuilder<int>(
        valueListenable: resumes,
        builder: (context, returns, _) {
          final interactive = widget.interactive;
          final shown = squareShownCell(
            picked: pickedCell,
            today: todayCell,
            size: size,
          );
          // Only date-and-time labels read the zone.
          final zoneRevision = mode == SquareMode.datetime ? returns : 0;
          var labels = _labels;
          if (labels == null ||
              !labels.isFor(
                mode: mode,
                side: size,
                anchor: anchor,
                stepHours: stepHours,
                zone: zone,
                zoneRevision: zoneRevision,
                localeName: l10n.localeName,
                monthFirst: rule.monthFirst,
              )) {
            labels = _labels = SquareCellLabels(
              l10n,
              mode: mode,
              side: size,
              anchor: anchor,
              stepHours: stepHours,
              zone: zone,
              zoneRevision: zoneRevision,
              rule: rule,
            );
          }
          return SquareCanvas(
            mode: mode,
            side: size,
            anchor: anchor,
            stepHours: stepHours,
            zone: zone,
            zoneRevision: zoneRevision,
            cellSize: widget.cellSize,
            labelFontSize: widget.labelFontSize,
            selectedCell: shown,
            todayCell: todayCell,
            focusedCell: interactive && _showRing ? shown : null,
            onCellTap: interactive ? _select : null,
            semantics: interactive
                ? SquareCellSemantics(
                    labels: labels,
                    todayLabel: l10n.tagToday,
                    notSelectedLabel: l10n.squareCellNotSelected,
                    textDirection: direction,
                    onSelect: _select,
                    onFocused: _onScreenReaderFocus,
                  )
                : null,
          );
        },
      ),
    );
    if (!widget.interactive) return board;
    return Focus(
      key: const Key('square-focus'),
      focusNode: _focus,
      onKeyEvent: _onKey,
      includeSemantics: false,
      child: Listener(onPointerUp: _onPointerUp, child: board),
    );
  }
}
