# ZOD-SQR-011: Keyboard and screen-reader cell selection — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans (sequential, this session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Arrow keys move the square's selected cell one step on the board, and TalkBack can move between cells, read each one and select it.

**Architecture:** `SquareBoard` gets the focus node and the key handling, moves from the shown cell with a pure grid step, and scrolls the new cell into view. The canvas stays one `CustomPaint` (ARCH-5): per-cell semantics come from `CustomPainter.semanticsBuilder`, so the nodes exist only while the system has semantics on.

**Tech Stack:** Flutter 3.50.0 (pinned), Riverpod, `feature_square`. No new dependency; one new ARB string (D6).

**Spec:** `docs/development/gann-square/ZOD-SQR-011-implement-keyboard-cell-selection-navigation.md`; `assets/zodiann-specification.md` SQ-19, SQ-21, NFR-X2, NFR-X4.

## Global Constraints

- "arrows move the selection one cell in each direction on the board, up to the edge" (SQ-19): physical grid, not spiral order.
- "The square is always displayed left to right, even in the Hebrew interface" (SQ-21): Left is always the physical left.
- Colour does not carry meaning alone (NFR-X4): a highlighted cell's label says its category.
- There is no empty selection: keys and semantics start from `squareShownCell`, never from `pickedCell` alone.
- One canvas, not one widget per cell (ARCH-5). State is read by the board, not by the canvas (ARCH-3). No colour or size literals; tokens only (ARCH-7).
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter`. Below, `flutter test <file>` means that binary, run in `packages/feature_square`.

## Decisions

- **D1 — Focus indicator (design gap; product owner, 2026-12-14: accepted provided it does not obscure dates or important cell content).** While the board has keyboard focus (`FocusHighlightMode.traditional`; a mouse press also shows it, as on the wheel), a band `ZodiannStates.focusRingWidth` wide in `ZodiannSurfaces.focus` surrounds the selected cell's outer edge, with no gap. It covers the 1 px grid line and 1 px of each neighbour's fill. It is painted **under** every cell's borders, text and marks, so none of them is ever covered. `focus` is the same colour as the selected border in both themes, so it reads as that border growing from 2 px to 4 px.
- **D2 — Edges.** An arrow at an edge does nothing and is consumed, so the default arrow focus traversal cannot leave the square. Tab leaves it.
- **D3 — Modifiers.** Ctrl, Alt and Meta arrows are ignored; Shift has no special step; a held key repeats.
- **D4 — Who gets focus.** Tab reaches the board; a mouse press gives it focus; a touch does not (as the wheel, ZOD-WHL-012).
- **D5 — Scrolling.** A move scrolls only as far as needed to show the cell (not centred). A key move animates (instant under reduce motion). A cell that gains TalkBack focus, and the shown cell when the board gains focus other than by a mouse press, **jump** with no animation (TalkBack: product owner, 2026-12-14).
- **D6 — Cell label (product owner, 2026-12-14).** `Cell {n}` (the existing `squareTodayCellNumber`), then in date modes the long date (and time), then the highlight or Center tag, then Today, joined with `, `. A plain cell says no "No highlight". Every cell that is not selected ends with `, not selected` (product owner, 2026-12-14), from the one new ARB key `squareCellNotSelected`: `not selected` / `לא נבחר`. `selected` is true or false on every cell; TalkBack on Android is expected to say "selected" for the selected cell (checked in Task 6), and the flag alone gives it nothing to say for the others.
- **D7 — Screen-reader cost (product owner, 2026-12-14).** One node for every cell, with the node list cached. Scrolling and selection are measured on the phone, and criterion 4 is ticked only when the product owner judges it usable.

## Review Focus

1. Arrows while the anchor or size text field has focus must edit the field and leave the selection alone (Task 3).
2. After the square shrinks below the picked cell, or with today outside the square, the first arrow starts from the shown cell and never throws (Task 3).
3. A mouse press on a partly scrolled square selects the cell under the pointer: nothing scrolls between press and release (Task 3).
4. In Hebrew, TalkBack goes through a row left to right, as drawn (Task 5).
5. With semantics on, a locale, mode, anchor or time-zone change updates the labels; no stale label survives (Task 5).
6. Tab into a 61 × 61 square shows the ringed cell (Task 3).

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
| Modify `../shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated `zodiann_localizations*.dart` | The `squareCellNotSelected` string |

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

**Files:** Create `lib/src/canvas/square_focus_layer.dart`, `test/canvas/square_focus_layer_test.dart`; modify `square_layer.dart`, `square_painter.dart`, `square_canvas.dart`, `feature_square.dart`, `test/canvas/square_canvas_test.dart` (it pins the default layer list).

**Produces:**
- `int? focusedCell` on `SquareDrawing`, `SquarePainter` (part of `shouldRepaint`) and `SquareCanvas`, all optional.
- `final class SquareFocusLayer implements SquareLayer`: the filled band between `cellRectFor(focusedCell)` and that rect inflated by `focusRingWidth`, in `surfaces.focus`, not anti-aliased (as `SquareBorderLayer`); nothing for null or a cell outside the square. In the default layers it comes after `SquareHighlightLayer` and before `SquareBorderLayer`.

- [ ] **Step 1: Write the failing tests:** `draws the ring around the focused cell` (rects, colour, both themes); `the ring stays outside the focused cell and at most 1 px inside a neighbour` (cell sizes 30, 40, 46 and 58); `borders, text and marks paint after the ring` (default layer order); the geometry test includes an edge cell and a corner cell, where the band covers the outer border and 1 px outside the grid; `the focus colour is the selected border colour in both themes`; `draws nothing for no focused cell or one outside the square`; `a change of focused cell repaints`; in `square_canvas_test.dart`, the default-layer test now expects grid, fills, focus ring, borders, text, marks (rename it to say so).
- [ ] **Step 2:** `flutter test test/canvas/square_focus_layer_test.dart test/canvas/square_canvas_test.dart` fails (`SquareFocusLayer` and `focusedCell` undefined).
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test test/canvas` passes (the existing layer and painter tests included).
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): draw the focus ring on the focused cell`.

### Task 3: Arrow keys on the board

**Files:** Modify `lib/src/board/square_board.dart`; create `test/board/square_board_keyboard_test.dart`.

**Consumes:** `squareCellStep`, `SquareCanvas.focusedCell`, `SquareController.select`, `squareShownCell`, `SquareTodayHost.of(context).value`.

**Produces:** `SquareBoard` becomes a `ConsumerStatefulWidget` with the same constructor. It owns a `FocusNode` under `Focus(key: Key('square-focus'), includeSemantics: false)` and a `Listener` that requests focus on a mouse pointer up. Private `_showCell(int cell, {required bool animate})`.

- `onKeyEvent`: `KeyDownEvent` and `KeyRepeatEvent` of the four arrows without Ctrl, Alt or Meta return `handled`, even when clamped; everything else is `ignored`. The start is `squareShownCell(picked:, today:, size:)` read at the time of the key, not captured from the last build. When the step returns the start cell, nothing is selected or scrolled (an unpicked selection keeps following today); the key is still `handled`.
- The ring: `focusedCell` is the shown cell while `hasFocus` and the highlight mode is `traditional`; follow `wheel_drag_surface.dart`'s `_syncRing`.
- `_showCell`: in a post-frame callback (and `scheduleFrame`), `showOnScreen` on the board's render box with the cell's rect inflated by `focusRingWidth`, extended by `MediaQuery.paddingOf(context)` top and bottom (the top bar covers the page's top). Duration 240 ms when `animate` and neither `disableAnimations` nor `reduceMotion`; otherwise zero. Key moves pass `animate: true`; every other caller passes false. Called after a key move, and after a focus gain that did not come from the `Listener`. On a mouse pointer up over the board (not down: a focused field's tap-outside unfocus would override the request) while the board has no focus, the `Listener` sets a flag, calls `requestFocus` and clears the flag in a post-frame callback in case focus never arrived; the focus listener acts only on the change from unfocused to focused, and reads and clears the flag. The focus-gain reveal runs only in `traditional` highlight mode, with `animate: false`, after the traversal's own jump. `_showCell` returns when not mounted.
- The board's render box must stay the grid's size and origin: `SquareScroller` measures reveals against it.

- [ ] **Step 1: Write the failing tests** (13 × 13 numbers unless said; harness as `square_board_test.dart`; give focus with the `Focus` node's `requestFocus`)

```text
'each arrow selects the neighbouring cell'      from 1: 2, 6, 4, 8
'arrows map the same in Hebrew and English'     the four results under Locale('en') and Locale('he') are equal
'an arrow at the edge keeps the cell and focus' 3 × 3, 2 picked, press left: pickedCell 2, board still has primary focus
'an arrow at the edge leaves an unpicked selection following today'
                                                dates mode, today on an edge cell, press outward: pickedCell null
'a held arrow repeats'                          sendKeyRepeatEvent moves again
'ctrl, alt and meta arrows are ignored'
'shift with an arrow moves one cell'
'the first arrow starts from today's cell'      dates mode: from today's number, one step
'today outside the square starts at the centre' clock far past the anchor, size 3: right selects 6
'an arrow after the square shrinks starts from the shown cell'
'the ring follows keyboard focus only'          traditional: focusedCell == shown; touch highlight mode: null
'a mouse press focuses, a touch does not'      press with kind: PointerDeviceKind.mouse
'a mouse press while the anchor field has focus focuses the board'
                                                then an arrow moves the selection
'Tab reaches the square'
'arrows in a focused text field leave the selection alone'   board beside a SquareAnchorField
```
In `square_board_keyboard_test.dart`, also pump `SquareScreen` at a phone size with a 61 × 61 square, with `tester.view.padding = const FakeViewPadding(top: 64)`:
```text
'walking to an off-screen cell scrolls it into view, below the top padding'
    walk in all four directions, including up from a scrolled-down page; after each press the
    selected cell's global rect is inside the view minus the top padding
'Tab to a large square leaves the shown cell in view'
    one pump after Tab the cell is in view and further pumps move nothing
'a cell already in view does not scroll'
'a mouse press selects the pressed cell in a scrolled square'   press with kind: PointerDeviceKind.mouse
```

- [ ] **Step 2:** `flutter test test/board/square_board_keyboard_test.dart` fails (no widget with key `square-focus`).
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** That file and `test/board test/layout test/square_screen_test.dart test/square_arch3_test.dart` pass.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): move the selected cell with the arrow keys`.

### Task 4: Cell labels and painter semantics

**Files:** Create `lib/src/board/square_cell_labels.dart`, `lib/src/canvas/square_cell_semantics.dart`, `test/board/square_cell_labels_test.dart`, `test/canvas/square_cell_semantics_test.dart`, `../shared_ui/test/l10n/square_cell_not_selected_copy_test.dart`; modify `square_painter.dart`, `square_canvas.dart`, `feature_square.dart`, `../shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated localizations (`/c/Users/user/fvm/versions/3.50.0/bin/flutter gen-l10n`, run in `packages/shared_ui`); `app_en.arb` also gets an `@squareCellNotSelected` description.

**Consumes:** `squareCellDateLines(l, mode:, anchor:, n:, zone:)?.date`, `squareCellTagLabel(l, SquareCellFacts.of(n))`, `l.squareTodayCellNumber(n)`, `l.tagToday`, `l.squareCellNotSelected` (new here).

**Produces:**
- `final class SquareCellLabels`: constructor `(ZodiannLocalizations l, {required SquareMode mode, required int side, required OffsetDateTime anchor, required LocalTimeZone zone, required int zoneRevision})`; `String operator [](int n)` (D6 without Today, built on first read and kept); `bool isFor({...the same fields, required String localeName})`.
- `final class SquareCellSemantics`: `{required SquareCellLabels labels, required String todayLabel, required String notSelectedLabel, required TextDirection textDirection, required ValueChanged<int> onSelect, required ValueChanged<int> onFocused}`.
- `SquareCanvas.semantics` and `SquarePainter.semantics` (`SquareCellSemantics?`, default null: no nodes). The painter's `semanticsBuilder` yields, row by row and left to right, one `CustomPainterSemantics(key: ValueKey(n), rect: geometry.cellRectFor(n))` per cell with `label` (plus Today when `n == todayCell`, then `notSelectedLabel` when `n != selectedCell`), `textDirection`, `sortKey: OrdinalSortKey(row * side + col)`, `button: true`, `selected: n == selectedCell` (true or false on every cell, D6), `onTap`, `onDidGainAccessibilityFocus`.
- `shouldRebuildSemantics`: true only when the labels object (identity), the geometry, `selectedCell`, `todayCell`, `todayLabel`, `notSelectedLabel` or `textDirection` changed.
- `SquareCellLabels` also keeps the last built `List<CustomPainterSemantics>`, keyed on the geometry, `selectedCell`, `todayCell`, `todayLabel`, `notSelectedLabel` and `textDirection`; `semanticsBuilder` returns it unchanged while the key is equal, because Flutter calls the builder on every scroll frame.
- The cached nodes keep their callbacks, so `onSelect` and `onFocused` read the size and state when called and capture nothing from a build.

- [ ] **Step 1: Write the failing tests**

```text
labels: 'numbers mode: the number and the highlight'   en: [1] 'Cell 1, Center', [2] 'Cell 2, Axis', [3] 'Cell 3, Diagonal'
        'a plain cell says only its number'
        'date modes add the long date, and the time'   expected from l.longDate(...), both modes
        'Hebrew uses the Hebrew words'
        'a label is built once'
painter: 'no semantics, no nodes'
         'one node per cell'                           3 × 3 and 13 × 13: side² nodes
         'one cell is selected, every other not selected'  one node Tristate.isTrue and its label has no 'not selected';
                                                       every other Tristate.isFalse and its label ends with it
         'not selected follows the selection, in English and Hebrew'
copy:    'squareCellNotSelected'                         en 'not selected', he 'לא נבחר'
         'today's cell says Today'                     and none when today is outside the square
         'tap and accessibility focus report the cell' performAction on the node
         'rebuild only when what is said changes'      shouldRebuildSemantics cases
         'the same inputs return the same list'
```

- [ ] **Step 2:** `flutter test test/board/square_cell_labels_test.dart test/canvas/square_cell_semantics_test.dart` fails (`SquareCellLabels` and `SquareCellSemantics` undefined); in `packages/shared_ui`, the copy test fails (`squareCellNotSelected` undefined).
- [ ] **Step 3:** Implement. The canvas's tap detector keeps `excludeFromSemantics: true`.
- [ ] **Step 4:** Those files, `test/canvas` and `packages/shared_ui`'s `test/l10n` pass.
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): give each square cell its own semantics`.

### Task 5: Wire the semantics into the board, and measure the cost

**Files:** Modify `lib/src/board/square_board.dart`; create `test/board/square_board_semantics_test.dart`.

**Consumes:** Task 3's `_showCell` and its guarded `select`; Task 4's types.

The board keeps one `SquareCellLabels` in its state and replaces it when `isFor` is false (the zone revision counts in date-and-time mode only, as now). It passes `SquareCellSemantics` with `Directionality.of(context)`, `select`, and as `onFocused` a method that calls `_showCell(n, animate: false)`.

- [ ] **Step 1: Write the failing tests** (with `tester.ensureSemantics()`)

```text
'the semantic tap selects the cell and the details follow'
'the node count follows the size'                       3, 13, 17
'a mode, anchor or locale change updates the labels'
'traversal is left to right in Hebrew and English'      debugListChildrenInOrder(traversalOrder): same cell order, row by row
'accessibility focus jumps to an off-screen cell'   on SquareScreen, phone size, 61 × 61,
                                                        with the 64 top padding; one pump after the action
                                                        the offsets are final, the cell is inside the view,
                                                        and further pumps move nothing
'a zone change on resume updates the date-and-time labels'   as square_resume_zone_test.dart
'cost at 61 × 61, date and time'                        on SquareScreen, phone size; semanticsEnabled: false; 3,721 nodes;
                                                        print the milliseconds of the first pump after
                                                        tester.ensureSemantics(), of a selection change, and of
                                                        20 sideways scroll frames with semantics on and off;
                                                        assert no time limit
```

- [ ] **Step 2:** `flutter test test/board/square_board_semantics_test.dart` fails (the board passes no semantics, so no cell nodes are found).
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** The file passes; record and report the printed figures. **If the selection change takes over 100 ms on the host, or a sideways scroll frame costs over 50 ms more with semantics on than off, stop and report it before going on** (any answer beyond caching changes D7, the product owner's decision).
- [ ] **Step 5:** Commit `feat(ZOD-SQR-011): read and select cells with a screen reader`.

### Task 6: Review, verify, device check, records

- [ ] **Step 1:** One independent review of the whole branch (`requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** From the repository root, run and record: `/c/Users/user/fvm/versions/3.50.0/bin/dart run melos run lint` (exit 0); `/c/Users/user/fvm/versions/3.50.0/bin/dart test test/architecture` (all pass); then `flutter test` in `packages/shared_ui`, `packages/feature_square` and `apps/astro_mobile`, one at a time (all pass).
- [ ] **Step 3: Android phone, TalkBack on** (criterion 4). Build as PROGRESS, Verification, "ZOD-SQR-020 device check" records: in `apps/astro_mobile`, `/c/Users/user/fvm/versions/3.50.0/bin/flutter build apk --debug -PzodiannDeviceTest=true`, then `adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk` (package `com.zodiann.app.devicetest`); ask before installing over anything. In Hebrew and English: swipe through cells and hear each; reach a cell off screen sideways and below (it must jump into view); double-tap selects and the details change; a selected cell is announced "selected" and another "not selected"; explore by touch at the edges of a scrolled square: it must not run away under the finger; at 61 × 61 note any lag when entering the square, while scrolling and after selecting; the product owner judges whether it is usable (D7). Judge lag on a profile build (`flutter build apk --profile`, by the pinned path). It installs as `com.zodiann.app`, so install it only if that package is absent from the phone and the owner agrees, and ask again before removing it. Otherwise judge on the debug build and record that: usable there is enough; lag there is inconclusive and criterion 4 stays unticked until a profile check. Whoever cannot be observed by the session is recorded as the user's report.
- [ ] **Step 4:** If TalkBack does not reach off-screen cells, does not announce both selection states, or is unusably slow, leave criterion 4 unticked, keep the task In Progress and bring the finding to the user.
- [ ] **Step 5:** A hardware keyboard check if the user has one; otherwise record that keys were verified on the host only.
- [ ] **Step 5a:** On the phone or a host render with the cell fonts, in all three modes and both themes, look at the ring beside today's cell, the centre and a marked cell: no date, mark or border is covered, and the focused cell is distinguishable from a selected one without focus (D1).
- [ ] **Step 6:** Update the task file (criteria, notes), `TASKS.md`, `PROGRESS.md`, add to ZOD-IOS-011 that the per-cell semantics exist for VoiceOver to check, and note under PROGRESS's Pressable entry that on Android a `selected` of `false` alone is not announced; record `squareCellNotSelected` in PROGRESS as an approved exception to the `kit.js`-only copy rule. Commit, push, open the PR.

## Risks

- **TalkBack and off-screen painter nodes.** The nodes have no `showOnScreen` handler of their own; the plan scrolls from `onDidGainAccessibilityFocus`. Whether TalkBack walks to off-screen nodes at all can only be seen on a phone (Task 6).
- **Cost.** 3,721 nodes exist whenever any Android accessibility service turns semantics on, not only TalkBack. Each selection change and every scroll frame updates all 3,721 nodes while semantics are on. Measured in Tasks 5 and 6.
- **Ring visibility (D1).** The ring has the selected border's colour, so focus shows as a thicker border. Where a neighbour has its own border, the ring shows only in the grid line on that side.

## Execution

Sequential, in this session: every task builds on the one before, and Tasks 2 to 5 share `square_canvas.dart` and `square_board.dart`, so no subagent split is justified.

## Plan review

**Round 1 (2026-12-14): needs user decision.** All findings applied to the text above.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | Task 6 commands could not run (bare `melos` and `dart`) | Applied: pinned SDK by path |
| I1 | Important | Unselected cells would be announced "not selected" | Applied |
| I2 | Important | Tab to a large square left the ring off screen | Applied: D5, focus-gain reveal, test |
| I3 | Important | The per-scroll-frame semantics cost was not measured | Applied: cached list, measurement, stop rule |
| I4 | Important | A test pins the default layer list | Applied |
| I5 | Important | A clamped arrow would pick today's cell | Applied |
| I6 | Important | Some tests would pass against likely bugs | Applied |
| M1–M5 | Minor | Device-check reference, RED messages, mouse ring, Shift test, PR #131 wording | Applied |
| U1 | Needs user decision | Screen-reader cost at 61 × 61 | Decided by the product owner: D7 |

**Round 2 (2026-12-14, focused): approve after corrections.** All applied; round limit reached, nothing open.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The `adb` install command was wrong | Applied: `adb -s`, APK named, pinned path |
| I1 | Important | A focused text field would override the mouse focus and leave the flag set | Applied: focus on pointer up, flag cleared, test |
| I2 | Important | Scroll lag would be judged on a debug build | Applied |
| I3 | Important | The scroll-frame stop rule had no limit | Applied: 50 ms over semantics off |
| M1–M3 | Minor | Cached callbacks, focus-gain reveal, decisions heading | Applied |

**Revision (2026-12-14):** product-owner decisions on D1, D6 (selected states; replaces round 1 I1) and D5 (instant TalkBack jump), and `main` with ZOD-SQR-018 merged in.

**Revision review, round 1 (2026-12-14): needs user decision.** All applied.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Android does not announce "not selected" from the flag alone | Product owner: add it to the end of the label (D6) |
| M1–M6 | Minor | Colour-match and edge-cell tests, Tab and jump assertions, touch exploration, records | Applied |

**Revision review, round 2 (2026-12-14, focused): approve after corrections.** All applied; nothing open. I1 (Important): `gen-l10n` by the pinned path. M1–M3 (Minor): ARB description, copy-rule record, stop rule for a silent selection state.
