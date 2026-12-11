# ZOD-SQR-014: Responsive cell-size rules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Choose the Square of Nine's cell size from the mode, the screen's breakpoint and the width available to the grid, and say when the square has to scroll.

**Architecture:** A pure function in `feature_square` holds the SQ-20 rule. A small widget, `SquareCellSizer`, feeds it the mode and size from the screen state, the breakpoint from the view width and the available width from its own constraints, and hands the result to a builder. `SquareCanvas` and `SquareBoard` gain an optional label font size for the kit's phone type.

**Tech Stack:** Flutter 3.50 (pinned), `flutter_riverpod`, `shared_ui` (`ZodiannBreakpoint`), `gann_core` (`SquareMode`).

**Spec:** `docs/development/gann-square/ZOD-SQR-014-implement-responsive-cell-size-rules.md`; `assets/zodiann-specification.md` SQ-20, SQ-21, NFR-P4; `design-reference/zodiann/MASTER.md` §6, §8.2; `design-reference/zodiann/_source/square.html` (script: `cell`, `font`).

**Execution:** sequential, in the current session. The tasks depend on each other's interfaces.

## Global Constraints

Cell sizes in logical pixels (MASTER §8.2):

| Mode | Desktop | Tablet | Phone | Minimum |
|---|---|---|---|---|
| numbers | 50 | 52 | 38 | 30 |
| dates | 52 | 52 | 44 | 40 |
| datetime | 58 | 58 | 50 | 46 |

- Breakpoint: `ZodiannBreakpoint.forWidth(view width)` (phone below 700, desktop from 1100).
- Grid width: `SquareGridGeometry(side: side, cellSize: size).gridSize`, which is `side * size + side + 1`.
- Cell sizes are whole numbers: the 1 px gaps blur at a fractional size.
- ARCH-3: no new provider and no new `ProviderScope`.
- No new dependency, no new user-visible text.
- Use the pinned SDK by path (`.fvm/flutter_sdk/bin/...`), never the `fvm` launcher for test runs: it hides failing exit codes. Run one package at a time.

## Decisions

- **D1, the rule.** The table value is the *normal* size and cells never grow past it. If the grid does not fit at the normal size, cells shrink to the largest whole size that fits, down to the mode's minimum. If it does not fit even at the minimum, cells go back to the normal size and the square scrolls. Consequence: the range maximums in SQ-20 (56 / 64 / 72) are never reached, and in the shrink band the size differs from the table.
- **D2, phone label type.** On a phone the labels are 12 px in numbers mode and 11 px in the two date modes, as the kit draws them (over MASTER §8.2's single 11.5 px); otherwise the theme's 11.5 px. The labels layer's scale-down stays as the safety net for the widest labels at small sizes.
- **D3, two widths.** The breakpoint comes from the view width; the fit comes from the width the grid is given. `SquareCellSizer` must therefore sit **outside** the horizontal scroll view (inside it the width is unbounded, and the sizer asserts).
- **D4, axis labels.** The sizer takes `reservedWidth`, the part of its width that is not the grid's (default 0). It is the sum of everything inside the sizer that takes width from the grid: the two 24 px axis bands (48, ZOD-SQR-017) and any horizontal padding inside the scroll view (the kit's phone 12 px each side, 24, ZOD-SQR-015). The sizer itself stays at the full width, so the scroll view it builds is not narrowed.
- **D5, speed.** This task's criterion 2 covers only "no unnecessary horizontal scroll". The "no slowdown" half of NFR-P4 belongs to ZOD-NFR-005.

## Out of scope

The scroll container and swipe hint (ZOD-SQR-015), the axis labels (ZOD-SQR-017), the assembled screen (ZOD-SQR-020), the speed measurement (ZOD-NFR-005). Nothing mounts the square in the app yet, so there is no device check.

## Review Focus

1. The sizer placed inside a horizontal scroll view: it must fail loudly, not silently stop shrinking (debug and tests only; in release it silently uses the table size and reports no scroll).
2. A fractional available width (real devices): the cell size is whole and the grid is never wider than the space when `scrolls` is false.
3. Rotating a device across a breakpoint: new sizes and label type, selection kept.
4. Changing the square's size or mode while it is on screen: the cell size follows.
5. A tap at a shrunk size still selects the cell under the finger.

---

### Task 1: The sizing rule

**Files:**
- Create: `packages/feature_square/lib/src/layout/square_cell_size.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export it)
- Test: `packages/feature_square/test/layout/square_cell_size_test.dart`

**Interfaces:**
- Consumes: `SquareGridGeometry(side:, cellSize:).gridSize`, `squareLineWidth`, `SquareMode`, `ZodiannBreakpoint`.
- Produces:

```dart
/// What the square is drawn with at a given width. Compares by value.
@immutable
final class SquareCellSizing {
  const SquareCellSizing({
    required this.cellSize,
    required this.scrolls,
    this.labelFontSize,
  });
  final double cellSize;       // whole number
  final bool scrolls;          // the grid is wider than the available width
  final double? labelFontSize; // null: the theme's cell style
}

SquareCellSizing squareCellSizing({
  required SquareMode mode,
  required int side,
  required ZodiannBreakpoint breakpoint,
  required double availableWidth,
});
```

- [ ] **Step 1: Write the failing tests**

```dart
import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_ui/shared_ui.dart' show ZodiannBreakpoint;

SquareCellSizing _size(
  SquareMode mode,
  int side,
  double width, [
  ZodiannBreakpoint breakpoint = ZodiannBreakpoint.desktop,
]) => squareCellSizing(
  mode: mode,
  side: side,
  breakpoint: breakpoint,
  availableWidth: width,
);

void main() {
  const table = {
    SquareMode.numbers: (desktop: 50.0, tablet: 52.0, phone: 38.0, min: 30.0),
    SquareMode.dates: (desktop: 52.0, tablet: 52.0, phone: 44.0, min: 40.0),
    SquareMode.datetime: (desktop: 58.0, tablet: 58.0, phone: 50.0, min: 46.0),
  };

  test('with room to spare each mode and breakpoint gets its table size', () {
    for (final MapEntry(key: mode, value: row) in table.entries) {
      for (final (breakpoint, expected) in [
        (ZodiannBreakpoint.desktop, row.desktop),
        (ZodiannBreakpoint.tablet, row.tablet),
        (ZodiannBreakpoint.phone, row.phone),
      ]) {
        final sizing = _size(mode, 9, 5000, breakpoint);
        expect(sizing.cellSize, expected, reason: '$mode $breakpoint');
        expect(sizing.scrolls, isFalse);
      }
    }
  });

  test('shrinks to fit, and not before it has to', () {
    // 13 across: 13 * 50 + 14 = 664.
    expect(_size(SquareMode.numbers, 13, 664).cellSize, 50);
    expect(_size(SquareMode.numbers, 13, 663).cellSize, 49);
    expect(_size(SquareMode.numbers, 13, 663.9).cellSize, 49);
    expect(_size(SquareMode.numbers, 13, 663).scrolls, isFalse);
  });

  test('at the minimum it still fits; one pixel less scrolls at table size', () {
    // 13 across at 30: 13 * 30 + 14 = 404.
    expect(
      _size(SquareMode.numbers, 13, 404),
      const SquareCellSizing(cellSize: 30, scrolls: false),
    );
    expect(
      _size(SquareMode.numbers, 13, 403),
      const SquareCellSizing(cellSize: 50, scrolls: true),
    );
    expect(_size(SquareMode.numbers, 13, 0).scrolls, isTrue);
  });

  test('the design layouts', () {
    // Widths left for the grid at 1440 (desktop), 834 (tablet) and 390
    // (phone); sides are the kit's samples.
    // 1440: -48 gutters, -360 details, -20 gap, -40 panel padding,
    // -2 border, -48 axes = 922. 834: -48, -40, -2, -48 = 696.
    // 390: -32 gutters, -2 border, -24 scroll padding, -48 axes = 284.
    void expectAt(
      ZodiannBreakpoint breakpoint,
      double width,
      List<(SquareMode, int, double, bool)> rows,
    ) {
      for (final (mode, side, cell, scrolls) in rows) {
        final sizing = _size(mode, side, width, breakpoint);
        expect(
          (sizing.cellSize, sizing.scrolls),
          (cell, scrolls),
          reason: '$mode $side at $width',
        );
      }
    }

    expectAt(ZodiannBreakpoint.desktop, 922, [
      (SquareMode.numbers, 13, 50, false),
      (SquareMode.dates, 17, 52, false),
      (SquareMode.datetime, 9, 58, false),
    ]);
    expectAt(ZodiannBreakpoint.tablet, 696, [
      (SquareMode.numbers, 13, 52, false),
      (SquareMode.dates, 17, 52, true),
      (SquareMode.datetime, 9, 58, false),
    ]);
    expectAt(ZodiannBreakpoint.phone, 284, [
      (SquareMode.numbers, 13, 38, true),
      (SquareMode.dates, 17, 44, true),
      (SquareMode.datetime, 9, 50, true),
    ]);
  });

  test('tablet and phone shrink too', () {
    expect(
      _size(SquareMode.numbers, 13, 680, ZodiannBreakpoint.tablet),
      const SquareCellSizing(cellSize: 51, scrolls: false),
    );
    expect(
      _size(SquareMode.numbers, 9, 300, ZodiannBreakpoint.phone),
      const SquareCellSizing(cellSize: 32, scrolls: false, labelFontSize: 12),
    );
  });

  test('NFR-P4: 61 x 61 does not scroll when it can fit', () {
    for (final (mode, width) in [
      (SquareMode.numbers, 1892.0), // 61 * 30 + 62
      (SquareMode.dates, 2502.0), // 61 * 40 + 62
      (SquareMode.datetime, 2868.0), // 61 * 46 + 62
    ]) {
      expect(_size(mode, 61, width).scrolls, isFalse, reason: '$mode');
      expect(_size(mode, 61, width - 1).scrolls, isTrue, reason: '$mode');
    }
  });

  test('every size is whole, and a grid that does not scroll fits', () {
    for (final mode in SquareMode.values) {
      for (var side = 3; side <= 61; side += 2) {
        for (var width = 100.5; width < 3500; width += 37.3) {
          final sizing = _size(mode, side, width);
          expect(sizing.cellSize, sizing.cellSize.floorToDouble());
          expect(sizing.cellSize, greaterThanOrEqualTo(table[mode]!.min));
          expect(sizing.cellSize, lessThanOrEqualTo(table[mode]!.desktop));
          final grid = SquareGridGeometry(
            side: side,
            cellSize: sizing.cellSize,
          ).gridSize;
          expect(sizing.scrolls, grid > width, reason: '$mode $side $width');
        }
      }
    }
  });

  test('phones use the kit label sizes, wider screens the theme style', () {
    double? font(SquareMode mode, ZodiannBreakpoint b) =>
        _size(mode, 9, 5000, b).labelFontSize;

    expect(font(SquareMode.numbers, ZodiannBreakpoint.phone), 12);
    expect(font(SquareMode.dates, ZodiannBreakpoint.phone), 11);
    expect(font(SquareMode.datetime, ZodiannBreakpoint.phone), 11);
    for (final mode in SquareMode.values) {
      expect(font(mode, ZodiannBreakpoint.tablet), isNull);
      expect(font(mode, ZodiannBreakpoint.desktop), isNull);
    }
  });
}
```

- [ ] **Step 2: Run and confirm failure**

Run in `packages/feature_square`: `../../.fvm/flutter_sdk/bin/flutter test test/layout/square_cell_size_test.dart`
Expected: does not compile, `squareCellSizing` is undefined.

- [ ] **Step 3: Implement `squareCellSizing`**

The table above as private constants. Order of the rule:

1. If `gridSize(normal) <= availableWidth`: normal size, no scroll.
2. Else `fit = ((availableWidth - (side + 1) * squareLineWidth) / side).floorToDouble()`; if `fit >= minimum`: `fit`, no scroll.
3. Else: normal size, scrolls.

`labelFontSize` is set only for the phone breakpoint (D2). `SquareCellSizing` has `==`, `hashCode` and `toString`.

- [ ] **Step 4: Run and confirm pass** (same command; all tests pass)

- [ ] **Step 5: Commit** `feat(ZOD-SQR-014): add the cell-size rule`

---

### Task 2: Label font size on the canvas and board

**Files:**
- Modify: `packages/feature_square/lib/src/canvas/square_canvas.dart` (new field; `style` in `build`)
- Modify: `packages/feature_square/lib/src/board/square_board.dart`
- Test: `packages/feature_square/test/board/square_board_test.dart`

**Interfaces:**
- Produces: `SquareCanvas({..., double? labelFontSize})` and `SquareBoard({required double cellSize, double? labelFontSize})`. Null keeps the theme's cell style.

- [ ] **Step 1: Write the failing test** (add to `square_board_test.dart`, reusing `_painter`)

```dart
  testWidgets('a label font size reaches the labels and lays them out again', (
    tester,
  ) async {
    Future<void> pumpWith(double? labelFontSize) => pumpSquare(
      tester,
      SquareTodayHost(
        child: SquareBoard(cellSize: 40, labelFontSize: labelFontSize),
      ),
      size: const Size(1200, 1000),
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
    );

    await pumpWith(null);
    final themed = _painter(tester).labels;
    expect(themed.style.fontSize, 11.5);

    await pumpWith(11);
    expect(_painter(tester).labels.style.fontSize, 11);
    expect(_painter(tester).labels, isNot(same(themed)));
  });
```

- [ ] **Step 2: Run and confirm failure**

`../../.fvm/flutter_sdk/bin/flutter test test/board/square_board_test.dart`
Expected: does not compile, no parameter `labelFontSize`.

- [ ] **Step 3: Implement**

In `SquareCanvas.build`, add `fontSize: w.labelFontSize` to the existing `copyWith` (a null argument keeps the theme's size). `SquareLabelKey` already compares the style's layout properties, so no key change. `SquareBoard` passes its value through; update its doc comment: the caller gets `cellSize` and `labelFontSize` from `SquareCellSizer`.

- [ ] **Step 4: Run and confirm pass** (same command)

- [ ] **Step 5: Commit** `feat(ZOD-SQR-014): let the canvas take a label font size`

---

### Task 3: `SquareCellSizer`

**Files:**
- Create: `packages/feature_square/lib/src/layout/square_cell_sizer.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export it)
- Test: `packages/feature_square/test/layout/square_cell_sizer_test.dart`

**Interfaces:**
- Consumes: `squareCellSizing`, `SquareCellSizing` (Task 1); `SquareBoard(cellSize:, labelFontSize:)` (Task 2); `squareStateProvider` (`mode`, `size`).
- Produces:

```dart
/// Works out the cell size for the width it is given (SQ-20) and builds with
/// it. Place it outside the square's horizontal scroll view.
class SquareCellSizer extends ConsumerWidget {
  const SquareCellSizer({
    super.key,
    this.reservedWidth = 0,
    required this.builder,
  });

  /// Width inside the sizer's box that is not the grid's: the axis bands and
  /// any horizontal padding inside the scroll view.
  final double reservedWidth;
  final Widget Function(BuildContext context, SquareCellSizing sizing) builder;
}
```

- [ ] **Step 1: Write the failing tests**

```dart
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

SquareCellSizing? _last;

/// The sizer and the board in a view [view] wide, with [width] for the grid.
/// The view is tall so a large grid is not cut off.
Future<void> _pump(
  WidgetTester tester,
  double view,
  double width, {
  double reservedWidth = 0,
}) => pumpSquare(
      tester,
      SquareTodayHost(
        child: SizedBox(
          width: width,
          child: SquareCellSizer(
            reservedWidth: reservedWidth,
            builder: (context, sizing) {
              _last = sizing;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SquareBoard(
                  cellSize: sizing.cellSize,
                  labelFontSize: sizing.labelFontSize,
                ),
              );
            },
          ),
        ),
      ),
      size: Size(view, 4000),
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
    );

SquareController _controller(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(SquareCellSizer)),
).read(squareStateProvider.notifier);

Future<void> _show(WidgetTester tester, SquareMode mode, int side) async {
  _controller(tester)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

/// The drawn grid is [side] cells of [cell] pixels.
void _expectDrawn(WidgetTester tester, int side, double cell) {
  final grid = SquareGridGeometry(side: side, cellSize: cell).gridSize;
  expect(tester.getSize(find.byType(SquareCanvas)), Size.square(grid));
}

void main() {
  setUpAll(loadCellFonts);

  for (final (view, width, side, mode, cell, scrolls) in [
    (1440.0, 922.0, 13, SquareMode.numbers, 50.0, false),
    (1440.0, 922.0, 17, SquareMode.dates, 52.0, false),
    (1440.0, 922.0, 9, SquareMode.datetime, 58.0, false),
    (834.0, 696.0, 13, SquareMode.numbers, 52.0, false),
    (834.0, 696.0, 17, SquareMode.dates, 52.0, true),
    (834.0, 696.0, 9, SquareMode.datetime, 58.0, false),
    (390.0, 284.0, 13, SquareMode.numbers, 38.0, true),
    (390.0, 284.0, 17, SquareMode.dates, 44.0, true),
    (390.0, 284.0, 9, SquareMode.datetime, 50.0, true),
  ]) {
    testWidgets('view $view, $mode $side: cells are $cell', (tester) async {
      await _pump(tester, view, width);
      await _show(tester, mode, side);
      _expectDrawn(tester, side, cell);
      expect(_last!.scrolls, scrolls);
    });
  }

  for (final (mode, width, cell) in [
    (SquareMode.numbers, 1892.0, 30.0),
    (SquareMode.dates, 2502.0, 40.0),
    (SquareMode.datetime, 2868.0, 46.0),
  ]) {
    testWidgets('NFR-P4: 61 x 61 $mode fits without scrolling', (tester) async {
      await _pump(tester, width, width);
      await _show(tester, mode, 61);
      _expectDrawn(tester, 61, cell);
      expect(_last!.scrolls, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the breakpoint is the view width, not the space given', (
    tester,
  ) async {
    await _pump(tester, 1440, 300);
    await _show(tester, SquareMode.numbers, 13);
    expect(_last, const SquareCellSizing(cellSize: 50, scrolls: true));
  });

  testWidgets('crossing 700 changes size and type and keeps the selection', (
    tester,
  ) async {
    await _pump(tester, 700, 696);
    await _show(tester, SquareMode.numbers, 13);
    _controller(tester).select(49);
    await tester.pump();
    _expectDrawn(tester, 13, 52);
    expect(_last!.labelFontSize, isNull);

    tester.view.physicalSize = const Size(699, 4000);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 13, 38);
    expect(_last!.labelFontSize, 12);
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).selectedCell,
      49,
    );
  });

  testWidgets('a bigger square shrinks the cells to fit', (tester) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 13);
    _expectDrawn(tester, 13, 50);
    // (922 - 22) / 21 = 42.8
    await _show(tester, SquareMode.numbers, 21);
    _expectDrawn(tester, 21, 42);
  });

  testWidgets('a mode change alone changes the cells', (tester) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 13);
    _expectDrawn(tester, 13, 50);
    _controller(tester).setMode(SquareMode.dates);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 13, 52);
  });

  testWidgets('reserved width is taken off the grid space', (tester) async {
    await _pump(tester, 1440, 970, reservedWidth: 48);
    await _show(tester, SquareMode.dates, 17);
    _expectDrawn(tester, 17, 52);
    expect(_last!.scrolls, isFalse);

    // 949 - 48 = 901, one short of 902: (901 - 18) / 17 = 51.9.
    await _pump(tester, 1440, 949, reservedWidth: 48);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 17, 51);
    expect(_last!.scrolls, isFalse);
  });

  testWidgets('a tap at a shrunk size selects the cell under it', (
    tester,
  ) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 21);
    await tester.tapAt(
      tester.getTopLeft(find.byType(SquareCanvas)) +
          SquareGridGeometry(side: 21, cellSize: 42).cellRectFor(300).center,
    );
    await tester.pump();
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).selectedCell,
      300,
    );
  });

  testWidgets('inside a horizontal scroll view it asserts', (tester) async {
    await pumpSquare(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SquareCellSizer(builder: (_, _) => const SizedBox.shrink()),
      ),
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
    );
    expect(tester.takeException(), isAssertionError);
  });
}
```

- [ ] **Step 2: Run and confirm failure**

`../../.fvm/flutter_sdk/bin/flutter test test/layout/square_cell_sizer_test.dart`
Expected: does not compile, `SquareCellSizer` is undefined.

- [ ] **Step 3: Implement `SquareCellSizer`**

Watch `squareStateProvider.select((s) => (s.mode, s.size))`; breakpoint from `ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width)`; wrap in a `LayoutBuilder`, `assert(constraints.hasBoundedWidth, ...)` with a message naming the fix (place it outside the scroll view), and pass `math.max(0.0, constraints.maxWidth - reservedWidth)` as `availableWidth`.

- [ ] **Step 4: Run and confirm pass** (same command)

- [ ] **Step 5: Commit** `feat(ZOD-SQR-014): size the cells from the space available`

---

### Task 4: Review, verification and records

- [ ] **Step 1:** One independent review of the whole branch by a fresh reviewer; fix Critical and Important findings test-first.

- [ ] **Step 2: Verify** (each must exit 0; record counts and the code head)

- in `packages/feature_square`: `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2`
- at the root: `.fvm/flutter_sdk/bin/dart test test/architecture`
- at the root: `.fvm/flutter_sdk/bin/dart run melos run lint`

The full `melos run test` is not run locally: only `feature_square` changes and no app depends on it; CI runs the full suite.

- [ ] **Step 3: Update records**

- This task file: tick criterion 1, noting D1 (in the shrink band the size is below the table value), and criterion 2 (host tests). Status **Done** here and in `TASKS.md` (host only; no device check is possible until ZOD-SQR-020 mounts the square). Record D1 and D2 in its notes. Add to its "Selection algorithm" bullet: "Refined by D1 (see Notes): the table value is the cap." MASTER.md is not edited.
- `docs/PROGRESS.md`: Current Task, Technical Decisions (D1 to D5), Verification, Git State, Next Recommended Task.
- Append to the Notes section of each of these task files:
  - ZOD-SQR-015: `SquareCellSizer(builder: ...)` goes outside the scroll view; `SquareBoard(cellSize:, labelFontSize:)` inside; `sizing.scrolls` says when to show the swipe hint. Any horizontal padding inside the sizer (the kit's phone 12 px each side, 24) must be passed in `reservedWidth`, or `sizing.scrolls` is wrong.
  - ZOD-SQR-017: add 48 (the two axis bands) to `SquareCellSizer`'s `reservedWidth`, on top of any scroll padding ZOD-SQR-015 passes; do not pad around the sizer.
  - ZOD-SQR-020: mount through `SquareCellSizer` (it needs a bounded width: in the desktop row, wrap it in `Expanded`); on a device, look at the `+` / `×` marks and the centre cell's borders at the small sizes.
  - ZOD-NFR-005: owns the "no slowdown" half of NFR-P4. Resizing a window steps through cell sizes, and each step lays out every label again (up to 3,721 cells); measure it.

- [ ] **Step 4: Commit, push, open the PR** (`docs(ZOD-SQR-014): record the status, verification and hand-off notes`, then the PR link commit).

## Plan review

### Round 1: needs user decision

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| I1 | Important | The sizer could not reserve width for the axis bands, forcing a needless scroll | Applied: `reservedWidth`, D4, a widget test |
| I2 | Important | No test failed if a mode change was ignored | Applied: test added |
| I3 | Important | Shrinking was tested only on desktop | Applied: test added |
| M1 | Minor | The task file would still state the unrefined rule | Applied in Task 4 |
| M2 | Minor | The unbounded-width guard is debug only | Applied: Review Focus 1 |
| M3 | Minor | The design-layout widths were not derived | Applied: test comment |
| M4 | Minor | No reason given for skipping `melos run test` | Applied: Task 4 |
| M5 | Minor | Hand-off notes had no destination | Applied: Task 4 |
| U1 | Decision | Criterion 2 could close only through a task that depends on this one | Resolved: D5, criterion reworded |
| U2 | Decision | Phone label size differs between MASTER and the kit | Resolved: D2 |

### Round 2: approve after corrections

| ID | Severity | Finding | Outcome |
|---|---|---|---|
| I1 | Important | The `reservedWidth` hand-off left out the phone scroll padding | Applied: D4, doc comment, ZOD-SQR-015 and 017 notes |
| M1 | Minor | The sizer needs a bounded width in the desktop row | Applied: ZOD-SQR-020 note |

Open items: none.
