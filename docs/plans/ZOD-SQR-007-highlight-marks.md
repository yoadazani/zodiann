# ZOD-SQR-007: Non-colour Highlight Marks (+ and ×) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Every axis (blue) cell of the square canvas shows a `+` and every diagonal (yellow) cell a `×`, 9 px, in the cell's top-right corner at 70 % opacity. Eighth, plain and centre cells show no mark.

**Architecture:** Builds on ZOD-SQR-006. A new `SquareMarksLayer` is appended to `SquareCanvas`'s default layers and reads each cell's category from `SquareLabelEntry.highlight`. The two mark `TextPainter`s (one per marked category) live in `SquareLabelCache`, which already owns text layout, theme re-inking and disposal, so nothing is laid out in `paint`.

**Tech Stack:** Flutter (pinned in `.fvmrc`), `gann_core` (`HighlightCategory`), `shared_ui` (`SquareColors`, `ZodiannGlyphs`, `ZodiannTextStyles.cell`).

**Spec / design:** `docs/development/gann-square/ZOD-SQR-007-render-non-color-highlight-marks-and.md`; spec NFR-X4, NFR-X5, SQ-12, SQ-13, SQ-21; `design-reference/zodiann/MASTER.md` §8.2; `DESIGN_DECISIONS.md` D10; `_source/kit.css` line 339 (`.cell .mk`); `_source/kit.js` lines 397-404 (`MARK`); `components/components_dark.png` and `_light.png` "Square of Nine cells".

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`: `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart` (from the repo root). One package at a time, foreground, `--concurrency=2`; after an interrupted run, run only what is left.
- **ARCH-7:** no colour literal in `feature_square/lib`; sizes are named top-level constants, as `squareLineWidth` and `squareTimeLineScale` are. The mark text comes from `ZodiannGlyphs.markAxis` / `markDiagonal`, never a literal.
- **ARCH-3 / ARCH-2:** no new provider; no riverpod import; `gann_core` and `shared_ui` are not edited.
- **Pre-commit gates (last step of each code task):** root `D test test/architecture`, `D run melos run lint`, then `F test --concurrency=2` in `packages/feature_square`.
- **Public repo:** no device ids in any file. Not touched: `design-reference/`, acceptance criteria, `apps/astro_mobile`, `feature_wheel`.

## Decisions

- **D1. Geometry and style from the kit.** `.cell .mk`: font size 9, `line-height: 1`, weight 500, opacity 0.7, `top: 1px`, `inset-inline-end: 3px`. The grid is always left to right (SQ-21), so "end" is the physical right: the mark's box has `right = cellRect.right - 3` and `top = cellRect.top + 1`. The size is fixed: it does not scale with the cell size or the system text scale.
- **D2. Style.** `labels.style.copyWith(fontSize: 9, height: 1, fontWeight: w500, color: ink.withValues(alpha: ink.a * 0.7))`, where `ink` is the category's `-ink` (`squareHighlightInk`): the kit's span inherits the cell's text colour. The font family follows the locale like every other text (no per-widget font). In Hebrew the face is IBM Plex Sans Hebrew, whose `+` and `×` widths may differ, so the mark is anchored by its right edge and the corner is the same in both languages.
- **D3. Which cells.** `axis` → `+`, `diagonal` → `×`, `eighth` → none, via an exhaustive switch next to the fill and ink switches. Plain cells and the centre have no category, so no mark. Today and selected cells keep their mark (the kit adds it independently of those classes).
- **D4. Painters live in the cache.** `SquareLabelCache.markFor(category)` returns a lazily built, memoised painter (through the same `_painterFactory`), or null for `eighth`. `recolor` re-inks any built mark painter without laying it out again; `dispose` disposes them; `markFor` after `dispose` throws `StateError`, like `entries`. Rejected: building painters inside `SquareMarksLayer.paint`, which would lay text out on every paint, theme-animation frames included. Marks do not depend on anything outside the existing `SquareLabelKey`.
- **D5. Layer order.** `[SquareGridLayer(), SquareHighlightLayer(), SquareLabelsLayer(), SquareMarksLayer()]`. In the kit the mark is positioned content, painted above the label and above the cell's inset border shadows. ZOD-SQR-008's border layer therefore goes after the fills and before the labels and marks (written into its task notes).
- **D6. Contrast.** The marks are non-text indicators and are held to WCAG 1.4.11, **3:1**, in both themes, at the design's 70 % opacity. Computed: graphite 5.83 (`+`) and 5.60 (`×`); porcelain 4.32 and 3.75. (The porcelain values are under the 4.5:1 for text; the tokens and the opacity are not changed.)
- **D7. No overlap avoidance.** The kit has none: on a small cell a wide label may touch the mark. The by-eye check looks for it at 30 px numbers and records what it sees for ZOD-SQR-014 (responsive cell size), which already holds the label-fit finding.

## Files

All under `packages/feature_square/`.

- Modify `lib/src/canvas/square_highlight_style.dart`: mark constants and `squareHighlightMark`.
- Modify `lib/src/canvas/square_label_cache.dart`: `markFor`, re-ink, dispose.
- Create `lib/src/canvas/square_marks_layer.dart`.
- Modify `lib/src/canvas/square_canvas.dart`: default layers.
- Modify `lib/feature_square.dart`: export the new layer.
- Tests: create `test/canvas/square_marks_layer_test.dart`; modify `test/canvas/square_label_cache_test.dart`, `square_canvas_test.dart`, `square_highlight_contrast_test.dart`.
- Docs on completion: this task's file (status, notes), `ZOD-SQR-008` task notes, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

## Interfaces

```dart
// square_highlight_style.dart
const double squareMarkFontSize = 9;
const double squareMarkOpacity = 0.7;
const double squareMarkTop = 1;
const double squareMarkRight = 3;
const FontWeight squareMarkWeight = FontWeight.w500;

/// `+` for an axis cell, `×` for a diagonal, nothing for an eighth.
String? squareHighlightMark(HighlightCategory category) => switch (category) {
  HighlightCategory.axis => ZodiannGlyphs.markAxis,
  HighlightCategory.diagonal => ZodiannGlyphs.markDiagonal,
  HighlightCategory.eighth => null,
};

// square_label_cache.dart, in SquareLabelCache
final Map<HighlightCategory, TextPainter> _marks = {};

TextStyle _markStyleOf(
  HighlightCategory category,
  TextStyle base,
  SquareColors colors,
) {
  final ink = squareHighlightInk(category, colors);
  return base.copyWith(
    fontSize: squareMarkFontSize,
    height: 1,
    fontWeight: squareMarkWeight,
    color: ink.withValues(alpha: ink.a * squareMarkOpacity),
  );
}

/// The laid-out mark of [category], or null if it carries none.
TextPainter? markFor(HighlightCategory category) {
  if (_disposed) throw StateError('The label cache is disposed');
  final mark = squareHighlightMark(category);
  if (mark == null) return null;
  return _marks[category] ??= _painterFactory(
    mark,
    _markStyleOf(category, _style, _colors),
  );
}

// in recolor(), before the `if (built == null) return;`
for (final MapEntry(key: category, value: painter) in _marks.entries) {
  painter.text = TextSpan(
    text: squareHighlightMark(category),
    style: _markStyleOf(category, newStyle, newColors),
  );
  painter.layout();
}

// in dispose()
for (final painter in _marks.values) {
  painter.dispose();
}
_marks.clear();

// square_marks_layer.dart
/// The non-colour marks (NFR-X4): `+` on axis cells and `×` on diagonal cells,
/// in the top-right corner. It paints above the text.
final class SquareMarksLayer implements SquareLayer {
  const SquareMarksLayer();

  @override
  void paint(SquareDrawing drawing) {
    final entries = drawing.labels.entries;
    for (var i = 0; i < entries.length; i++) {
      final category = entries[i].highlight;
      if (category == null) continue;
      final mark = drawing.labels.markFor(category);
      if (mark == null) continue;
      final rect = drawing.geometry.cellRectFor(i + 1);
      mark.paint(
        drawing.canvas,
        Offset(
          rect.right - squareMarkRight - mark.width,
          rect.top + squareMarkTop,
        ),
      );
    }
  }
}
```

`painter.layout()` in `recolor`: setting `text` marks a `TextPainter` as needing layout before `width` or `paint` can be used. The existing label re-ink sets `text` without calling `layout()`; check in T2 how those painters still paint (the current theme-switch test) and keep the two consistent. A re-ink must not go through `_painterFactory`.

## Tasks

- [ ] **T1. Mark mapping and painters (RED first).** In `square_label_cache_test.dart`: `markFor(axis)` has text `+`, `markFor(diagonal)` text `×` (U+00D7), `markFor(eighth)` is null; style is size 9, height 1.0, w500, colour = the category's `-ink` with alpha × 0.7; two calls return the identical painter and the factory ran once per category; building `entries` alone creates no mark painter (the existing layout counts stay as they are); `recolor` to porcelain changes a built mark's colour with zero factory calls and leaves `width` readable; a mark first requested after `recolor` has the new colour; after `dispose` both painters are `debugDisposed` and `markFor` throws `StateError`. Run: `F test --concurrency=2 test/canvas/square_label_cache_test.dart`, expect compile failure, then implement and expect pass. Gates, commit `feat(ZOD-SQR-007): lay out the highlight marks in the label cache`.
- [ ] **T2. The marks layer (RED first).** `square_marks_layer_test.dart`, with a `TextPainter` subclass injected through `painterFactory` that records `(text, offset)` in `paint`: on 9 × 9 exactly 16 `+` and 16 `×`; each at `Offset(rect.right - 3 - width, rect.top + 1)` of an axis or diagonal cell respectively, matched cell by cell against `classifyHighlight(spiralCell(n))`; none on any eighth or plain cell or the centre; 3 × 3 gives 4 and 4; 61 × 61 matches the classifier's counts; at cell sizes 30 and 64 the offsets keep the same 3 px / 1 px inset. One test paints through `SquarePainter` with the real factory and a recording canvas and asserts that the last `drawParagraph` calls (the marks) come after every label's. Export the layer. Gates, commit `feat(ZOD-SQR-007): add the highlight marks layer`.
- [ ] **T3. Canvas wiring, direction and theme (RED first).** In `square_canvas_test.dart`: the default list is grid, highlight, labels, marks (update the existing test and its name). Same corner in both languages (SQ-21): pump the canvas once with the Latin theme under LTR and once with `withZodiannScript(theme, ZodiannScript.hebrew)` under an outer RTL `Directionality`; for each, paint `SquareMarksLayer` from the pumped painter's `labels` onto a recording canvas, and assert every call's `(offset.dx + markWidth, offset.dy)` list is equal between the two and equals `(rect.right - 3, rect.top + 1)`; also assert the two marks' font families differ, so the test cannot pass by never applying Hebrew. Theme switch: extend the existing dark-to-light test: a mark painter taken before the switch is identical after it and now has porcelain `axisInk` at 0.7. Gates, commit `feat(ZOD-SQR-007): draw the marks on the square canvas`.
- [ ] **T4. Contrast (D6).** In `square_highlight_contrast_test.dart`, for both themes and both marked categories: `Color.alphaBlend(ink × squareMarkOpacity, fill)` against `fill` is ≥ 3.0. This passes on first run (it checks existing tokens), so prove it can fail: temporarily set `squareMarkOpacity = 0.4`, see it fail, restore. Gates, commit `test(ZOD-SQR-007): check the marks' contrast`.
- [ ] **T5. By-eye check.** A throwaway test (not committed) renders 9 × 9 and 17 × 17 in numbers, dates and date and time, both themes, plus numbers at cell size 30 with a 61 × 61 square (widest labels); compare with `components_dark.png`, `components_light.png` and `screens/02-square-of-nine_*_en_dark.png`: glyph, corner, size, faintness. Record the result, and any mark-label overlap (D7).
- [ ] **T6. Review, verify, document.** Whole-branch review (`superpowers:requesting-code-review`), then verification, then: task file status and notes (D6's threshold; acceptance criterion ticks only with evidence), a note in ZOD-SQR-008's file (D5), `TASKS.md`, `PROGRESS.md`. Push and open the PR.

## Acceptance criteria and evidence

| Criterion | Evidence |
|---|---|
| Every blue cell a `+`, every yellow a `×`, gray neither | T2 cell-by-cell tests; T3 default layers |
| Marks legible (70 %, contrast) in both themes | T1 style test; T4 (≥ 3:1, D6); T5 by eye |
| Same corner in Hebrew and English | T3 both-languages test |

No device check is possible: nothing mounts the canvas until ZOD-SQR-020.

## Risks

- A re-inked `TextPainter` used without a new layout would throw at paint; T1 and T3 cover the theme switch.
- Marks on 30 px cells may touch wide labels (D7).
- `no_magic_dimensions_test` / `no_text_literals_test`: run in the gates.

## Subagents

None: sequential, native. Every step shares the cache and the canvas.
