# ZOD-SQR-015: The square's own horizontal-scroll container Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Scroll a square that is wider than its panel inside its own container, starting at the left in both languages, with a swipe hint on phones, and bring today's cell into view on request.

**Architecture:** One widget, `SquareScroller`, in `feature_square`. It puts `SquareCellSizer` outside a horizontal scroll view that holds `SquareBoard`, shows the hint above it, and owns the scroll controller. A plain `SquareScrollerController` lets the "Show up to today / now" button ask it to reveal a cell. No provider is added.

**Tech Stack:** Flutter 3.50 (pinned), `flutter_riverpod`, `shared_ui` (`ZodiannBreakpoint`, `ZodiannIcons`, `ZodiannLocalizations`).

**Spec:** `docs/development/gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md`; `assets/zodiann-specification.md` SQ-6, SQ-20, SQ-21, NFR-C2; `design-reference/zodiann/MASTER.md` §8.1 "Phone", §8.2; `design-reference/zodiann/_source/square.html` (`.sq-scroll`, `.scroll-hint`), `kit.js` (`scrollHint`).

**Execution:** sequential, in the current session. Task 2 builds on Task 1.

## Global Constraints

- Breakpoint: `ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width)`, the same as `SquareCellSizer`.
- Phone only: `ZodiannSpace.s3` (12) inline padding inside the scroll view, so `reservedWidth` is 24. Wider screens: no inline padding, 0. `ZodiannSpace.s2` bottom padding inside the scroll view at every width (`.sq-scroll`).
- The square is left to right (SQ-21, L-6); the hint mirrors with the language.
- ARCH-3: no new provider and no new `ProviderScope`.
- No new dependency. One new string, in `app_en.arb` and `app_he.arb`.
- No layout number outside a named constant or token (`no_magic_dimensions_test`).
- Use the pinned SDK by path (`.fvm/flutter_sdk/bin/...`), never the `fvm` launcher for test runs. Run one package at a time.

## Decisions

- **D1, the hint (owner, 2026-12-12).** Shown on a phone only when the square scrolls (`sizing.scrolls`). The kit shows it on every phone layout but never draws a square that fits. A tablet that scrolls shows no hint, as the kit.
- **D2, reveal (owner, 2026-12-12).** SQ-6 "scrolls to it" means both directions: the cell is centred sideways in the square, and the page scrolls up or down to centre it too. Clamped at the scroll ends.
- **D3, motion.** The reveal animates (240 ms, ease in-out), and jumps when the system asks for no animation or for reduced motion (`disableAnimations`, or iOS `reduceMotion`), as the wheel's scroll does.
- **D4, alignment.** A square that fits is centred above phone width and starts at the left on a phone, as the kit.
- **D5, one widget.** The axis labels (ZOD-SQR-017) will be added inside `SquareScroller`, around the board; no slot is built for them now.

- **D6, criterion 1 (owner, 2026-12-12).** This task proves it for the scroll container, ticks it as "container only" and is Done (host). ZOD-SQR-020 has its own whole-page criterion for it.

## Out of scope

The panel around the square (its padding, border and clipping), the legend and the screen assembly (ZOD-SQR-020); the axis labels (ZOD-SQR-017); the pixel comparison of the Hebrew and English grid (ZOD-SQR-016). Nothing mounts the square in the app yet, so there is no device check, and criterion 1 is verified for this container only.

## Review Focus

1. `sizing.scrolls` and the scroll view must agree at every width: the padding and `reservedWidth` come from the same value.
2. Hebrew: the scroll view starts at the left, and a fitting phone square sits at the left.
3. Reveal right after the press resizes the square must use the new size, and must run when nothing else schedules a frame.
4. A mode, size or breakpoint change keeps the scroll view (and its controller) alive; no "attached to multiple scroll views".
5. A drag scrolls and selects nothing; a tap after scrolling selects the cell under the finger.

---

### Task 1: The scroll container and the hint

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`; regenerated `zodiann_localizations*.dart`
- Create: `packages/feature_square/lib/src/layout/square_scroller.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export it, after the sizer's export)
- Test: `packages/feature_square/test/layout/square_scroller_test.dart`

**Interfaces:**
- Consumes: `SquareCellSizer(reservedWidth:, builder:)`, `SquareCellSizing(cellSize, scrolls, labelFontSize)`, `SquareBoard(cellSize:, labelFontSize:)`, `squareStateProvider`.
- Produces: `const SquareScroller({Key? key})`. It needs a `SquareTodayHost` above it and a bounded width.

- [ ] **Step 1: Add the string**

`app_en.arb` (at the end):

```json
  "squareScrollHint": "Swipe the square sideways",
  "@squareScrollHint": {
    "description": "Phone only, above a square wider than the screen (kit.js scrollHint; ZOD-SQR-015, MASTER 8.1)."
  }
```

`app_he.arb`: `"squareScrollHint": "מחליקים את הריבוע הצידה"`.

Run in `packages/shared_ui`: `../../.fvm/flutter_sdk/bin/flutter gen-l10n`.

- [ ] **Step 2: Write the failing tests**

```dart
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _hintEn = 'Swipe the square sideways';
const _hintHe = 'מחליקים את הריבוע הצידה';

/// The scroller on a vertically scrolling page as wide as the view.
Future<void> _pump(
  WidgetTester tester,
  double width, {
  Locale locale = const Locale('en'),
}) => pumpSquare(
  tester,
  SquareTodayHost(
    child: SingleChildScrollView(
      child: SizedBox(width: width, child: const SquareScroller()),
    ),
  ),
  size: Size(width, 900),
  locale: locale,
  overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareScroller)));

Future<void> _show(WidgetTester tester, SquareMode mode, int side) async {
  _container(tester).read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

Finder get _horizontal => find.byWidgetPredicate(
  (w) =>
      w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
);

ScrollController _controller(WidgetTester tester) =>
    tester.widget<SingleChildScrollView>(_horizontal).controller!;

/// The canvas's left edge measured from the scroll view's left edge.
double _inset(WidgetTester tester) =>
    tester.getTopLeft(find.byType(SquareCanvas)).dx -
    tester.getTopLeft(_horizontal).dx;

int? _selected(WidgetTester tester) =>
    _container(tester).read(squareStateProvider).selectedCell;

void main() {
  setUpAll(loadCellFonts);

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('NFR-C2 at $width: the page never scrolls sideways', (
      tester,
    ) async {
      await _pump(tester, width);
      for (final mode in SquareMode.values) {
        await _show(tester, mode, 61);
        expect(tester.takeException(), isNull);
        expect(
          find.text(_hintEn),
          width < 700 ? findsOneWidget : findsNothing,
        );
        expect(tester.getSize(find.byType(SquareScroller)).width, width);
        expect(_horizontal, findsOneWidget);
        expect(_controller(tester).position.maxScrollExtent, greaterThan(0));
      }
    });
  }

  testWidgets('sizing.scrolls agrees with the scroll view', (tester) async {
    for (final width in [320.0, 360.0, 390.0, 699.0, 700.0, 834.0]) {
      await _pump(tester, width);
      for (var side = 3; side <= 21; side += 2) {
        await _show(tester, SquareMode.numbers, side);
        final scrolls = _controller(tester).position.maxScrollExtent > 0;
        final grid = tester.getSize(find.byType(SquareCanvas)).width;
        final padding = width < 700 ? 24 : 0;
        expect(scrolls, grid + padding > width, reason: '$width $side');
        expect(
          find.text(_hintEn).evaluate().isNotEmpty,
          width < 700 && scrolls,
          reason: '$width $side',
        );
      }
    }
  });

  for (final (locale, hint) in [
    (const Locale('en'), _hintEn),
    (const Locale('he'), _hintHe),
  ]) {
    testWidgets('$locale phone: hint, and the scroll starts at the left', (
      tester,
    ) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.datetime, 9);
      expect(find.text(hint), findsOneWidget);
      expect(_controller(tester).position.axisDirection, AxisDirection.right);
      expect(_controller(tester).offset, 0);
      expect(_inset(tester), 12);
    });

    testWidgets('$locale phone: a square that fits sits at the left', (
      tester,
    ) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.numbers, 3);
      expect(find.text(hint), findsNothing);
      expect(_inset(tester), 12);
    });
  }

  testWidgets('above phone width a fitting square is centred', (tester) async {
    await _pump(tester, 834);
    await _show(tester, SquareMode.numbers, 9);
    final grid = tester.getSize(find.byType(SquareCanvas)).width;
    expect(_inset(tester), moreOrLessEquals((834 - grid) / 2));
  });

  testWidgets('the hint mirrors: the icons are at the start', (tester) async {
    Future<void> check(Locale locale, String hint) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.datetime, 9);
      final text = tester.getCenter(find.text(hint)).dx;
      final icon = tester.getCenter(find.byType(ZodiannIcon).first).dx;
      expect(icon < text, locale.languageCode == 'en');
    }

    await check(const Locale('en'), _hintEn);
    await check(const Locale('he'), _hintHe);
  });

  testWidgets('a drag scrolls and selects nothing; a tap then selects', (
    tester,
  ) async {
    await _pump(tester, 390, locale: const Locale('he'));
    await _show(tester, SquareMode.numbers, 13);
    final before = _selected(tester);
    await tester.drag(find.byType(SquareCanvas), const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(_controller(tester).offset, greaterThan(0));
    expect(_selected(tester), before);

    final canvas = tester.getTopLeft(find.byType(SquareCanvas));
    final geometry = SquareGridGeometry(side: 13, cellSize: 38);
    const n = 7;
    await tester.tapAt(canvas + geometry.cellRectFor(n).center);
    await tester.pump();
    expect(_selected(tester), n);
  });

  testWidgets('changes of size, mode and breakpoint keep the controller', (
    tester,
  ) async {
    await _pump(tester, 390);
    await _show(tester, SquareMode.numbers, 13);
    final controller = _controller(tester);
    await tester.drag(find.byType(SquareCanvas), const Offset(-100, 0));
    await tester.pumpAndSettle();

    await _show(tester, SquareMode.dates, 17);
    expect(_controller(tester), same(controller));
    expect(controller.offset, greaterThan(0));

    tester.view.physicalSize = const Size(834, 900);
    await _show(tester, SquareMode.numbers, 3);
    expect(_controller(tester), same(controller));
    expect(controller.offset, 0);
    expect(tester.takeException(), isNull);
  });
}
```

- [ ] **Step 3: Run and confirm failure**

In `packages/feature_square`: `../../.fvm/flutter_sdk/bin/flutter test test/layout/square_scroller_test.dart`
Expected: does not compile, `SquareScroller` is undefined.

- [ ] **Step 4: Implement `square_scroller.dart`**

```dart
/// The gap between the hint's icons and text (`.scroll-hint`).
const double _hintGap = 6;

/// The square in its own sideways scroll (NFR-C2), with the phone's swipe hint.
class SquareScroller extends StatefulWidget {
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
                padding: EdgeInsets.fromLTRB(padding, 0, padding, ZodiannSpace.s2),
                child: ConstrainedBox(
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
```

`_SwipeHint` is a `StatelessWidget`: `Padding(EdgeInsets.fromLTRB(s4, 0, s4, s3))` around a `Row` of `ZodiannIcon(ZodiannIcons.chevL, size: ZodiannSize.iconSmall, color: s.text2)`, `ZodiannIcon(ZodiannIcons.chevR, …)`, `SizedBox(width: _hintGap)` and `Flexible(Text(l.squareScrollHint, style: styles.label.copyWith(fontWeight: FontWeight.w400, color: s.text2)))`, with `_hintGap` also between the two icons. It reads `s` (`ZodiannSurfaces`) and `styles` (`ZodiannTextStyles`) from the theme.

- [ ] **Step 5: Run and confirm pass** (same command)

- [ ] **Step 6: Commit** `feat(ZOD-SQR-015): scroll the square inside its own container`

---

### Task 2: Reveal a cell (SQ-6)

**Files:**
- Modify: `packages/feature_square/lib/src/layout/square_scroller.dart`
- Test: `packages/feature_square/test/layout/square_scroller_reveal_test.dart`

**Interfaces:**
- Produces:

```dart
/// Lets another part of the screen ask the scroller to show a cell.
final class SquareScrollerController {
  /// Centres cell [cell] after the next frame. Does nothing when no scroller
  /// is attached or the square has no such cell.
  void reveal(int cell);
}

const SquareScroller({Key? key, SquareScrollerController? controller});
```

The screen (ZOD-SQR-020) wires `SquareShowTodayButton(onReveal: controller.reveal)`.

- [ ] **Step 1: Write the failing tests**

```dart
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

final _controller = SquareScrollerController();

/// The button, a tall gap (the phone's details panel) and the scroller.
Future<void> _pump(
  WidgetTester tester, {
  bool noAnimation = false,
  bool reduceMotion = false,
}) async {
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(
            disableAnimations: noAnimation,
            reduceMotion: reduceMotion,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                SquareShowTodayButton(onReveal: _controller.reveal),
                const SizedBox(height: 1500),
                SquareScroller(controller: _controller),
                const SizedBox(height: 1500),
              ],
            ),
          ),
        ),
      ),
    ),
    size: const Size(390, 700),
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 1, 10)),
      zone: FixedOffsetTimeZone(120),
    ),
  );
  final n = ProviderScope.containerOf(
    tester.element(find.byType(SquareScroller)),
  ).read(squareStateProvider.notifier);
  n.setMode(SquareMode.dates);
  n.setSize(5);
  // 200 days before today: today is cell 201, which needs side 15. The square
  // starts at 5, so the press grows it.
  n.setAnchor(anchorAtLocalMidnight(2026, 4, 15, FixedOffsetTimeZone(120)));
  await tester.pumpAndSettle();
}

ScrollPosition _position(WidgetTester tester, Axis axis) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .map((s) => s.position)
    .firstWhere((p) => p.axis == axis);

Rect _cell(WidgetTester tester, int side, int n) =>
    SquareGridGeometry(side: side, cellSize: 44)
        .cellRectFor(n)
        .shift(tester.getTopLeft(find.byType(SquareCanvas)));

/// The cell is at the middle of the view on each axis, or that scroll is at an
/// end.
void _expectRevealed(WidgetTester tester, int side, int n) {
  final center = _cell(tester, side, n).center;
  for (final (axis, at, middle) in [
    (Axis.horizontal, center.dx, 195.0),
    (Axis.vertical, center.dy, 350.0),
  ]) {
    final p = _position(tester, axis);
    final atEnd =
        (p.pixels == p.minScrollExtent && at < middle) ||
        (p.pixels == p.maxScrollExtent && at > middle);
    expect(
      atEnd || (at - middle).abs() < 1,
      isTrue,
      reason: '$axis: cell at $at, offset ${p.pixels}',
    );
  }
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('"Show up to today" grows the square and centres the cell', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).side,
      15,
    );
    expect(_position(tester, Axis.vertical).pixels, greaterThan(0));
    _expectRevealed(tester, 15, 201);
  });

  testWidgets('reveal schedules its own frame and moves again', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    _position(tester, Axis.horizontal).jumpTo(0);
    _position(tester, Axis.vertical).jumpTo(0);
    await tester.pumpAndSettle();

    _controller.reveal(201);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    _expectRevealed(tester, 15, 201);

    _controller.reveal(1); // the middle column: not clamped
    await tester.pumpAndSettle();
    // 12 + 1 + 7 * 45 + 22 - 195.
    expect(
      _position(tester, Axis.horizontal).pixels,
      moreOrLessEquals(155, epsilon: 1),
    );
    _expectRevealed(tester, 15, 1);
  });

  testWidgets('it animates, and jumps when motion is off or reduced', (
    tester,
  ) async {
    for (final (noAnimation, reduceMotion) in [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      await _pump(
        tester,
        noAnimation: noAnimation,
        reduceMotion: reduceMotion,
      );
      await tester.tap(find.text('Show up to today'));
      await tester.pumpAndSettle();
      _position(tester, Axis.vertical).jumpTo(0);
      await tester.pumpAndSettle();
      _controller.reveal(201);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final early = _position(tester, Axis.vertical).pixels;
      await tester.pumpAndSettle();
      final end = _position(tester, Axis.vertical).pixels;
      expect(early == end, noAnimation || reduceMotion);
      expect(end, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a new controller takes over from the old one', (tester) async {
    final first = SquareScrollerController();
    final second = SquareScrollerController();
    Future<void> pumpWith(SquareScrollerController controller) => pumpSquare(
      tester,
      SquareTodayHost(child: SquareScroller(controller: controller)),
      size: const Size(390, 1000), // no page scroll: keep it tall
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 1, 10))),
    );

    await pumpWith(first);
    final state = tester.state(find.byType(SquareScroller));
    await pumpWith(second);
    expect(tester.state(find.byType(SquareScroller)), same(state));
    final position = _position(tester, Axis.horizontal);

    // The default square, 17 across, is wider than the phone.
    first.reveal(1);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    second.reveal(1);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
  });

  testWidgets('a cell outside the square, or no scroller, does nothing', (
    tester,
  ) async {
    await _pump(tester);
    _controller.reveal(3721);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_position(tester, Axis.vertical).pixels, 0);

    await tester.pumpWidget(const SizedBox());
    _controller.reveal(1);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
```

- [ ] **Step 2: Run and confirm failure**

`../../.fvm/flutter_sdk/bin/flutter test test/layout/square_scroller_reveal_test.dart`
Expected: does not compile, `SquareScrollerController` is undefined.

- [ ] **Step 3: Implement**

```dart
/// How long a reveal takes, when animations are on.
const Duration _revealDuration = Duration(milliseconds: 240);

final class SquareScrollerController {
  _SquareScrollerState? _scroller;

  void reveal(int cell) => _scroller?._reveal(cell);
}
```

The state sets `widget.controller?._scroller = this` in `initState`, moves it in `didUpdateWidget`, and clears it in `dispose` only if it still points to itself. It holds `final _board = GlobalKey()` (on `SquareBoard`) and `double _cellSize`, set in the sizer's builder.

```dart
  void _reveal(int cell) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _scrollTo(cell))
      // A post-frame callback alone asks for no frame.
      ..scheduleFrame();
  }

  void _scrollTo(int cell) {
    if (!mounted) return;
    // After the frame, so the side and cell size are the ones now drawn.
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
      final inSelf = MatrixUtils.transformRect(board.getTransformTo(self), rect);
      _centre(page, self, inSelf, animate: animate);
    }
  }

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
```

- [ ] **Step 4: Run and confirm pass** (both scroller test files)

- [ ] **Step 5: Commit** `feat(ZOD-SQR-015): bring today's cell into view`

---

### Task 3: Review, verification and records

- [ ] **Step 1:** One independent review of the whole branch by a fresh reviewer; fix Critical and Important findings test-first.

- [ ] **Step 2: Verify** (each must exit 0; record counts and the code head)

- in `packages/feature_square`: `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2`
- in `packages/shared_ui`: `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2`
- at the root: `.fvm/flutter_sdk/bin/dart test test/architecture`
- at the root: `.fvm/flutter_sdk/bin/dart run melos run lint`

The full `melos run test` is left to CI.

- [ ] **Step 3: Update records**

- This task file: tick criteria 2 and 3 (host tests). Tick criterion 1 noting it covers the container; the assembled screen is checked in ZOD-SQR-020. Status **Done** here and in `TASKS.md` (host only). Record D1 to D6 in Notes.
- `docs/PROGRESS.md`: Completed Tasks, Current Task, Technical Decisions (D1 to D6), Verification, Git State, Next Recommended Task.
- Append to the Notes of:
  - ZOD-SQR-016: `SquareScroller` already starts at the left in Hebrew and is tested; the pixel comparison remains.
  - ZOD-SQR-017: put the axis bands inside `SquareScroller`'s scroll view, around `SquareBoard`, and add 48 to its `reservedWidth`. Reveal measures the board itself, so the bands need no change there.
  - ZOD-SQR-020: mount `SquareScroller` under `SquareTodayHost` with a bounded width; wire `SquareShowTodayButton(onReveal: controller.reveal)`; the panel around it has phone padding 12 top, 16 bottom, none at the sides; check criterion NFR-C2 on the whole page and, on a device, the swipe and the reveal under the top bar.

- [ ] **Step 4: Commit, push, open the PR** (`docs(ZOD-SQR-015): record the status, verification and hand-off notes`, then the PR link commit).

## Plan review

### Round 1: needs user decision

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| I1 | Important | The reveal ignored iOS Reduce Motion | Applied: D3, code, test |
| I2 | Important | Cell 201 is clamped, so horizontal centring was never checked | Applied: reveal of cell 1, offset 155 |
| I3 | Important | The square shrank in the reveal test, so a reveal before the resize passed | Applied: starts at side 5 |
| I4 | Important | No test failed if the hint showed on a wide screen that scrolls | Applied: check in the NFR-C2 loop |
| M1 | Minor | The kit's bottom padding on `.sq-scroll` was missing | Applied |
| M2 | Minor | Swapping controllers was untested | Applied: test added |
| M3 | Minor | One step left a choice to the executor | Applied: removed |
| U1 | Decision | Whether criterion 1 can close on the container alone | Resolved by the owner: D6, criterion added to ZOD-SQR-020 |

### Round 2: approve after corrections

The reviewer assembled the planned code in a scratch copy: it analyzes clean, and the first test file passed 12/12.

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| C1 | Critical | The controller-swap test overflowed its 700 px view | Applied: 1000 px; the reviewer ran this fix, 5/5 |
| M1 | Minor | The motion test passed if reduced motion moved nothing | Applied: `end` must be above 0 |
| M2 | Minor | The records step named D1 to D4 only | Applied: D1 to D6 |

Open items: none.
