# ZOD-SQR-006: Highlight Fills (blue / yellow / gray) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Every highlighted cell of the square canvas is filled with its category's `-fill` token (axis blue, diagonal yellow, eighth gray), its text drawn in the matching `-ink` token at weight 500; unhighlighted cells (and the centre) keep `cell-fill` / `cell-ink` at weight 400. A 9 × 9 square shows 16 / 16 / 16 and matches the component sheet's reference grid.

**Architecture:** Builds on ZOD-SQR-005 (`SquareCanvas` > `SquarePainter` > ordered `SquareLayer`s, one `SquareLabelCache`). A new `SquareHighlightLayer` paints the fills between `SquareGridLayer` and `SquareLabelsLayer` (no painter change). The per-cell classification (`classifyHighlight(spiralCell(n))`, ZOD-GAN-002) is computed once per cache build and stored on each `SquareLabelEntry`; the cache lays each highlighted label out in its own ink and weight 500, so `SquareLabelsLayer` is unchanged: it still just paints the entries.

**Tech Stack:** Flutter (pinned in `.fvmrc`), `gann_core` (`classifyHighlight`, `HighlightCategory`, `spiralCell`), `shared_ui` (`SquareColors`, `ZodiannTextStyles.cell`).

**Spec / design:** `docs/development/gann-square/ZOD-SQR-006-render-highlight-fills-blue-yellow-gray-on-the-square-canvas.md`; spec SQ-12 to SQ-15, NFR-X5, EX-11; `design-reference/zodiann/MASTER.md` §2.2; `_source/kit.css` lines 332-340 (`.cell.axis/.diag/.eighth`, `.cell .t`); `components/components_dark.png` and `_light.png` "Square of Nine cells" 9 × 9 grid; `screens/02-square-of-nine_numbers_desktop_en_dark.png`.

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`: `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart`. One package at a time, foreground, `--concurrency=2`; after an interrupted run run only what is left.
- **No colour or numeric literals in `feature_square/lib`** (`test/architecture/no_magic_dimensions_test.dart`, ARCH-7): colours come from `SquareColors`; the weight 500 is `FontWeight.w500` from a named constant.
- **ARCH-3 / ARCH-2:** no new provider; new code imports no riverpod; `gann_core` is not edited.
- **Pre-commit gates (last step of each code task):** root `D test test/architecture`, `D run melos run lint`, then `F test --concurrency=2` in `packages/feature_square`.
- **Public repo:** no device ids in any file. Not touched: `design-reference/`, acceptance criteria, `apps/astro_mobile`, `feature_wheel`, `gann_core`, `shared_ui`.

## Decisions

- **D1. Fills are a layer, not a grid change.** `SquareHighlightLayer` (a `SquareLayer`) draws one `drawRect` per highlighted cell with the category's `-fill`; unhighlighted cells are already `cell-fill` from `SquareGridLayer` and are not redrawn. Default layer list of `SquareCanvas` becomes `[SquareGridLayer(), SquareHighlightLayer(), SquareLabelsLayer()]`. Later layers (SQR-007 marks, SQR-008 borders) paint above it.
- **D2. Classification by position, via `classifyHighlight`.** Cell `n` is classified from `spiralCell(n)`, never from the displayed number or date (EX-11 working assumption, same as ZOD-GAN-002), so the pattern is identical in all three modes and for every anchor. The centre (n = 1) is never classified: it keeps `cell-fill` here; its amber border and ink belong to ZOD-SQR-008.
- **D3. Where the classification lives.** On `SquareLabelEntry` (new field `HighlightCategory? highlight`), computed once in `SquareLabelCache._build()`. It depends on the side only, never on mode/anchor, so it needs no key change; computing it with the labels avoids a second 3,721-cell pass per paint. `SquareHighlightLayer` reads `drawing.labels.entries`. (Alternative rejected: a separate highlight map in `SquareDrawing`; more plumbing, same data.)
- **D4. Ink and weight live in the cache.** The cell's text is laid out once per cache, so the per-cell style is applied there, as the task note from SQR-005 says (no second text drawn over the first). `SquareLabelCache` gains a required `colors` (`SquareColors`) next to `style`; `style` stays the base (`cell-ink`, weight 400) and decides the layout key. For an entry with a category the primary line is laid out with `style.copyWith(color: <category>-ink, fontWeight: squareHighlightWeight)` where `squareHighlightWeight = FontWeight.w500` (a named constant). The key gains the highlighted weight only implicitly (it is a constant) so `SquareLabelKey` needs no new field; the label layout of highlighted entries differs from plain ones, but both are fully determined by the key's inputs.
  MASTER §8 and the task require weight 500 for highlighted cells in all three categories, while `kit.css` gives `.cell.eighth` no weight 500 (only axis and diag). The plan follows MASTER and the task (higher authority); the by-eye check will show eighth cells slightly bolder than the kit's CSS.
- **D5. The time line (date and time mode).** Stays weight 400 (`.cell .t { font-weight: 400 }`), 0.86 size, 0.78 of the **cell's own ink alpha**, in the cell's ink colour (so a blue cell's time is `axis-ink` at 0.78).
- **D6. Theme change.** `recolor(newStyle, newColors)` re-inks every entry from its stored category (plain: `newStyle` colour; highlighted: its category ink from `newColors`) without laying anything out again (weights unchanged, same assertion as today that only colour differs). `SquareCanvas` passes the new `colors` to `_cacheFor`/`recolor` when `SquareColors` changes; the cache must also be recoloured when only `colors` changes while `style` colour is unchanged (a theme moving a `-ink` token only). So the recolor trigger becomes "style differs **or** colours differ", compared by identity: `SquareColors` has no value equality (and `shared_ui` is not edited), so use `!identical(current.colors, colors)`. During a theme animation `lerp` yields a new instance per frame; recolor is allocation-only (no layout), so that is acceptable. `SquareLabelCache` stores `colors` as a mutable field like `_style`, and `recolor(newStyle, newColors)` updates both. The key carries no colours, so `_cacheFor` takes `colors` as a separate argument.
- **D7. Custom highlight rules are out of scope.** `SquareConfig.highlights` and `highlightRuleFor` (rule `colorToken`, user-defined rules) belong to ZOD-EXT-008 (optional). This task maps the three fixed categories to the three token pairs directly: `axis` → `axis-fill`/`axis-ink`, `diagonal` → `diag-fill`/`diag-ink`, `eighth` → `eighth-fill`/`eighth-ink`. The mapping is one small pure function in `feature_square` (`SquareHighlightStyle`/switch on the enum, exhaustive so a new category fails to compile).
- **D8. Fit safety net unchanged.** `SquareLabelsLayer` still scales a block that overflows its cell; weight 500 is slightly wider, which is covered by the existing test shapes plus one new case in `square_painter_test.dart` (where the labels-layer fit tests live: widest label at the SQ-20 minimum cell size in weight 500 still fits or scales, never clips).
- **D9. "Matches the reference grid" is checked two ways.** (a) An automated pixel test: a 9 × 9 square rendered offscreen (`PictureRecorder` + `Canvas`, `SquarePainter.paint`, `picture.toImage`, bytes read inside `tester.runAsync`, else it hangs); the fill colour at a text-free corner of each of the 81 cells equals the expected token for a 9 × 9 pattern transcribed from the component sheet by row and column from each cell's fill colour (the digits are marginal at about 325 px wide, so they are only a cross-check), as letters `A`/`D`/`E`/`.`/`C` in a fixture, cross-checked against 16 / 16 / 16 and `classifyHighlight`. (b) A by-eye comparison of a throwaway render against `components_dark.png`, `components_light.png` and the screen reference, recorded in PROGRESS as in SQR-005 (D11 there). The mini 9 × 9 thumbnail in `kit.css` (`.mini i.axis`) uses saturated `--axis`/`--diag`; it is a different component (saved-squares card); the cells use the `-fill` tokens as the sheet's full-size grid shows.
- **D10. Contrast (NFR-X5).** A token-level test asserts WCAG contrast of each `-ink` on its `-fill` is ≥ 4.5:1 in both themes (graphite, porcelain), plus `cell-ink` on `cell-fill`. If a pair fails, stop and report (the tokens are ZOD-UI-001's and MASTER's); do not change token values here.

## Files

- Create `packages/feature_square/lib/src/canvas/square_highlight_style.dart` (the exhaustive category → fill/ink switch and `squareHighlightWeight`; separate so the cache and the layer both import it without a cycle: cache → layer → `square_layer` → cache).
- Create `packages/feature_square/lib/src/canvas/square_highlight_layer.dart` (the layer).
- Modify `packages/feature_square/lib/src/canvas/square_label_cache.dart` (entry `highlight`, per-entry ink/weight, `colors`, `recolor`).
- Modify `packages/feature_square/lib/src/canvas/square_canvas.dart` (pass `colors`, new default layers, recolor trigger).
- Modify `packages/feature_square/lib/feature_square.dart`: export the two new files (the grid and labels layers are exported there).
- Tests: create `test/canvas/square_highlight_layer_test.dart`, `test/canvas/square_highlight_reference_test.dart` (pixel + pattern), `test/canvas/square_highlight_contrast_test.dart`; modify `test/canvas/square_label_cache_test.dart`, `square_painter_test.dart` and `square_canvas_test.dart` (constructor `colors`, new layer, recolor).
- Docs on completion: task file status + notes, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

## Tasks

- [ ] **T1. Mapping and entry classification (RED first).** Tests: for a 9 × 9 cache the entries' categories count 16 axis / 16 diagonal / 16 eighth and the rest null, centre null; identical for numbers, dates and date-and-time modes and for two different anchors; 3 × 3: 4 axis, 4 diagonal, 0 eighth, centre null; 9 × 9: the literal counts 16 / 16 / 16; for 5 × 5 and 61 × 61 every entry equals `classifyHighlight(spiralCell(n))`. Implement the entry field and the mapping function.
- [ ] **T2. Per-entry ink and weight in the cache (RED first).** Tests: a highlighted entry's primary painter has colour = its `-ink` and weight w500; a plain and the centre entry have `cell-ink`, w400; the secondary line is w400 in the cell's ink at 0.78 alpha; `recolor(style, colors)` with the other theme changes every entry's colour from its category and calls the painter factory zero times; recolor with an identical style but a different `SquareColors` instance still re-inks every highlighted entry; `dispose` unchanged. Implement; update existing cache tests for the `colors` parameter.
- [ ] **T3. The fill layer (RED first).** Tests with the recording canvas: exactly one `drawRect` per highlighted cell, at `cellRectFor(n)`, with the right fill; none for plain cells or the centre; counts 16/16/16 on 9 × 9; the layer order in the painter puts fills after the grid's cell fills and before text (assert by invocation order). Implement `SquareHighlightLayer`.
- [ ] **T4. Canvas wiring and theme change.** `SquareCanvas` default layers, `colors` into the cache, recolor trigger (D6). Tests (the canvas cannot inject the painter factory, so assert identity instead): pump `SquareCanvas` in graphite and read the `SquarePainter` from the `CustomPaint`, keeping `labels` and `labels.entries.first.primary`; re-pump under porcelain (a harness variant, since `pumpSquare` fixes `themeMode: dark`: a new `MaterialApp` with the other `themeMode`, or a wrapping `Theme`). Assert `identical(newPainter.labels, oldLabels)`, `identical(entry.primary, oldPrimary)`, the primary's `text.style.color` changed, a highlighted entry's colour equals porcelain `axisInk`, and the old cache was not disposed after the frame (it was not replaced).
- [ ] **T5. Reference and contrast tests (D9, D10).** Transcribe the 9 × 9 pattern from `components_dark.png` (zoom the crop; the numbers 1-81 are readable) into the fixture and write the pixel test; write the contrast test. If the transcription disagrees with `classifyHighlight`, stop: it is a finding against the spec or the sheet, not something to fix by editing the fixture.
- [ ] **T6. By-eye check.** Throwaway test (not committed) renders 9 × 9 and 17 × 17, both themes, numbers/dates/date and time; compare with the sheet and screen reference; record the result for PROGRESS.
- [ ] **T7. Gates and docs.** Run the pre-commit gates; update task file status (acceptance criteria are ticked only with evidence; if a criterion rests only on the by-eye check, say so), TASKS.md, PROGRESS (Current Task, Next Recommended, Git State, Verification with commands, results and head commit).

## Review Focus

Category computed from position, never from the displayed value; the recolor path (a missed `-ink` update on a theme switch, or a re-layout per animation frame, which SQR-005's review caught once); weight 500 changing widths (fit); the centre stays plain; no colour literal; the cache disposal and replaced-cache rule still holds with the new parameter.

## Open items for the owner

- None blocking. Noted for the owner: custom highlight rules and per-square colours are not honoured here (ZOD-EXT-008); the centre's ink/weight (`kit.css` `.cell.center`: `text`, weight 600) is left to ZOD-SQR-008 with its border.

## Subagents

None: sequential, native. The work shares the label cache and its tests, so it is not independent.

## Plan review

### Round 1

- **Verdict:** approve after corrections. No Critical finding.
- **I1** (Important, `SquareColors` has no `==`): applied. D6 compares colours by identity, the cache stores `colors`, T2 asserts a re-ink for an identical style with a different instance.
- **I2** (Important, unfinished T1 line): applied. T1 states 3 × 3 = 4 / 4 / 0, 9 × 9 = 16 / 16 / 16, 5 × 5 and 61 × 61 against `classifyHighlight`.
- **I3** (Important, T4 test mechanism): applied. T4 asserts identity of the cache and entries across a theme switch, with a harness variant for porcelain.
- **M1** (import cycle): applied. New `square_highlight_style.dart`; both new files exported.
- **M2** (garbled sentence): applied.
- **M3** (MASTER weight 500 for eighths vs `kit.css`): applied as a note in D4; the plan follows MASTER and the task.
- **M4** (transcribe by fill colour; offscreen render method): applied in D9.
- **M5** (fit test file): applied in D8.
- Reviewer verified contrast (D10) will pass: graphite 10.22 / 9.61 / 9.28 / 5.87, porcelain 9.38 / 7.90 / 8.90 / 5.45 (axis / diag / eighth / plain). Not examined by the reviewer: PROGRESS Architecture Conventions and Technical Decisions.
- **Open items:** none. Optional for the owner: weight 500 on eighth cells (MASTER) vs the kit's 400; recommendation is to keep 500.

Round 2 not run: no Critical correction remained after round 1 and every Important one was a clarification, not a change of scope or interface.
