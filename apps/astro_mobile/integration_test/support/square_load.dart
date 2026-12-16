// ZOD-NFR-003 and ZOD-NFR-005: open the Square screen without the wheel, set
// its state outside the timed window, and find the points the timed touches
// land on. It changes no product code.
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;
import 'package:shared_ui/shared_ui.dart'
    show ZodiannBreakpoint, ZodiannLocalizations, ZodiannTopBar;

/// The canvas inputs that decide what is drawn, read from the `SquareCanvas`.
typedef SquareInputs = ({
  SquareMode mode,
  int side,
  OffsetDateTime anchor,
  double cellSize,
  int? selectedCell,
});

/// A fresh square screen at [mode] and [side], or the screen's own start state
/// when neither is given.
class _StartAt extends SquareController {
  _StartAt(this._mode, this._side);

  final SquareMode _mode;
  final int _side;

  @override
  SquareState build() => SquareState(
    anchor: todayAnchor(
      ref.read(squareClockProvider)(),
      ref.read(squareTimeZoneProvider),
    ),
    mode: _mode,
    size: _side,
    customSize: !squareSizePresets.contains(_side),
  );
}

/// [base] plus the router that opens at `/square` (so the wheel and its
/// crossing search never start) and, when [mode] and [side] are given, the
/// state the screen starts in.
List<Override> squareOverrides({
  required List<Override> base,
  SquareMode? mode,
  int? side,
}) => [
  ...base,
  appRouterProvider.overrideWith((ref) {
    final router = buildAppRouter(
      initialLocation: AppRoute.square.path,
      screenBuilder: appScreenFor,
    );
    ref.onDispose(router.dispose);
    return router;
  }),
  if (mode != null && side != null)
    squareStateProvider.overrideWith(() => _StartAt(mode, side)),
];

/// The mode, side, anchor, cell size and selected cell the canvas draws.
SquareInputs readSquareInputs(WidgetTester tester) {
  final canvas = tester.widget<SquareCanvas>(find.byType(SquareCanvas));
  return (
    mode: canvas.mode,
    side: canvas.side,
    anchor: canvas.anchor,
    cellSize: canvas.cellSize,
    selectedCell: canvas.selectedCell,
  );
}

/// The Square screen's provider container.
ProviderContainer squareContainer(WidgetTester tester) =>
    ProviderScope.containerOf(
      tester.element(find.byType(SquareScreen)),
      listen: false,
    );

/// Waits [duration]. On the live binding that is real time, so frame timings
/// are delivered; on the host it is fake time.
Future<void> pause(WidgetTester tester, Duration duration) =>
    tester.pump(duration);

/// Sets the screen's state through its controller, outside any timed window,
/// and waits a second. [anchorDaysBack] moves the anchor that many days before
/// the clock's today (dates and numbers: that day at 00:00; date and time: that
/// moment to the minute).
Future<void> setUpSquare(
  WidgetTester tester, {
  SquareMode? mode,
  int? side,
  bool? customSize,
  int? anchorDaysBack,
}) async {
  final container = squareContainer(tester);
  final controller = container.read(squareStateProvider.notifier);
  if (mode != null) controller.setMode(mode);
  if (side != null) {
    if (customSize == true || !squareSizePresets.contains(side)) {
      controller.setCustomCells(side * side);
    } else {
      controller.selectPresetSize(side);
    }
  } else if (customSize == true) {
    controller.selectCustomSize();
  }
  if (anchorDaysBack != null) {
    final then = container
        .read(squareClockProvider)()
        .subtract(Duration(days: anchorDaysBack));
    final zone = container.read(squareTimeZoneProvider);
    controller.setAnchor(
      container.read(squareStateProvider).mode == SquareMode.datetime
          ? nowAnchor(then, zone)
          : todayAnchor(then, zone),
    );
  }
  await pause(tester, const Duration(seconds: 1));
}

ZodiannLocalizations _l10n(WidgetTester tester) =>
    ZodiannLocalizations.of(tester.element(find.byType(SquareScreen)));

/// A segment of the Mode control.
Finder modeSegment(WidgetTester tester, SquareMode mode) {
  final l10n = _l10n(tester);
  return find.descendant(
    of: find.byType(SquareModeField),
    matching: find.text(switch (mode) {
      SquareMode.numbers => l10n.squareModeNumbers,
      SquareMode.dates => l10n.squareModeDates,
      SquareMode.datetime => l10n.squareModeDateTime,
    }),
  );
}

/// A preset of the Size control, such as 21 for "21×21".
Finder sizePreset(int side) => find.descendant(
  of: find.byType(SquareSizeField),
  matching: find.text('$side×$side'),
);

/// The Cells field's text input.
Finder cellsField() => find.descendant(
  of: find.byType(SquareSizeField),
  matching: find.byType(EditableText),
);

/// "Anchor to today" (dates) or "Anchor to now" (date and time).
Finder anchorShortcut(WidgetTester tester) {
  final l10n = _l10n(tester);
  final mode = readSquareInputs(tester).mode;
  return find.descendant(
    of: find.byType(SquareAnchorField),
    matching: find.text(
      mode == SquareMode.datetime
          ? l10n.squareAnchorNow
          : l10n.squareAnchorToday,
    ),
  );
}

/// "Show up to today" (dates) or "Show up to now" (date and time).
Finder showTodayButton(WidgetTester tester) {
  final l10n = _l10n(tester);
  final mode = readSquareInputs(tester).mode;
  return find.descendant(
    of: find.byType(SquareShowTodayButton),
    matching: find.text(
      mode == SquareMode.datetime ? l10n.squareShowNow : l10n.squareShowToday,
    ),
  );
}

Size _view(WidgetTester tester) =>
    tester.view.physicalSize / tester.view.devicePixelRatio;

Offset _checked(WidgetTester tester, Offset point, String what) {
  final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
  final view = _view(tester);
  if (point.dy <= bar ||
      point.dy >= view.height ||
      point.dx < 0 ||
      point.dx > view.width) {
    throw StateError('$what is at $point, outside the view below the top bar');
  }
  return point;
}

/// Scrolls so that [target] is in the middle of the view, and returns its
/// centre. Throws if that point is not on screen below the top bar: a tap
/// there would hit nothing.
Future<Offset> bringIntoView(WidgetTester tester, Finder target) async {
  Scrollable.ensureVisible(
    target.first.evaluate().first,
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pump();
  return _checked(tester, tester.getCenter(target.first), target.toString());
}

/// Scrolls the page and the square's scroller so that cell [cell] is in view,
/// and returns its centre in global coordinates.
Future<Offset> cellPoint(WidgetTester tester, int cell) async {
  final inputs = readSquareInputs(tester);
  final box = tester.renderObject<RenderBox>(find.byType(SquareCanvas));
  final rect = SquareGridGeometry(
    side: inputs.side,
    cellSize: inputs.cellSize,
  ).cellRectFor(cell);
  // Room above for the top bar, which covers the top of the page.
  final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
  box.showOnScreen(
    rect: Rect.fromLTRB(
      rect.left - 24,
      rect.top - bar - 24,
      rect.right + 24,
      rect.bottom + 24,
    ),
    duration: Duration.zero,
  );
  await tester.pump();
  return _checked(tester, box.localToGlobal(rect.center), 'cell $cell');
}

/// The square's own horizontal scroll position.
ScrollPosition horizontalScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(SquareScroller),
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => s.widget.axis == Axis.horizontal)
    .position;

/// The page's vertical scroll position.
ScrollPosition pageScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(SquareScreen),
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => s.widget.axis == Axis.vertical)
    .position;

/// The width the sizer lays the square out in, less what it reserves.
double squareAvailableWidth(WidgetTester tester) =>
    tester.getSize(find.byType(SquareCellSizer)).width -
    tester.widget<SquareCellSizer>(find.byType(SquareCellSizer)).reservedWidth;

/// Every horizontal [Scrollable] on the page is the square's own or a text
/// field's: the page has no horizontal scroll of its own.
void expectNoPageHorizontalScroll(WidgetTester tester) {
  final scroller = find.byType(SquareScroller);
  final field = find.byType(EditableText);
  for (final element in find.byType(Scrollable).evaluate()) {
    final scrollable = element.widget as Scrollable;
    if (scrollable.axis != Axis.horizontal) continue;
    final own = find.descendant(
      of: scroller,
      matching: find.byWidget(scrollable),
    );
    final inField = find.descendant(
      of: field,
      matching: find.byWidget(scrollable),
    );
    expect(
      own.evaluate().isNotEmpty || inField.evaluate().isNotEmpty,
      isTrue,
      reason: "a horizontal scroller that is not the square's",
    );
  }
}

/// The square scrolls sideways exactly when the sizer says it does
/// (`squareCellSizing(...).scrolls`), and a 61-side grid always does: at
/// [viewWidth] dp, the page has no horizontal scroll of its own.
void expectScrollsAsSized(WidgetTester tester, {required double viewWidth}) {
  final inputs = readSquareInputs(tester);
  final sizing = squareCellSizing(
    mode: inputs.mode,
    side: inputs.side,
    breakpoint: ZodiannBreakpoint.forWidth(viewWidth),
    availableWidth: squareAvailableWidth(tester),
  );
  final extent = horizontalScroll(tester).maxScrollExtent;
  expect(
    extent > 0,
    sizing.scrolls,
    reason:
        '${inputs.side} x ${inputs.side} ${inputs.mode.name} at $viewWidth '
        'dp: extent $extent, scrolls ${sizing.scrolls}',
  );
  if (inputs.side == 61) expect(sizing.scrolls, isTrue);
  expectNoPageHorizontalScroll(tester);
}

/// A horizontal drag on the controls panel, outside the square, moves nothing.
Future<void> dragOutsideSquare(WidgetTester tester) async {
  final panel = find.byType(SquareControlsPanel);
  await bringIntoView(tester, panel);
  final scrollBefore = horizontalScroll(tester).pixels;
  final topLeft = tester.getTopLeft(panel);
  await tester.dragFrom(tester.getCenter(panel), const Offset(-120, 0));
  await tester.pump();
  expect(tester.getTopLeft(panel), topLeft);
  expect(horizontalScroll(tester).pixels, scrollBefore);
}

/// Types [text] into the field [target] as the phone's keyboard does: through
/// the text input client's own entry point, `updateEditingValue`. On the phone
/// `WidgetTester.enterText` reaches no keyboard and changes nothing, and the
/// field is not set through the screen's state, so what happens when the user
/// leaves the field is the field's own.
void typeInto(WidgetTester tester, Finder target, String text) {
  final state = tester.state<EditableTextState>(target);
  state.updateEditingValue(
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );
}
