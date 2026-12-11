# ZOD-SQR-010 Cell Tap-to-Select Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (sequential, in this session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Tapping a cell of the Square of Nine selects it, so the canvas marks it and `SquareCellDetails` shows it.

**Architecture:** `SquareGridGeometry` gets the inverse of its cell rects (`cellAt`). `SquareCanvas` gets an optional `onCellTap` callback and stays free of providers. A new `SquareBoard` widget connects the canvas to `squareStateProvider` and today's cell, and calls `select` on a tap. No new state, provider, dependency or string.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `flutter_riverpod`, `gann_core` (`spiralNumberAt`).

**Spec:** `assets/zodiann-specification.md` SQ-16, SQ-21, T-UI-4. Task: `docs/development/gann-square/ZOD-SQR-010-implement-cell-tap-to-select-and-details-panel-wiring.md`. Design: `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png`.

## Global Constraints

- Branch `task/ZOD-SQR-010-cell-tap-to-select`; never commit to `main`.
- SQ-16: tapping a cell selects it, marks it with the white border (already painted by `SquareBorderLayer`) and shows its details.
- Only one cell is ever selected: the state holds one `int? selectedCell`.
- SQ-21: the square is left to right in Hebrew too, so a tap at a physical position selects the same number in both languages.
- `feature_square` keeps exactly one screen-state provider (ARCH-3). `SquareCanvas` and `SquarePainter` read no provider.
- Cell numbers come only from `spiralNumberAt` / `spiralCell`.
- SDK by path: `"$HOME/fvm/versions/3.50.0/bin/{flutter,dart}"` (the FVM launcher can swallow exit codes). Run one package's tests at a time.

## Scope

- **In:** hit-testing, the tap callback, the connected `SquareBoard`, the T-UI-4 test, notes for the tasks that build on this.
- **Out:** keyboard selection (ZOD-SQR-011); the horizontal scroll (ZOD-SQR-015); choosing the cell size (ZOD-SQR-014); mounting the screen, `SquareTodayHost` and panel placement (ZOD-SQR-020); per-cell screen-reader semantics (ZOD-SQR-011, see D5); the date block (ZOD-SQR-013).

## Decisions

- **D1. A connected `SquareBoard`.** It reads the state and today's cell and passes plain values to `SquareCanvas`, so the tap wiring is production code that T-UI-4 exercises. ZOD-SQR-020 mounts `SquareBoard`, not `SquareCanvas`. `cellSize` stays a parameter.
- **D2. Tapping the selected cell keeps it selected.** SQ-16 says a tap selects; neither the spec nor the kit has a deselect gesture.
- **D3. A tap on a 1 px gap, the border, or outside the grid does nothing.**
- **D4. Selection happens on tap up** (`onTapUp`), so a drag that scrolls the square (ZOD-SQR-015) selects nothing. No pressed state, ripple or pointer cursor: the kit's cells have none.
- **D5. The tap detector is excluded from semantics.** The canvas has no per-cell semantics, so a screen-reader "tap" on it would select an arbitrary cell. Cell semantics and navigation by screen reader (NFR-X2) belong to ZOD-SQR-011 (ZOD-SQR-005's D10 had assigned them to this task).
- **D6. A stale tap is dropped.** Between a resize and the next frame the canvas can report a cell that the new square no longer has; `select` would throw, so `SquareBoard` checks `squareSelectionIsValid` against the current state first.

## Review Focus

1. A tap in the last row or column, and on the exact edge of a cell, resolves to that cell or to nothing, never to a neighbour or an error (Task 1).
2. A horizontal drag across the square inside a scroll view scrolls and selects nothing (Task 2).
3. In Hebrew, the cell on the physical left of the centre is still 2 (Task 3).
4. A tap that arrives right after the square shrinks does not throw (Task 3).
5. After scrolling, a tap selects the cell under the finger, not the cell at that position before the scroll (Task 2).

## Files

| File | Responsibility |
| --- | --- |
| Modify `packages/feature_square/lib/src/canvas/square_grid_geometry.dart` | `cellAt`: position to cell number |
| Modify `packages/feature_square/lib/src/canvas/square_canvas.dart` | `onCellTap` |
| Create `packages/feature_square/lib/src/board/square_board.dart` | `SquareBoard`: state to canvas, tap to `select` |
| Modify `packages/feature_square/lib/feature_square.dart` | Export `SquareBoard` |
| Modify `packages/feature_square/test/canvas/square_grid_geometry_test.dart`, `square_canvas_test.dart` | Tasks 1, 2 |
| Create `packages/feature_square/test/board/square_board_test.dart` | Task 3 |
| Create `packages/feature_square/test/t_ui_4_test.dart` | T-UI-4 |

---

### Task 1: Hit-testing

**Files:** Modify `canvas/square_grid_geometry.dart`; test `test/canvas/square_grid_geometry_test.dart`.

**Interfaces (produces):** `int? SquareGridGeometry.cellAt(Offset position)`: the number of the cell whose area holds `position` (canvas coordinates), or null on a gap, on the border or outside the grid. A cell's area is half-open, as `Rect.contains`: left and top edges in, right and bottom edges out.

- [ ] **Step 1: Write the failing tests**

```dart
for (final (side, cellSize) in [(3, 52.0), (17, 33.5), (61, 30.0), (61, 46.7)]) {
  test('cellAt finds every cell of a $side x $side square at $cellSize', () {
    final g = SquareGridGeometry(side: side, cellSize: cellSize);
    for (var n = 1; n <= side * side; n++) {
      final r = g.cellRectFor(n);
      for (final p in [
        r.center,
        r.topLeft + const Offset(0.01, 0.01),
        r.bottomRight - const Offset(0.01, 0.01),
      ]) {
        expect(g.cellAt(p), n, reason: 'cell $n at $p');
      }
    }
  });
}

test('cellAt takes a cell\'s left and top edge, not its right and bottom', () {
  final g = SquareGridGeometry(side: 3, cellSize: 52); // cells at 1, 54, 107
  expect(g.cellAt(const Offset(1, 1)), 3);
  expect(g.cellAt(const Offset(52.9, 52.9)), 3);
  expect(g.cellAt(const Offset(53, 20)), isNull);
  expect(g.cellAt(const Offset(20, 53)), isNull);
  expect(g.cellAt(const Offset(54, 54)), 1);
});

test('cellAt is null on the gaps, the border and outside the grid', () {
  final g = SquareGridGeometry(side: 3, cellSize: 52); // gridSize 160
  for (final p in const [
    Offset(53.5, 80), // a vertical gap
    Offset(80, 106.5), // a horizontal gap
    Offset(0.5, 80), // the left border
    Offset(80, 0.5), // the top border
    Offset(159.5, 80), // the right border
    Offset(80, 159.5), // the bottom border
    Offset(-5, 80),
    Offset(80, -5),
    Offset(200, 80),
    Offset(80, 200),
  ]) {
    expect(g.cellAt(p), isNull, reason: '$p');
  }
});
```

- [ ] **Step 2:** In `packages/feature_square`: `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/canvas/square_grid_geometry_test.dart`. Expected: FAIL, `cellAt` is not defined.
- [ ] **Step 3:** Implement `cellAt` beside `cellRectFor`: subtract `squareLineWidth`, reject a negative result, divide by `cellSize + squareLineWidth` for column and row, reject an index `>= side` or a remainder `>= cellSize`, then `spiralNumberAt(col - half, row - half)`. Add `spiralNumberAt` to the `gann_core` import and `Offset` to the `dart:ui` import.
- [ ] **Step 4:** Rerun the file. Expected: PASS.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-010): find the cell under a point of the square`.

---

### Task 2: The canvas reports taps

**Files:** Modify `canvas/square_canvas.dart`; test `test/canvas/square_canvas_test.dart`.

**Interfaces:**
- Consumes: `SquareGridGeometry.cellAt` (Task 1).
- Produces: `SquareCanvas.onCellTap`, a `ValueChanged<int>?` (default null). Called with the cell number when a tap lands on a cell. With null the canvas has no `GestureDetector`.

- [ ] **Step 1: Write the failing tests.** Give the file's `_canvas` helper an `onCellTap` parameter. Add:

```dart
Offset _cellCenter(WidgetTester tester, int n, {int side = 17, double cellSize = 52}) =>
    tester.getTopLeft(find.byType(SquareCanvas)) +
    SquareGridGeometry(side: side, cellSize: cellSize).cellRectFor(n).center;
```

(`side: 5, cellSize: 52` fits the default test view.)

  - `'a tap reports the cell under it'`: canvas of side 5 at `Alignment.topLeft`; `tapAt` the centres of cells 1, 2 and 25; the collected list is `[1, 2, 25]`.
  - `'a tap on a gap reports nothing'`: `tapAt(topLeft + const Offset(53.5, 20))`; the list is empty.
  - `'a drag that scrolls the square reports nothing, and a later tap reports the cell under it'`: side 17 inside a horizontal `SingleChildScrollView`; first a held drag (`final g = await tester.startGesture(_cellCenter(tester, 1)); await tester.pump(const Duration(milliseconds: 200)); await g.moveBy(const Offset(-40, 0)); await g.moveBy(const Offset(-40, 0)); await g.up(); await tester.pumpAndSettle();`), and the list is empty (a detector that reports on tap down fails here); then `tester.drag(find.byType(SquareCanvas), const Offset(-200, 0))`, `pumpAndSettle`; the list is still empty; then `tapAt` `_cellCenter` of a cell visible after the scroll (cell 1, the centre of the grid) and expect `[1]`.
  - `'without onCellTap the canvas has no tap detector'`: `find.descendant(of: find.byType(SquareCanvas), matching: find.byType(GestureDetector))` finds nothing.
  - `'the tap detector adds no semantics action'`: with a callback set, the detector's `excludeFromSemantics` is true.

- [ ] **Step 2:** `... flutter test test/canvas/square_canvas_test.dart`. Expected: FAIL, no parameter `onCellTap`.
- [ ] **Step 3:** Add the field with a doc comment. In `build`, when it is not null, wrap the `CustomPaint` (inside the left-to-right `Directionality`) in `GestureDetector(excludeFromSemantics: true, onTapUp: ...)` that calls `geometry.cellAt(details.localPosition)` and reports a non-null result.
- [ ] **Step 4:** Rerun the file. Expected: PASS, the existing tests included.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-010): report cell taps from the square canvas`.

---

### Task 3: `SquareBoard` and T-UI-4

**Files:** Create `lib/src/board/square_board.dart`, `test/board/square_board_test.dart`, `test/t_ui_4_test.dart`; modify `lib/feature_square.dart`.

**Interfaces:**
- Consumes: `SquareCanvas.onCellTap` (Task 2); `squareStateProvider`, `SquareController.select(int?)`, `squareSelectionIsValid({required int size, required int? selectedCell})`, `squareStepHours`, `squareTimeZoneProvider`, `SquareTodayHost.of(context)` (`ValueListenable<int?>`).
- Produces: `class SquareBoard extends ConsumerWidget`, `const SquareBoard({super.key, required double cellSize})`. It needs a `SquareTodayHost` above it.

- [ ] **Step 1: Write the failing T-UI-4 test**, `test/t_ui_4_test.dart`:

```dart
void main() {
  setUpAll(loadCellFonts);

  group('T-UI-4', () {
    testWidgets('tapping a cell in numbers mode opens its details', (tester) async {
      await pumpSquare(
        tester,
        const SquareTodayHost(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SquareBoard(cellSize: 40),
              SizedBox(width: 360, child: SquareCellDetails()),
            ],
          ),
        ),
        overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
      );
      final controller = ProviderScope.containerOf(
        tester.element(find.byType(SquareBoard)),
      ).read(squareStateProvider.notifier);
      controller.setMode(SquareMode.numbers);
      controller.setSize(13);
      await tester.pumpAndSettle();
      expect(find.text('Squared'), findsNothing);

      await tester.tapAt(
        tester.getTopLeft(find.byType(SquareCanvas)) +
            SquareGridGeometry(side: 13, cellSize: 40).cellRectFor(49).center,
      );
      await tester.pumpAndSettle();

      for (final text in ['49', '315°', 'Diagonal, south-west', '49² = 2,401']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });
  });
}
```

- [ ] **Step 2: Write the failing board tests**, `test/board/square_board_test.dart`, with a helper that pumps the same tree (clock `FakeClock(DateTime.utc(2026, 11, 9, 12))`, optional `locale`) and returns the controller and that clock, and one that taps cell `n` for a given side:
  - `'a second tap moves the selection'`: numbers, side 13. Tap 49: `selectedCell` is 49. Tap 10: `selectedCell` is 10, the canvas's `selectedCell` is 10, `find.text('49² = 2,401')` finds nothing and `find.text('10² = 100')` finds one.
  - `'tapping the selected cell keeps it'`: tap 49 twice; `selectedCell` is 49.
  - `'a tap repaints without laying the labels out again'`: the `SquarePainter.labels` before and after a tap are `identical`.
  - `'the canvas follows the state and today'`: dates mode, `setAnchor(anchorAtLocalMidnight(2026, 4, 15, FixedOffsetTimeZone(120)))`, clock 9 Nov 2026: the `SquareCanvas` has `mode` dates, `side` 17, that anchor, `stepHours` `squareStepHours` and `todayCell` 209. Then, with no state change, set the `FakeClock`'s `now` to `DateTime.utc(2026, 11, 10, 12)` and `await tester.pump(const Duration(minutes: 1))`: `todayCell` is 210. After `setMode(SquareMode.numbers)`, `todayCell` is null.
  - `'in Hebrew the cell left of the centre is still 2'`: `locale: const Locale('he')`, numbers, side 13; `tapAt(tester.getCenter(find.byType(SquareCanvas)) - const Offset(41, 0))` (one cell step left of the centre at cell size 40); `selectedCell` is 2.
  - `'a tap right after the square shrinks is ignored'`: numbers, side 13; compute the position of cell 169; `controller.setSize(9)` and `tapAt` it **without pumping in between**; `tester.takeException()` is null and `selectedCell` is null.
  - `'reads one state provider and adds no scope'` (ARCH-3, as `square_arch3_test.dart`): the observed providers are `{squareStateProvider, squareClockProvider, squareTimeZoneProvider}` and there is one `ProviderScope`.

- [ ] **Step 3:** `... flutter test test/t_ui_4_test.dart test/board/square_board_test.dart`. Expected: FAIL, `SquareBoard` is not defined.
- [ ] **Step 4:** Implement `SquareBoard`. Watch `squareStateProvider.select((s) => (s.mode, s.size, s.anchor, s.selectedCell))` and `squareTimeZoneProvider`; wrap only the `SquareCanvas` in a `ValueListenableBuilder` on `SquareTodayHost.of(context)`. `onCellTap` reads the current size with `ref.read` and calls `select` only if `squareSelectionIsValid` (D6). Export the file.
- [ ] **Step 5:** Rerun the two files. Expected: PASS.
- [ ] **Step 6:** Commit `feat(ZOD-SQR-010): select a cell by tapping it`.

---

### Task 4: Review, verify, document

- [ ] **Step 1:** One independent review of the whole branch by a fresh reviewer (`superpowers:requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** From the root, with the pinned SDK first on `PATH` for Melos: `"$HOME/fvm/versions/3.50.0/bin/dart" run melos run lint` (exit 0); `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture`; `"$HOME/fvm/versions/3.50.0/bin/flutter" test` in `packages/feature_square`, then in `apps/astro_mobile`.
- [ ] **Step 3:** Task file: tick the criteria that passed, set the status. Add notes to:
  - ZOD-SQR-020: mount `SquareBoard(cellSize:)` in place of `SquareCanvas`; it reads the state and wraps itself for today's cell, which replaces the SQR-005 and SQR-009 mounting instructions (one `SquareTodayHost` is still the screen's job). Still open from those notes: `cellSize` from ZOD-SQR-014; whether to react to a runtime device time-zone change; the device check that the today mark moves at midnight and after a return from the background. A new state field that changes a label must be added to `SquareBoard`'s `select` record and passed to the canvas. On a phone the first tap makes the details appear above the square (SQ-16) and pushes the square down; check that this is acceptable on a device.
  - ZOD-SQR-015: wrap `SquareBoard` in the scroll container; taps and drags are already told apart.
  - ZOD-SQR-011: move the selection with `SquareController.select`; `SquareBoard` is the place for the focus and key handling. The tap detector in `SquareCanvas` is excluded from semantics, so per-cell semantics need their own tap action.
  - ZOD-TST-014: T-UI-4 is `packages/feature_square/test/t_ui_4_test.dart` (group `T-UI-4`).
- [ ] **Step 4:** Update `docs/development/TASKS.md` and `docs/PROGRESS.md` (verification results with the code head), commit, push, open the PR, record its link.

No device check: nothing mounts the square until ZOD-SQR-020.

## Execution

Sequential, in this session: each task consumes the one before it.

## Plan review

**Round 1: needs a decision.** No Critical.

| ID | Severity | Finding | Result |
| --- | --- | --- | --- |
| I1 | Important | The drag test passes with `onTapDown` | Applied: a held drag first |
| I2 | Important | No test that today's mark follows a clock tick | Applied |
| M1 | Minor | The Hebrew test took its tap point from the geometry under test | Applied |
| M2 | Minor | The ZOD-SQR-020 note dropped open items | Applied |
| M3 | Minor | D5 wording | Applied |
| U1 | Decision | Who owns per-cell screen-reader semantics (NFR-X2) | ZOD-SQR-011 (D5; its task file updated) |

**Round 2 (focused): approve after corrections.** All round-1 findings resolved.

| ID | Severity | Finding | Result |
| --- | --- | --- | --- |
| I1 | Important | The new ZOD-SQR-011 criterion included VoiceOver | Applied: TalkBack there, VoiceOver in ZOD-IOS-011 |
| M1 | Minor | The SQR-011 note put the tap detector on `SquareBoard` | Applied |
| M2 | Minor | The test helper did not say it returns the clock | Applied |

No open items.
