# ZOD-SQR-008: Cell Border Stacking (selected, today, center) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The square canvas draws the inset borders of the selected, today and center cells, stacked from the outside in, in both themes, and gives the center cell's text its own colour and weight.

**Architecture:** A new `SquareBorderLayer` goes between the fills and the text in `SquareCanvas`'s layer list. A pure function `squareCellBorder` maps the three flags to a list of 2 px bands; the layer paints them on at most three cells. `selectedCell` and `todayCell` are plain `int?` inputs of the canvas, passed to the layer through `SquarePainter` and `SquareDrawing`. The label cache gains the center cell's ink.

**Tech Stack:** Flutter (pinned in `.fvmrc`), `shared_ui` (`SquareColors`, `ZodiannSurfaces`, `ZodiannTextStyles.cell`), `gann_core`.

**Spec / design:** `docs/development/gann-square/ZOD-SQR-008-implement-cell-border-stacking-selected-today-center.md`; spec SQ-7, SQ-16; `design-reference/zodiann/MASTER.md` §8.2 "Borders"; `DESIGN_DECISIONS.md` D11, D12; `_source/kit.css` lines 341-346; `screens/02-square-of-nine_dates_desktop_en_dark.png` and `_en_light.png`.

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`: `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart` (from the repo root). In `packages/feature_square` they are `../../.fvm/flutter_sdk/bin/…`; test paths below are relative to that directory. One package at a time, foreground, `--concurrency=2`; after an interrupted run, run only what is left.
- **ARCH-7:** no colour literal in `feature_square/lib`; sizes are named top-level constants.
- **ARCH-3 / ARCH-2:** no new provider; the canvas reads none; `gann_core` and `shared_ui` are not edited (the colour tokens already exist).
- **Pre-commit gates (last step of each code task):** root `D test test/architecture`, `D run melos run lint`, then `F test --concurrency=2` in `packages/feature_square`.
- **Public repo:** no device ids in any file. Not touched: `design-reference/`, acceptance criteria, `apps/astro_mobile`, `feature_wheel`.
- **Out of scope:** computing today's cell (ZOD-SQR-009), tap-to-select (ZOD-SQR-010), the "Today" tags (SQR-009, 012/013), the legend (SQR-018).

## Review Focus

1. Today is far past the anchor, so `todayCell` is larger than the square (500 in a 9 × 9): no today border, no exception. Pinned in T2.
2. The default screen anchors on today, so cell 1 is today; selecting it gives all three states at once: selection line plus the double turquoise. Pinned in T1 and T2.
3. The selection moves: the canvas repaints and no label is laid out again (3,721 cells). Pinned in T3.
4. A selected or today cell that is also highlighted keeps its fill inside the border and its mark on top. Pinned in T2 (fill) and T3 (layer order).
5. A theme switch changes the center cell's text colour on the already laid-out label, even if only `text` changed. Pinned in T4.

## Decisions

- **D1. The eight states.** Bands are 2 px each, listed from the outside in; "gap" shows the cell's own fill.

  | Selected | Today | Center | Bands | Source |
  |---|---|---|---|---|
  | no | no | no | none | |
  | no | no | yes | `center` | MASTER §8.2; kit 341 |
  | no | yes | no | `today` | MASTER §8.2; kit 342 |
  | no | yes | yes | `today`, gap, `today` | MASTER §8.2; SQ-7; kit 343 |
  | yes | no | no | `sel-outer`, `sel-inner` | MASTER §8.2; kit 344 |
  | yes | yes | no | `sel-outer`, `today` | MASTER §8.2; kit 345 |
  | yes | no | yes | `sel-outer`, `center` | kit 346; D12 order |
  | yes | yes | yes | `sel-outer`, `today`, gap, `today` | Product decision, 8 px in all |

  The last row differs from the kit's CSS cascade, which would drop the today cue there.
- **D2. Light theme (D11).** Selection is a 2 px ink line outside a 2 px white line. The porcelain tokens already hold this (`selOuter` `#0B0C0E`, `selInner` `#FFFFFF`), so there is no theme branch in code. Where today or center replaces `sel-inner`, the light theme shows ink plus that colour.
- **D3. Painting.** Each band is a filled ring, `canvas.drawDRRect` between `rect.deflate(i * 2)` and `rect.deflate((i + 1) * 2)` with zero radius, not a centred stroke, so every pixel of a band is exactly its colour. A gap is not painted: it shows what the grid layer put there. This equals the kit's `cell-fill` gap because only the center cell has a gap and the center has no highlight fill.
- **D4. Layer order.** `[SquareGridLayer(), SquareHighlightLayer(), SquareBorderLayer(), SquareLabelsLayer(), SquareMarksLayer()]`. As in the kit, text and marks sit above the inset borders.
- **D5. Inputs.** `selectedCell` and `todayCell` are optional `int?` cell numbers, default null. A number outside `1..side²` draws nothing. The canvas draws what it is given in every mode; the caller passes `todayCell: null` in numbers mode (SQR-009). The center is always cell 1.
- **D6. Center text.** The kit's `.cell.center` gives the text the `text` colour at weight 600, in every mode, with or without borders from other states. `text` is in `ZodiannSurfaces`, not `SquareColors`, so the label cache takes it as a new required `centerInk`. The time line stays weight 400 at 0.78 opacity of that ink. Weight 600 is constant per cell, so `SquareLabelKey` does not change.
- **D7. Fit.** No special case for small cells: an 8 px inset on a small cell may put the label over the inner band, as in the kit. The by-eye check records what it sees for ZOD-SQR-014.

## Files

All under `packages/feature_square/`.

- Create `lib/src/canvas/square_border_layer.dart`: `squareBorderWidth`, `squareCellBorder`, `SquareBorderLayer`.
- Modify `lib/src/canvas/square_layer.dart`: `SquareDrawing.selectedCell`, `.todayCell`.
- Modify `lib/src/canvas/square_painter.dart`: the same two fields, passed on and compared in `shouldRepaint`.
- Modify `lib/src/canvas/square_canvas.dart`: the two inputs, the default layers, `centerInk`.
- Modify `lib/src/canvas/square_label_cache.dart`: `centerInk` and the center cell's style.
- Modify `lib/src/canvas/square_highlight_style.dart`: `squareCenterWeight`.
- Modify `lib/feature_square.dart`: export the new layer.
- Tests: create `test/canvas/square_border_layer_test.dart`; modify `square_painter_test.dart`, `square_canvas_test.dart`, `square_label_cache_test.dart`, `square_highlight_layer_test.dart`, `square_highlight_reference_test.dart`, `square_marks_layer_test.dart`, `test/support/load_cell_fonts.dart`.

## Tasks

### T1. The state-to-bands function

**Files:** create `lib/src/canvas/square_border_layer.dart`, `test/canvas/square_border_layer_test.dart`.

**Produces:**

```dart
const double squareBorderWidth = 2;

/// The bands of a cell's inset border, outermost first, each
/// [squareBorderWidth] wide; null is a gap. Empty for a plain cell.
List<Color?> squareCellBorder({
  required bool selected,
  required bool today,
  required bool center,
  required SquareColors colors,
});
```

- [ ] **Step 1: failing test.** One case per row of D1's table (all eight), run with graphite and with porcelain colours, for example:

```dart
expect(
  squareCellBorder(selected: true, today: true, center: true, colors: c),
  [c.selOuter, c.today, null, c.today],
);
expect(
  squareCellBorder(selected: true, today: false, center: true, colors: c),
  [c.selOuter, c.center],
);
expect(
  squareCellBorder(selected: false, today: false, center: false, colors: c),
  isEmpty,
);
```

- [ ] **Step 2:** `F test --concurrency=2 test/canvas/square_border_layer_test.dart`; expect a compile failure (the file does not exist).
- [ ] **Step 3:** implement `squareCellBorder`.
- [ ] **Step 4:** same command, expect pass. Gates; commit `feat(ZOD-SQR-008): map cell states to border bands`.

### T2. The border layer

**Files:** `square_border_layer.dart`, `square_layer.dart`, `square_painter.dart`, `lib/feature_square.dart`; tests `square_border_layer_test.dart`, `square_painter_test.dart`.

**Consumes:** `squareCellBorder`, `SquareGridGeometry.cellRectFor(int n)`.

**Produces:** `final class SquareBorderLayer implements SquareLayer` (const); `final int? selectedCell` and `final int? todayCell` as optional named parameters on `SquareDrawing` and `SquarePainter`.

- [ ] **Step 1: failing pixel tests** (the AC evidence). Render a 9 × 9 numbers square, cell size 52, through `SquarePainter` with `[SquareGridLayer(), SquareHighlightLayer(), SquareBorderLayer()]` (no text), as `square_highlight_reference_test.dart` renders and reads pixels. For each theme and each of the seven non-empty rows of D1, on all four sides of the cell at its mid-line, assert both pixels of every band (distances `2i` and `2i + 1` from the edge; for distance `d`, x = `left + d` or `right - 1 - d` at the mid-row, and y = `top + d` or `bottom - 1 - d` at the mid-column) and both pixels just inside the last band. Expected colours are **literals** from MASTER §2.2, not read from the tokens:

  | | `center` | `today` | `sel-outer` | `sel-inner` | `cell-fill` (the gap; inside the border on cell 1 and the plain cell) | `axis-fill` (inside the border on cell 2) |
  |---|---|---|---|---|---|---|
  | graphite | `F5A524` | `2DD4BF` | `FFFFFF` | `08080A` | `0E0E11` | `16305A` |
  | porcelain | `D97706` | `0E9F8E` | `0B0C0E` | `FFFFFF` | `FFFFFF` | `DCE8FF` |

  Cells: center rows use cell 1; the others use cell 2 (an axis cell, so the pixels inside the border are the axis fill) and, for `today` alone, also a plain cell picked with `classifyHighlight(spiralCell(n)) == null && n != 1`. Cell 2 keeps its category fill inside the border. For the all-three row, also assert that the pixel at `(2i, 2i)` from the cell's top-left corner is band `i`'s colour (the cell fill for the gap), so a rounded ring fails.
- [ ] **Step 2: failing call-count tests** on a recording canvas: with nothing selected and no today, a 61 × 61 square makes exactly one `drawDRRect` (the center); `selectedCell: 5, todayCell: 7` draws on exactly cells 1, 5 and 7; `selectedCell == todayCell == 5` draws cell 5 once with two bands; `todayCell: 500` on 9 × 9, and `todayCell: 0`, draw only the center and throw nothing; `selectedCell: 82` on 9 × 9 likewise.
- [ ] **Step 3: failing `shouldRepaint` tests** in `square_painter_test.dart`: true when only `selectedCell` differs, true when only `todayCell` differs, false when both are equal.
- [ ] **Step 4:** `F test --concurrency=2 test/canvas/square_border_layer_test.dart test/canvas/square_painter_test.dart`; expect compile failures (`SquareBorderLayer`, `selectedCell` undefined).
- [ ] **Step 5:** implement. The layer visits the set `{1, ?selectedCell, ?todayCell}`, skips numbers outside `1..side * side`, and paints per D3. Export it.
- [ ] **Step 6:** same command, expect pass. Gates; commit `feat(ZOD-SQR-008): draw the selected, today and center borders`.

### T3. Canvas wiring

**Files:** `square_canvas.dart`; test `square_canvas_test.dart`.

**Produces:** `SquareCanvas(..., int? selectedCell, int? todayCell)`.

- [ ] **Step 1: failing tests.** Update the default-layers test to grid, highlight, border, labels, marks (D4) and its name. `selectedCell: 5, todayCell: 7` reach the painter. Pumping the same canvas with `selectedCell: 5` and then `6` gives `after.labels` identical to `before.labels` and `after.shouldRepaint(before)` true. Add both parameters to the test's `_canvas` helper.
- [ ] **Step 2:** `F test --concurrency=2 test/canvas/square_canvas_test.dart`; expect a compile failure (no named parameter `selectedCell`).
- [ ] **Step 3:** add the parameters, document D5 on them, pass them to the painter, add the layer to the default list.
- [ ] **Step 4:** same command, expect pass. Gates; commit `feat(ZOD-SQR-008): give the square canvas its selected and today cells`.

### T4. The center cell's text

**Files:** `square_label_cache.dart`, `square_highlight_style.dart`, `square_canvas.dart`; tests as listed in Files.

**Produces:** `const FontWeight squareCenterWeight = FontWeight.w600;`; `SquareLabelCache({..., required Color centerInk})`; `Color get centerInk`; `void recolor(TextStyle newStyle, SquareColors newColors, Color newCenterInk)`.

- [ ] **Step 1: load the 600 faces.** Add `IBMPlexSans-SemiBold.ttf` and `IBMPlexSansHebrew-SemiBold.ttf` to `load_cell_fonts.dart`.
- [ ] **Step 2: failing tests** in `square_label_cache_test.dart`: in all three modes, `entries[0].primary` has colour `centerInk` and weight w600 (literal); in date-and-time mode its time line has `centerInk`'s RGB at alpha × 0.78 and the base weight; `entries[1]` onwards are as before; `recolor` with only a new `centerInk` changes cell 1 with no new layout; `recolor` before the first read applies it. Update the existing tests that treat `entries.first` as a plain cell. Squares of side 3 and 5 have no plain cell, and cell 2 is an axis cell, so the two `recolor` colour tests ("recolor paints the same laid-out painters in the new colour", "recolor before the first read") build with `side: 7` and assert on `entries[25]` (cell 26, the first plain cell). "highlighted text is in its own ink" and "recolor re-inks every entry" check index 0 separately: ink `centerInk`, and in the first of them weight w600. Pass `centerInk` at every constructor and `recolor` call in the test files.
- [ ] **Step 3: failing canvas tests.** Cell 1's ink is `F4F5F7` in graphite and `0B0C0E` in porcelain after a theme switch, same cache instance (the existing "theme change recolours" test moves its `cellInk` assertion to `entries[25]`, cell 26; its side is 9). A theme differing only in `ZodiannSurfaces.text` re-inks cell 1: that test pumps a `MaterialApp` with `themeAnimationDuration: Duration.zero`, builds the second theme with the same `SquareColors` instance, and asserts `painter.colors` is identical before and after. Otherwise the theme animation's lerped `SquareColors` triggers `recolor` and hides a missing `centerInk` comparison.
- [ ] **Step 4:** `F test --concurrency=2 test/canvas`; expect compile failures (`centerInk` undefined).
- [ ] **Step 5:** implement. `_primaryStyleOf` takes the cell number (`recolor` therefore iterates by index, `n = i + 1`); for 1 it returns `base.copyWith(color: centerInk, fontWeight: squareCenterWeight)`. The canvas passes `surfaces.text`, and `_cacheFor` also calls `recolor` when `centerInk` differs. Reword the comment in `square_highlight_reference_test.dart` about the center's amber border: that render leaves out the border layer, so the center is plain.
- [ ] **Step 6:** `F test --concurrency=2 test/canvas`, expect pass. Gates; commit `feat(ZOD-SQR-008): style the center cell's text`.

### T5. By-eye check

- [ ] A throwaway test (not committed) renders, with the default layers, a 17 × 17 dates square with `anchor: OffsetDateTime(DateTime.utc(2026, 4, 15), 0)`, `zone: FixedOffsetTimeZone(0)`, `selectedCell: 139, todayCell: 209` in both themes, to compare with `screens/02-square-of-nine_dates_desktop_en_dark.png` and `_en_light.png`; and a sheet of the eight D1 states at the phone cell sizes 38, 44 and 50 and the minimum 30 (numbers). Check: band order and colour; that `+` and `×` stay legible on selected and today cells (they paint over the border, ZOD-SQR-007 note); label overlap on the three-state cell (D7); how much of each mark falls on a band on selected and on selected-and-today cells, in both themes (the 3:1 mark rule is computed against the fill only); and, with the eight-state sheet also rendered at scale 2.625, that no fill shows through the seams between adjacent bands. Record the result. If a mark is unreadable, stop and ask: the design gives no alternative.

### T6. Review, verify, document

- [ ] Whole-branch review (`superpowers:requesting-code-review`).
- [ ] Verification: `D run melos run lint` and `D run melos run test` (if memory forces it, packages one at a time, recording what ran).
- [ ] Documentation: this task's file (status, notes, criterion ticks only with evidence); notes in ZOD-SQR-009's file (pass `SquareCanvas.todayCell`, null in numbers mode; an out-of-range number is safe), ZOD-SQR-010's (pass `selectedCell`), ZOD-SQR-018's (the legend's swatches can use `squareCellBorder`), ZOD-SQR-014's (D7 observations); `TASKS.md` (the task's status, and the two D11 open-decision entries marked resolved); `PROGRESS.md` (including D1's last row under Technical Decisions).
- [ ] Commit, push, open the PR.

## Acceptance criteria and evidence

| Criterion | Evidence |
|---|---|
| All five MASTER §8.2 combinations render pixel-for-pixel in the dark theme | T2 step 1, graphite, literal colours; T5 against the screenshot |
| Light-theme selection uses the white + ink treatment (D11) | T2 step 1, porcelain; T5 |
| Center that is also today shows the double turquoise (SQ-7) | T1 and T2 step 1, rows 4 and 8 |

No device check: nothing mounts the canvas until ZOD-SQR-020.

## Risks

- T4 changes a constructor used by five existing test files (six call sites), plus T2's new test file; the change is mechanical, but the old assertions on `entries.first` must move to a plain cell, not be dropped.

## Subagents

None. The tasks are sequential and share the same files.

## Plan review

### Round 1

Verdict: approve after corrections. All applied; no product decision needed.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | T4 moved assertions to cell 2, an axis cell; side 3 has no plain cell | Applied: cell 26, side 7 or 9 |
| I1 | Important | The `text`-only theme test could not fail: the theme animation triggers `recolor` anyway | Applied: no animation, same `SquareColors` |
| I2 | Important | The literal colour table lacked `axis-fill` | Applied |
| I3 | Important | The by-eye render named no anchor, so it could not match the screenshots | Applied |
| M1 | Minor | `recolor` needs the cell number; its test calls need the new argument | Applied |
| M2 | Minor | Wrong test file count | Applied |
| M3 | Minor | Stale comment in the reference test | Applied |
| M4 | Minor | Name the D11 entries in `TASKS.md` | Applied |
| M5 | Minor | By-eye check: marks on bands, seams at a fractional scale | Applied |
| M6 | Minor | Mid-line samples would pass a rounded ring | Applied |

### Round 2

Verdict: approve. All round 1 findings resolved; no Critical or Important finding. One Minor (pixel coordinates on the right and bottom edges in T2) applied.
