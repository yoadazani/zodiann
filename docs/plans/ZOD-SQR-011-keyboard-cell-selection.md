# ZOD-SQR-011: Keyboard and screen-reader cell selection — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans (sequential, this session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Arrow keys move the square's selected cell one step on the board, and TalkBack can move between cells, read each one and select it.

**Architecture:** `SquareBoard` gets the focus node and the key handling, moves from the shown cell with a pure grid step, and scrolls the new cell into view. The canvas stays one `CustomPaint` (ARCH-5): per-cell semantics come from `CustomPainter.semanticsBuilder`, so the nodes exist only while the system has semantics on.

**Tech Stack:** Flutter 3.50.0 (pinned), Riverpod, `feature_square`. No new dependency and no new ARB string.

**Spec:** `docs/development/gann-square/ZOD-SQR-011-implement-keyboard-cell-selection-navigation.md`; `assets/zodiann-specification.md` SQ-19, SQ-21, NFR-X2, NFR-X4.

## Global Constraints

- "arrows move the selection one cell in each direction on the board, up to the edge" (SQ-19): physical grid, not spiral order.
- "The square is always displayed left to right, even in the Hebrew interface" (SQ-21): Left is always the physical left.
- Colour does not carry meaning alone (NFR-X4): a highlighted cell's label says its category.
- There is no empty selection: keys and semantics start from `squareShownCell`, never from `pickedCell` alone.
- One canvas, not one widget per cell (ARCH-5). State is read by the board, not by the canvas (ARCH-3). No colour or size literals; tokens only (ARCH-7).
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter`. Below, `flutter test <file>` means that binary, run in `packages/feature_square`.

## Decisions (for approval)

- **D1 — Focus indicator (design gap).** The design has no focused-square style. While the board has keyboard focus (`FocusHighlightMode.traditional`), the app's focus ring (colour `ZodiannSurfaces.focus`, `ZodiannStates.focusRingWidth`, `focusRingGap`) is drawn around the selected cell. It overlaps the neighbouring cells by a few pixels.
- **D2 — Edges.** An arrow at an edge does nothing and is consumed, so the default arrow focus traversal cannot leave the square. Tab leaves it.
- **D3 — Modifiers.** Ctrl, Alt and Meta arrows are ignored; Shift has no special step; a held key repeats.
- **D4 — Who gets focus.** Tab reaches the board; a mouse press gives it focus; a touch does not (as the wheel, ZOD-WHL-012).
- **D5 — Scrolling.** A key move scrolls only as far as needed to show the cell (not centred). A cell that gains TalkBack focus does the same.
- **D6 — Cell label.** `Cell {n}` (the existing `squareTodayCellNumber`), then in date modes the long date (and time), then the highlight or Center tag, then Today, joined with `, `. A plain cell says no "No highlight". No new strings.

## Review Focus

1. Arrows while the anchor or size text field has focus must edit the field and leave the selection alone (Task 3).
2. After the square shrinks below the picked cell, or with today outside the square, the first arrow starts from the shown cell and never throws (Task 3).
3. A mouse press on a partly scrolled square selects the cell under the pointer: nothing scrolls between press and release (Task 3).
4. In Hebrew, TalkBack goes through a row left to right, as drawn (Task 5).
5. With semantics on, a locale, mode or anchor change updates the labels; no stale label survives (Task 5).

## Out of scope

VoiceOver on iOS (ZOD-IOS-011); the app-wide keyboard sweep (ZOD-NFR-013) and screen-reader audit (ZOD-NFR-006); 61 × 61 render performance in general (ZOD-NFR-005).

## File structure (all under `packages/feature_square/`)

| File | Responsibility |
|---|---|
| Create `lib/src/board/square_cell_step.dart` | Pure grid step |
| Create `lib/src/board/square_cell_labels.dart` | The spoken label of each cell, built lazily |
| Create `lib/src/canvas/square_cell_semantics.dart` | Labels and callbacks to `CustomPainterSemantics` |
| Create `lib/src/canvas/square_focus_layer.dart` | The focus ring |
| Modify `lib/src/canvas/square_layer.dart`, `square_painter.dart`, `square_canvas.dart` | Carry `focusedCell` and the semantics |
| Modify `lib/src/board/square_board.dart` | Focus, keys, scrolling, labels |
| Modify `lib/feature_square.dart` | Export the four new files |

---

### Task 1: The grid step

**Files:** Create `lib/src/board/square_cell_step.dart`, `test/board/square_cell_step_test.dart`; modify `lib/feature_square.dart`.

**Produces:** `int squareCellStep(int cell, {required int side, required int dx, required int dy})` — `spiralCell(cell)`'s `x + dx`, `y + dy` (y grows downward), each clamped to ±`(side - 1) ~/ 2`, then `spiralNumberAt`.

- [ ] **Step 1: Write the failing tests**

```dart
// (dx, dy): left (-1, 0), right (1, 0), up (0, -1), down (0, 1)
test('each arrow moves one cell from the centre', () {
  // side 3: left 2, right 6, up 4, down 8
});
test('each arrow moves on the grid, not along the spiral', () {
  // side 5: from 3: right 4, down 2
});
test('a step past an edge stays', () {
  // side 3: 2 left, 4 up, 6 right, 8 down stay
});
test('a corner stays in both outward directions', () {
  // side 3: 3 left/up, 5 right/up, 7 right/down, 9 left/down
});
test('walking right from the west edge visits side cells then stops', () {
  // side 61: side - 1 moves change the cell; the next does not
});
```

- [ ] **Step 2:** `flutter test test/board/square_cell_step_test.dart` fails (`squareCellStep` undefined).
- [ ] **Step 3:** Implement and export.
- [ ] **Step 4:** Same command passes.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): add the one-cell grid step`.

### Task 2: The focus ring layer

**Files:** Create `lib/src/canvas/square_focus_layer.dart`, `test/canvas/square_focus_layer_test.dart`; modify `square_layer.dart`, `square_painter.dart`, `square_canvas.dart`, `feature_square.dart`.

**Produces:**
- `int? focusedCell` on `SquareDrawing`, `SquarePainter` (part of `shouldRepaint`) and `SquareCanvas`, all optional.
- `final class SquareFocusLayer implements SquareLayer`: a stroke of `focusRingWidth` in `surfaces.focus` around `cellRectFor(focusedCell)` inflated by `focusRingGap + focusRingWidth / 2`; nothing for null or a cell outside the square. It is the last default layer.

- [ ] **Step 1: Write the failing tests:** `draws the ring around the focused cell` (rect, colour, width, both themes); `draws nothing for no focused cell or one outside the square`; `a change of focused cell repaints`.
- [ ] **Step 2:** `flutter test test/canvas/square_focus_layer_test.dart` fails.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test test/canvas` passes (the existing layer and painter tests included).
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): draw the focus ring on the focused cell`.

### Task 3: Arrow keys on the board

**Files:** Modify `lib/src/board/square_board.dart`; create `test/board/square_board_keyboard_test.dart`.

**Consumes:** `squareCellStep`, `SquareCanvas.focusedCell`, `SquareController.select`, `squareShownCell`, `SquareTodayHost.of(context).value`.

**Produces:** `SquareBoard` becomes a `ConsumerStatefulWidget` with the same constructor. It owns a `FocusNode` under `Focus(key: Key('square-focus'), includeSemantics: false)` and a `Listener` that requests focus on a mouse press. Private `_showCell(int cell)`.

- `onKeyEvent`: `KeyDownEvent` and `KeyRepeatEvent` of the four arrows without Ctrl, Alt or Meta return `handled`, even when clamped; everything else is `ignored`. The start is `squareShownCell(picked:, today:, size:)` read at the time of the key, not captured from the last build.
- The ring: `focusedCell` is the shown cell while `hasFocus` and the highlight mode is `traditional`; follow `wheel_drag_surface.dart`'s `_syncRing`.
- `_showCell`: in a post-frame callback (and `scheduleFrame`), `showOnScreen` on the board's render box with the cell's rect inflated by the ring's outset, extended by `MediaQuery.paddingOf(context)` top and bottom (the top bar covers the page's top). Duration 240 ms, or zero under `disableAnimations` or `reduceMotion`. Called after a key move, not on focus gain.
- The board's render box must stay the grid's size and origin: `SquareScroller` measures reveals against it.

- [ ] **Step 1: Write the failing tests** (13 × 13 numbers unless said; harness as `square_board_test.dart`; give focus with the `Focus` node's `requestFocus`)

```text
'each arrow selects the neighbouring cell'      from 1: 2, 6, 4, 8
'arrows map the same in Hebrew and English'     the four results under Locale('en') and Locale('he') are equal
'an arrow at the edge keeps the cell and focus' 3 × 3, at 2, press left: pickedCell 2, board still has primary focus
'a held arrow repeats'                          sendKeyRepeatEvent moves again
'ctrl, alt and meta arrows are ignored'
'the first arrow starts from today's cell'      dates mode: from today's number, one step
'today outside the square starts at the centre' clock far past the anchor, size 3: right selects 6
'an arrow after the square shrinks starts from the shown cell'
'the ring follows keyboard focus only'          traditional: focusedCell == shown; touch highlight mode: null
'a mouse press focuses, a touch does not'
'Tab reaches the square'
'arrows in a focused text field leave the selection alone'   board beside a SquareAnchorField
```
In `square_board_keyboard_test.dart`, also pump `SquareScreen` at a phone size with a 61 × 61 square:
```text
'walking to an off-screen cell scrolls it into view, below the top padding'
    after each press the selected cell's global rect is inside the view minus the top padding
'a cell already in view does not scroll'
'a mouse press selects the pressed cell in a scrolled square'
```

- [ ] **Step 2:** `flutter test test/board/square_board_keyboard_test.dart` fails on the selection assertions.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** That file and `test/board test/layout test/square_screen_test.dart test/square_arch3_test.dart` pass.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): move the selected cell with the arrow keys`.

### Task 4: Cell labels and painter semantics

**Files:** Create `lib/src/board/square_cell_labels.dart`, `lib/src/canvas/square_cell_semantics.dart`, `test/board/square_cell_labels_test.dart`, `test/canvas/square_cell_semantics_test.dart`; modify `square_painter.dart`, `square_canvas.dart`, `feature_square.dart`.

**Consumes:** `squareCellDateLines(l, mode:, anchor:, n:, zone:)?.date`, `squareCellTagLabel(l, SquareCellFacts.of(n))`, `l.squareTodayCellNumber(n)`, `l.tagToday`.

**Produces:**
- `final class SquareCellLabels`: constructor `(ZodiannLocalizations l, {required SquareMode mode, required int side, required OffsetDateTime anchor, required LocalTimeZone zone, required int zoneRevision})`; `String operator [](int n)` (D6 without Today, built on first read and kept); `bool isFor({...the same fields, required String localeName})`.
- `final class SquareCellSemantics`: `{required SquareCellLabels labels, required String todayLabel, required TextDirection textDirection, required ValueChanged<int> onSelect, required ValueChanged<int> onFocused}`.
- `SquareCanvas.semantics` and `SquarePainter.semantics` (`SquareCellSemantics?`, default null: no nodes). The painter's `semanticsBuilder` yields, row by row and left to right, one `CustomPainterSemantics(key: ValueKey(n), rect: geometry.cellRectFor(n))` per cell with `label` (plus Today when `n == todayCell`), `textDirection`, `sortKey: OrdinalSortKey(row * side + col)`, `button: true`, `selected: n == selectedCell`, `onTap`, `onDidGainAccessibilityFocus`.
- `shouldRebuildSemantics`: true only when the labels object (identity), the geometry, `selectedCell`, `todayCell`, `todayLabel` or `textDirection` changed.

- [ ] **Step 1: Write the failing tests**

```text
labels: 'numbers mode: the number and the highlight'   en: [1] 'Cell 1, Center', [2] 'Cell 2, Axis', [3] 'Cell 3, Diagonal'
        'a plain cell says only its number'
        'date modes add the long date, and the time'   expected from l.longDate(...), both modes
        'Hebrew uses the Hebrew words'
        'a label is built once'
painter: 'no semantics, no nodes'
         'one node per cell'                           3 × 3 and 13 × 13: side² nodes
         'the selected cell is flagged selected'       exactly one
         'today's cell says Today'                     and none when today is outside the square
         'tap and accessibility focus report the cell' performAction on the node
         'rebuild only when what is said changes'      shouldRebuildSemantics cases
```

- [ ] **Step 2:** `flutter test test/board/square_cell_labels_test.dart test/canvas/square_cell_semantics_test.dart` fails.
- [ ] **Step 3:** Implement. The canvas's tap detector keeps `excludeFromSemantics: true`.
- [ ] **Step 4:** Those files and `test/canvas` pass.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): give each square cell its own semantics`.

### Task 5: Wire the semantics into the board, and measure the cost

**Files:** Modify `lib/src/board/square_board.dart`; create `test/board/square_board_semantics_test.dart`.

**Consumes:** Task 3's `_showCell` and its guarded `select`; Task 4's types.

The board keeps one `SquareCellLabels` in its state and replaces it when `isFor` is false (the zone revision counts in date-and-time mode only, as now). It passes `SquareCellSemantics` with `Directionality.of(context)`, `select`, and `_showCell` as `onFocused`.

- [ ] **Step 1: Write the failing tests** (with `tester.ensureSemantics()`)

```text
'the semantic tap selects the cell and the details follow'
'the node count follows the size'                       3, 13, 17
'a mode, anchor or locale change updates the labels'
'traversal is left to right in Hebrew and English'      debugListChildrenInOrder(traversalOrder): same cell order, row by row
'accessibility focus scrolls an off-screen cell into view'   on SquareScreen, phone size, 61 × 61
'cost at 61 × 61, date and time'                        3,721 nodes; print the milliseconds of the first semantics
                                                        build and of a selection change; assert no time limit
```

- [ ] **Step 2:** `flutter test test/board/square_board_semantics_test.dart` fails.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** The file passes; record the two printed figures. **If the selection change takes over 100 ms on the host, stop and report it before going on** (the task asks for per-cell semantics, so the answer is a design decision, not a silent fallback).
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): read and select cells with a screen reader`.

### Task 6: Review, verify, device check, records

- [ ] **Step 1:** One independent review of the whole branch (`requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** Run and record: `melos run lint` (exit 0); `dart test test/architecture`; `flutter test` in `packages/feature_square` and `apps/astro_mobile`.
- [ ] **Step 3: Android phone, TalkBack on** (criterion 4). Build as the previous device checks did (PROGRESS, Verification, ZOD-SQR-018: the `.devicetest` build, `-d <device id>`); ask before installing over anything. In Hebrew and English: swipe through cells and hear each; reach a cell off screen sideways and below (it must scroll into view); double-tap selects and the details change; at 61 × 61 note any lag when entering the square and after selecting. Whoever cannot be observed by the session is recorded as the user's report.
- [ ] **Step 4:** If TalkBack does not reach off-screen cells or is unusably slow, leave criterion 4 unticked, keep the task In Progress and bring the finding to the user.
- [ ] **Step 5:** A hardware keyboard check if the user has one; otherwise record that keys were verified on the host only.
- [ ] **Step 6:** Update the task file (criteria, notes), `TASKS.md`, `PROGRESS.md`, and add to ZOD-IOS-011 that the per-cell semantics exist for VoiceOver to check. Commit, push, open the PR.

## Risks

- **TalkBack and off-screen painter nodes.** The nodes have no `showOnScreen` handler of their own; the plan scrolls from `onDidGainAccessibilityFocus`. Whether TalkBack walks to off-screen nodes at all can only be seen on a phone (Task 6).
- **Cost.** 3,721 nodes exist whenever any Android accessibility service turns semantics on, not only TalkBack. Each selection change updates the node list. Measured in Tasks 5 and 6.
- **Open PR #131** (ZOD-SQR-018) also edits `PROGRESS.md`, `TASKS.md` and the square panel. This plan adds no ARB strings. Merge it before execution, then merge `main` into this branch.

## Execution

Sequential, in this session: every task builds on the one before, and Tasks 2 to 5 share `square_canvas.dart` and `square_board.dart`, so no subagent split is justified.
