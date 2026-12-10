# ZOD-SQR-005: The Square Canvas (single-canvas cell grid) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** `feature_square` draws the whole spiral grid (3 × 3 up to 61 × 61, 3,721 cells) as **one** `CustomPaint` inside one `RepaintBoundary`, in a fixed left-to-right island: 1 px `cell-line` gaps, a 1 px `line` outer border, and each cell's text centred, per mode: `1,771` (numbers), `4.1.22` (dates), `4.1.22` over `04:00` (date and time, second line at 86 % size and 78 % opacity).

**Architecture:** The canvas follows the wheel's pattern (ZOD-WHL-001): `SquareCanvas` (widget: `RepaintBoundary` > ltr `Directionality` > `CustomPaint`), `SquarePainter` (one painter that reads no provider and runs an ordered list of `SquareLayer`s), and layers. ZOD-SQR-005 supplies two layers (grid, labels); ZOD-SQR-006 (fills), 008 (borders) and the marks add more without touching the painter. What a cell says is a pure function (`squareCellLabel`) of mode, anchor, step, zone and cell number; geometry is a pure `SquareGridGeometry`. The painter takes everything it draws as constructor fields. The widget takes plain values (mode, side, anchor, step hours, zone, cell size), **not** `SquareState`, so it stays testable and the screen (ZOD-SQR-020) does the provider read.

**Tech Stack:** Flutter (pinned in `.fvmrc`), `gann_core` (`spiralCell`, `cellNumber/cellDate/cellMoment/localWallClock`, `formatCellDate/Time`), `shared_ui` (`ZodiannSurfaces`, `SquareColors`, `ZodiannTextStyles.cell`).

**Spec:** `docs/development/gann-square/ZOD-SQR-005-build-the-square-canvas-single-canvas-cell-grid.md`; `assets/zodiann-specification.md` ARCH-5, SQ-2 to SQ-4, SQ-20 (content only), L-6, L-14, T-UI-4; `design-reference/zodiann/MASTER.md` §8.2; `design-reference/zodiann/_source/kit.css` (`.sq`, `.cell`, `.cell .t`, lines 331 to 340) and `kit.js` (`cellLabel`, `fmtInt`); `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png`.

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`. `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart`. One package at a time, foreground, `--concurrency=2`. After a cut-off run, run only what is left. Root architecture tests run with plain `D test test/architecture` (never `flutter test`).
- **No numeric layout literals in `feature_square/lib`** (`test/architecture/no_magic_dimensions_test.dart`): the 1 px line and gap, the 0.86 and 0.78 ratios are named, documented constants (read `test/architecture/dimension_literals.dart` first and use what it allows).
- **ARCH-3:** no new provider; new pure code imports neither riverpod nor widgets (`square_single_provider_test.dart`). **ARCH-2:** `gann_core` stays pure Dart (no `intl`, no Flutter).
- **No `astro_core` import** in `feature_square`.
- **Pre-commit gates (last step of each code task):** `D test test/architecture` (root), `D run melos run lint`, then the package's `F test --concurrency=2`.
- **Public repo:** no device ids in any file.
- Not touched: `design-reference/`, the acceptance criteria, `apps/astro_mobile` (the screen is mounted by ZOD-SQR-020), `feature_wheel`.

## Decisions

- **D1. One painter, layers.** `SquareCanvas` builds exactly one `CustomPaint` (and one `RepaintBoundary`, one ltr `Directionality`); no per-cell widget. `SquarePainter` paints its `layers` in order; `SquareLayer` is an abstract class with `paint(Canvas, SquareDrawing)` where `SquareDrawing` carries geometry, colours and the label cache. ZOD-SQR-005 ships `SquareGridLayer` (cell fill, gaps, outer border) and `SquareLabelsLayer`. A later task passes a longer list. The default layer list is a canvas constructor argument, as in `WheelCanvas`.
- **D2. Geometry.** `SquareGridGeometry(side, cellSize)` is pure (`dart:ui` `Offset/Rect/Size` only): `gridSize` = `side * cellSize + (side - 1) * gap + 2 * border` square, `cellRect(col, row)`, and `cellRectFor(n)` using `spiralCell(n)`: column = `x + (side-1)/2`, row = `y + (side-1)/2` (the same orientation as `kit.js` `squareHTML`: `x` right, `y` down). **`cellSize` is the content-box size of a cell** (the kit's `grid-template-columns: repeat(side, cell px)`); the 1 px gap and 1 px border sit outside it, as in the kit, so the canvas is slightly larger than `side * cellSize`. Responsive choice of `cellSize` is ZOD-SQR-014; the canvas just takes it.
- **D3. Cell text.** `squareCellLabel({mode, anchor, n, stepHours, zone})` returns a `SquareCellLabel(primary, secondary?)`: numbers: `formatCellNumber(cellNumber(n))`; dates: `formatCellDate(cellDate(anchor, n))`; date and time: primary `formatCellDate(localWallClock(cellMoment(...)))`, secondary `formatCellTime(...)` of the same wall clock (so a DST change shows as in ZOD-GAN-003's rule: the device zone). It lives in `feature_square/lib/src/canvas/square_cell_label.dart` and reuses the GAN-003 functions; it adds none to `gann_core` except D4. English month-first order (L-12) is ZOD-L10-010, which wraps `formatCellDate`; this task stays day-first and says so in its dartdoc.
- **D4. Thousands separator.** `gann_core` has no integer grouping (`cell_format.dart` formats dates and times only), and `gann_core` must stay free of `intl`. Add `String formatCellNumber(int n)` to `gann_core/lib/src/dates/cell_format.dart`: ASCII digits grouped in threes with `,` (`1771` to `1,771`; `3721` to `3,721`; `1` to `1`), for `n >= 1` (else `ArgumentError`). Fixed comma, not locale-driven: L-14 fixes Western digits in both languages and `kit.js` `fmtInt` is `en-US` in both. Tests in `gann_core/test/dates/cell_format_test.dart`. This is the only `gann_core` change.
- **D5. Text style.** `ZodiannTextStyles.cell` (11.5 px / 1.12, weight 400, tabular figures, bundled family; it is the kit's `.cell`), with only `.copyWith(color: SquareColors.cellInk)` (the role's own colour is `text`). The task file's "micro type role" wording is stale: the `cell` role is the one that carries 11.5 px. No size override. Weight 500 for highlighted cells and the bold centre belong to ZOD-SQR-006 and 008.
- **D6. Date-and-time second line.** The time line is the same style at `0.86` of the font size, `0.78` opacity, weight 400 (`.cell .t`). The two lines are one centred block: the date line, then the time line, each centred horizontally, the pair centred vertically in the cell.
- **D7. Label cost and lifetime.** 3,721 `TextPainter` layouts on every paint would make a later selection repaint slow, so a `SquareLabelCache` (owned by the canvas's `State`) holds the `SquareCellLabel`s and their laid-out `TextPainter`s, built **lazily on first paint** and memoised per key (mode, side, anchor, step hours, zone, text style, cell size), never in `build` or `didUpdateWidget`. **Disposal and swap:** `SquareLabelCache.dispose()` disposes every `TextPainter`, and any use after dispose throws `StateError`. The `State` computes the key **in `build`** (the key includes the text style from the `Theme`, and a theme or locale change does not call `didUpdateWidget`), replaces the cache there when the key differs, hands the new cache to the new `SquarePainter`, and disposes the replaced cache in a **post-frame callback**, never while a painter built from it can still paint. `State.dispose` disposes the current cache. The painter exposes the cache as a public `final SquareLabelCache labels` field (tests read it through `(tester.widget<CustomPaint>(...).painter as SquarePainter).labels`), and `shouldRepaint` is true when the cache instance, colours or layers change. Text scale is ignored (the canvas draws fixed-pixel cells; larger text is SQR-014 and NFR-A2's concern), as the wheel's canvas does. **Fit:** a label wider than its cell is scaled down to fit rather than clipped. This is a safety net, not a verified guarantee, and a deviation from the kit's CSS (which has no fit logic). Whether the SQ-20 minimums (30, 40, 46 px) fit the widest labels (`3,721`; `28.12.99`; `28.12.99` over `23:59`) is measured with the real fonts in a test that records the width and, if a label does not fit, records it as a finding for ZOD-SQR-014 rather than failing; a separate test pins the behaviour (a wider label is scaled, never clipped). Layout cost at 61 × 61 is flagged for ZOD-NFR-005.
- **D8. Inputs and colours.** Colours come from `Theme.of(context).extension<SquareColors>()` (`cellFill`, `cellInk`, `cellLine`) and `ZodiannSurfaces.line`, exactly the tokens MASTER names. The canvas reads the theme once per build and hands the values to the painter; the painter does no theme lookup.
- **D9. Direction (L-6, ZOD-SQR-016).** The ltr `Directionality` island is built here (the same as the wheel), so the grid never mirrors; ZOD-SQR-016 adds the Hebrew verification and its test. The text is drawn with `TextDirection.ltr`.
- **D10. Accessibility.** The canvas is one painted block. Cell-level semantics, the screen-reader summary and the keyboard are later tasks (ZOD-SQR-010, 011, 012); this task adds a `Semantics` node only if a spec line requires one at this level; it does not, so none is added and no empty `Semantics` is created (cell semantics are ZOD-SQR-010's).
- **D11. Verification scope.** Host only. Nothing mounts the canvas before ZOD-SQR-020, so there is no screen to run on a device. Performance at 61 × 61 is measured in ZOD-NFR-005; this task adds a host smoke test that a 61 × 61 paint completes and counts the `CustomPaint` widgets, not a timing assertion (timing on a CI host is flaky). By-eye render (EN and HE shell, graphite dark and light) of 17 × 17 in the three modes against the screenshots, recorded in PROGRESS.
- **D12. Subagents.** Sequential, native (`executing-plans`): the tasks share one directory and each builds on the last.

## Files

| File | Change |
|---|---|
| `packages/gann_core/lib/src/dates/cell_format.dart` | add `formatCellNumber` |
| `packages/gann_core/test/dates/cell_format_test.dart` | tests for it |
| `packages/feature_square/lib/src/canvas/square_grid_geometry.dart` | new: pure geometry |
| `packages/feature_square/lib/src/canvas/square_cell_label.dart` | new: `SquareCellLabel`, `squareCellLabel` |
| `packages/feature_square/lib/src/canvas/square_layer.dart` | new: `SquareLayer`, `SquareDrawing` |
| `packages/feature_square/lib/src/canvas/square_grid_layer.dart` | new: fill, gaps, outer border |
| `packages/feature_square/lib/src/canvas/square_label_cache.dart` | new: laid-out labels, built once per key |
| `packages/feature_square/lib/src/canvas/square_labels_layer.dart` | new: draws the labels |
| `packages/feature_square/lib/src/canvas/square_painter.dart` | new: the one painter |
| `packages/feature_square/lib/src/canvas/square_canvas.dart` | new: the widget |
| `packages/feature_square/lib/feature_square.dart` | export the canvas, label function, geometry, layer base |
| `packages/feature_square/test/canvas/*_test.dart` | new tests (below) |
| `docs/development/gann-square/ZOD-SQR-005-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status, verification, notes for SQR-006, 008, 014, 016, 020 |

## Tasks

### Task 1: `formatCellNumber` (gann_core)

- [ ] **Red:** in `cell_format_test.dart` add cases: `1 -> '1'`, `999 -> '999'`, `1000 -> '1,000'`, `1771 -> '1,771'`, `3721 -> '3,721'`, `1234567 -> '1,234,567'`, the largest supported cell number `maxSpiralNumber` (`'9,007,199,136,250,225'`; no upper bound is enforced beyond `n >= 1`), and `0`, `-1` throw `ArgumentError`. Run; expect compile failure (missing function).
- [ ] **Green:** implement with integer arithmetic and string slicing (no `intl`). Run the package tests; the architecture test `pure_dart_test` stays green.
- [ ] Gates; commit `feat(ZOD-SQR-005): add formatCellNumber (thousands separator)`.

### Task 2: Cell content (`squareCellLabel`)

- [ ] **Red:** `test/canvas/square_cell_label_test.dart`: numbers mode passes `cellNumber(n)` through unchanged and n = 1771 gives `1,771`, n = 1 gives `1`; dates mode with anchor 2022-01-04 gives cell 1 `4.1.22`, cell 2 `5.1.22`, and year rollover `31.12.22` then `1.1.23`; date and time mode with step 4: cell 1 is `4.1.22` over `00:00` for a UTC anchor and a `FixedOffsetTimeZone`, the next cell `04:00`, a day boundary rolls the date; the DST fixture `support/dst_zone.dart` shows the one-hour jump (the GAN-003 rule); an anchor with a non-zero offset in dates mode keeps the anchor's own date (not the UTC date). Run; fail (missing).
- [ ] **Green:** implement `SquareCellLabel` (`primary`, `secondary`, value equality) and `squareCellLabel`, composing the GAN-003 functions; out-of-range cell numbers surface `ArgumentError` from them (the grid never asks for one). Run; pass.
- [ ] Gates; commit.

### Task 3: Geometry

- [ ] **Red:** `test/canvas/square_grid_geometry_test.dart`: `gridSize` for side 3, 17, 61 at cell size 52 (hand-computed with the 1 px gap and border); `cellRect` of the corners; `cellRectFor(1)` is the centre cell; for side 17, `cellRectFor(2)` is the cell to the left of the centre, `cellRectFor(3)` the one above it... **derive the expected positions from `spiralCell(n).x/y`, and cross-check cells 1 to 9 against the 3 × 3 reference in `design-reference/zodiann/_source/kit.js` `cellXY`** (read it first; do not assume the orientation); every cell of side 5 and side 61 maps to a unique, in-bounds rect and the rects do not overlap and are separated by exactly the gap; a side that is even or outside 3 to 61 throws `ArgumentError`. Run; fail.
- [ ] **Green:** implement. Run; pass. Gates; commit.

### Task 4: Layers, painter, label cache

- [ ] **Red:** `test/canvas/square_painter_test.dart` using a recording `Canvas` (`PictureRecorder` plus a mock/spy as `wheel_painter` tests do; read `feature_wheel/test/canvas` first for the pattern): the grid layer draws one background fill, the gaps colour from `cellLine`, and a 1 px stroke in `line` at the outer edge; the labels layer draws one paragraph per cell (3 × 3: 9; date and time: two per cell), each centred in its `cellRectFor(n)` (centre within 0.5 px, both axes), the secondary line at 0.86 size and 0.78 opacity; a label wider than its cell is scaled to fit; `shouldRepaint` is false for equal inputs and true when the label cache instance, side, anchor, step, zone, colours or cell size change; the painter uses its `layers` in order. `square_label_cache_test.dart`: building twice with the same key does not relay out (counts layouts through an injected painter factory); a changed key rebuilds; `dispose()` disposes every painter it made, and the canvas's `State` disposes the old cache on a key change and in `dispose`; layout happens on first paint, not at construction; after `dispose()`, reading the labels or painting with the cache throws `StateError`. A font loader helper is made in `feature_square/test/support/`: copy only the text-face loader of `feature_wheel/test/support/load_wheel_fonts.dart` (Plex Sans Regular and Plex Sans Hebrew Regular, since `cell` is weight 400) and `repo_root.dart`, and fix the doc comment to say `cell`; it is called by the label and painter tests (plain `flutter test` measures text in Ahem otherwise). Run; fail.
- [ ] **Green:** implement `SquareLayer`, `SquareDrawing`, `SquareGridLayer`, `SquareLabelsLayer`, `SquareLabelCache`, `SquarePainter`. Run; pass. Gates; commit.

### Task 5: The canvas widget and the acceptance tests

- [ ] **Red:** `test/canvas/square_canvas_test.dart`: **a 61 × 61 square (3,721 cells) builds exactly one `CustomPaint` whose painter is a `SquarePainter`, under one `RepaintBoundary`, and the subtree under the canvas has no per-cell widget** (find by type: `CustomPaint` count 1 within the canvas; descendant widget count is bounded, a small constant, not thousands); it paints without throwing at 61 × 61 in each of the three modes; the size is `gridSize`; it renders ltr under a `Directionality(rtl)` ancestor (the painter's `textDirection` is ltr and the layout does not mirror); acceptance 3 / T-UI-4: in a numbers-mode canvas the labels for cells 1 to 81 of a 9 × 9 are `formatCellNumber(n)`, and the 61 × 61 corner cell 3,721 reads `3,721` (read through `SquarePainter.labels`, since pixels are not inspectable); a changed mode rebuilds the labels; a theme change (`cellInk`) swaps the cache, paints without throwing, and the old cache is disposed after that frame; a rebuild with equal inputs reuses the cache. A golden test per mode at 9 × 9 (graphite dark, EN) **only if the repo already uses goldens** (`grep -r matchesGoldenFile packages`); if it does not, no goldens are introduced (a by-eye check instead, D11). Run; fail.
- [ ] **Green:** implement `SquareCanvas` (a `StatefulWidget` holding the cache; inputs: `mode`, `side`, `anchor`, `stepHours`, `zone`, `cellSize`, optional `layers`). Export from `feature_square.dart`. Run; pass.
- [ ] **By-eye check** (D11): a throwaway harness (not committed) renders 17 × 17 in the three modes, EN and HE, graphite dark and light, against the screenshots; any difference is fixed or recorded.
- [ ] **Static checks and gates:** `D test test/architecture` (root: magic dimensions, single provider, no `astro_core`, pure Dart), `D run melos run lint`, `F test --concurrency=2` in `feature_square` and `D test` in `gann_core`. Record counts.
- [ ] Commit.

### Task 6: Documentation

- [ ] Correct the task file's stale wording `micro type role` to `cell type role` (wording only; the acceptance criteria are not touched).
- [ ] Set ZOD-SQR-005 to Done (host) in its task file and `TASKS.md` only after verification; tick criteria with evidence (criterion 1: Task 5's widget-tree test; criterion 2: Tasks 1 and 2; criterion 3: Task 5's numbers-mode test). T-UI-4's other parts (selection, highlight) belong to later tasks: say so, do not tick them.
- [ ] Notes for the next tasks: SQR-006 and 008 add layers (no painter change) and own the weights and the centre's bold; SQR-014 supplies `cellSize`; SQR-016 verifies the Hebrew rendering of this canvas; SQR-010 hit-tests with `SquareGridGeometry` (add `cellNumberAt` then); SQR-020 mounts the canvas and reads the provider; ZOD-L10-010 wraps `formatCellDate` for month-first.
- [ ] `docs/PROGRESS.md`: Current Task, plan path, decisions (D4, D5, D7), verification with commands and the branch head, Git State; no approval history (memory rule). Commit, push, open the PR, record the link.

## Review Focus

- The widget tree really has one `CustomPaint` at 61 × 61 (the test inspects the tree, not a count of calls).
- Cell orientation: the spiral's `x` right, `y` down, and cell 2 is **west** of the centre (spiral doc), matching the screenshot, not an assumption.
- `formatCellNumber` at the largest cell number and for non-positive input; no `intl` in `gann_core`.
- Dates mode uses the anchor's own calendar date; date and time mode uses the device zone (GAN-003 rule).
- The label cache key covers every input that changes a label or its layout (a stale label is the main risk).
- The text style is the `cell` role with only the colour overridden; no unnamed layout literals.
- Every `TextPainter` is disposed (cache replaced, `State.dispose`).
- Nothing from SQR-006, 008, 014, 016 or 020 crept in.

## Open items for the owner

1. **Thousands separator** is a fixed comma in `gann_core` (D4), not locale-driven; it is consistent with L-14 and the kit.
2. **Text scale** is ignored inside the canvas (D7); confirm that is acceptable until the accessibility tasks.

## Plan review

### Round 1 (verdict: approve after corrections)

- **I1 (Important)** cell text style: the `cell` role (11.5 / 1.12) already exists; applied (D5, constraints, Tech Stack, Review Focus; the open item on type size removed).
- **I2 (Important)** the minimum-size fit test could not work with Ahem fonts: applied (font loader helper, real-font measurement recorded as a finding for ZOD-SQR-014, behaviour test for scale-to-fit; D7 states it is a safety net and a deviation from the kit).
- **I3 (Important)** `TextPainter` disposal and when layout happens: applied (D7, Task 4 tests).
- **I4 (Important)** how tests read the cache: applied (`SquarePainter.labels`, `shouldRepaint` covers the instance).
- **M1 to M5 (Minor)**: all applied (max-number expectation, numbers pass-through, 9 × 9 and corner expectation, no empty `Semantics`, `--concurrency=2`).
- Needs user decision: none.

### Round 2 (verdict: approve after corrections)

- I1 to I4 and M1 to M5: confirmed resolved.
- **I5 (Important)** where the `State` swaps and disposes the cache (theme changes skip `didUpdateWidget`): applied (D7: key computed in `build`, old cache disposed in a post-frame callback, `StateError` after dispose; tests added in Tasks 4 and 5).
- **M6 (Minor)** which font loader to copy: applied (Task 4).
- **M7 (Minor)** the task file's stale `micro` wording: applied (Task 6 corrects the wording only).
- Needs user decision: none. Two rounds done; no open items remain from the review.
