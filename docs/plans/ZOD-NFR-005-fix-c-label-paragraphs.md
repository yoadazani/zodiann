# ZOD-NFR-005 Plan: Fix C, cheaper label paragraphs for the 700 dp resize step

**Status: not implemented.** Closed on 2026-12-16 by the product owner's acceptance of the NFR-005 results; no further optimisation was authorised.

**Task:** ZOD-NFR-005 (spec NFR-P4), branch `task/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render`. Follows Revision 3 of `ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render.md` (Fix E, committed `f1be9ae`; records in `docs/spikes/ZOD-NFR-005-profiler-investigation.md`).

**Owner's decisions in force:** Fix C is wanted; Fix D (laying labels out on later frames) is excluded; the plan must show a credible path to 100 ms for the numbers-mode 700 dp step, and no optimisation that only improves it partially may go ahead; every threshold stays; the UI/UX (appearance, label timing, scrolling, interactions, accessibility, responsiveness) is preserved exactly.

## 1. The problem, with the numbers

The gate's resize step at 700 dp (the label font changes from the phone's 12 to the theme's cell style, and the cell size from 38 to 52) in numbers mode: **148 ms at 61×61 and 124 ms at 21×21** (limit 100). The other series pass: dates 96 ms at worst (21×21, 4 ms under the limit), date and time 66 ms.

New measurements of this step on the phone (code `f1be9ae`, `square_gate_trim_test`-style runs, now deleted):

| State before the step | 61×61 numbers | 21×21 numbers |
|---|---|---|
| a freshly started app | 75 ms | 82 ms |
| after the gate's scroll runs (as in the real gate) | 159 ms | 121 ms |

- In both states the step lays out the same number of cells: **432** (the cells in view plus a margin of 3).
- Taking the labels layer out of the canvas turns a 81 to 93 ms step into 53 ms (fresh state): the labels are about 30 to 40 ms of it there. Taking the details panel out as well: 37 ms; and the whole page content: 25 ms.
- In the after-scroll state a 2 s CPU profile of the step shows `SquareLabelsLayer.paint` at **81 ms**: `TextPainter._createParagraph` 42 ms (Dart side: the `ParagraphBuilder`, the style conversion, `build`) and `_NativeParagraph._layout` 56 ms (native shaping and line layout; the two overlap in the inclusive column, they are the two parts of `TextPainter.layout`). The other 120 ms of the sampled frame is the page changing its layout at the breakpoint (the rebuild of the layout builder, the details panel from compact to strip) and the engine's scene building.
- **Why the same 432 cells cost about twice as much after the scroll runs is not explained.** Disposing the old cache is not it (a run with the disposal switched off gave 144 ms). The state is something the scroll runs leave in the process (native text caches or the heap).

## 2. What Fix C can and cannot do (the credibility test)

Fix C replaces `TextPainter(...)..layout()` for a label by building the paragraph directly with `dart:ui`: one `ParagraphStyle` and one `TextStyle` per label style, shared by every cell, instead of one `TextSpan`, one style conversion and one `TextPainter` per cell. It removes the Dart-side share only; the native layout stays.

Shares, rescaled to the 81 ms of the labels layer (sampled figures read as shares): Dart side about 35 ms, native about 46 ms.

| Step, after the scroll runs | 61×61 | 21×21 |
|---|---|---|
| today | 159 ms | 121 ms |
| Fix C, creation free (35 to 42 ms saved) | 117 to 124 ms | 79 to 86 ms |
| Fix C, realistic (half of that) | 138 to 141 ms | 100 to 104 ms |
| Fix C and margin 1 (432 to about 280 cells, 0.65 times), creation free | about 108 ms | about 70 ms |
| labels removed altogether (the ceiling of any label work) | about 78 ms | about 60 ms |

(The 21×21 square has 441 cells, so margin 1 does not shrink the 21×21 count by much: the whole square is nearly in view; the 21×21 figure for margin 1 is an upper bound on the gain.)

**Conclusion, stated plainly: the label path cannot take the 61×61 numbers step to 100 ms.** Fix C alone leaves 117 ms or more; with margin 1 it still leaves about 108 ms; with no labels at all about 78 ms remain, which is the page re-laying itself out at the breakpoint (the compact-to-strip details panel, the layout builder rebuild, scene building) and the unexplained process state of section 1. The step passes only if the labels fall to about 22 ms or less (a 73 % cut), and Fix C with margin 1 gives at best about 63 %. **This plan therefore does not claim a path to 100 ms by Fix C.** Per the owner's rule, Fix C is not implemented unless Phase 0 below finds one.

Decision ND1 for the owner (see section 7): how Phase 0 proceeds.

### Phase 0, measure first (no kept change)

1. **Explain the doubling** (time-boxed to one working session): what the gate's scroll runs leave in the process that doubles the cost of the same 432 cells and also grows the non-label part (heap size and GC counts around the step, native text caches, a forced GC before the step, a recreated app, a run after only the horizontal or only the vertical scroll runs). If the cause is outside the labels, stop, report, and propose a second plan for it.
2. **Measure the ceilings in the gate's state:** the step with (a) the labels layer removed, (b) a prototype of the Fix C paragraph path, (c) margin 1, (d) (b) and (c) together. Each variant is run as 5 fresh-process runs.
3. **Go or no-go rule.** Fix C is implemented only if **in all six series** (numbers, dates and date and time at 61×61 and 21×21) **every changed step is under 100 ms in the gate's state, the median step is under 85 ms, and the worst of the five runs is under 100 ms** for the numbers series' 700 dp step; and the dates series (21×21 dates is at 96 ms today) does not regress. A combination that contains margin 1 is not a go until the owner has decided margin 1 (ND2). Otherwise the result is reported with the evidence and nothing is implemented.
4. Prototype code is local and reverted (`git status --short` empty after each variant). Device runs follow the project's device rules: only `com.zodiann.app.devicetest`, installed over itself with the approval already given for measurement builds, production app untouched, logcat to a file. The results go into the profiler record in a commit `docs(ZOD-NFR-005): ...`.

## 3. Pixel-identity of Fix C (what must not change)

Facts of the current code (`square_label_cache.dart` `_layOut`): `TextPainter(text: TextSpan(text, style), textAlign: center, textDirection: ltr)..layout()`, with **no** `textScaler` (so `TextScaler.noScaling`), no `textHeightBehavior`, no strut, no locale, no ellipsis and no `maxLines`. The labels layer reads `entry.primary` and `entry.secondary` `.width`, `.height` and `.paint`; the marks layer reads `markFor(...)` `.width` and `.paint`; `recolor`, `adoptFrom` and `dispose` set the text or dispose them. The semantics do not read the label cache (they use `SquareCellLabels`). The text scale of the page does not reach the canvas.

A direct path must reproduce `TextPainter.layout` exactly: the style from `TextStyle.getTextStyle(textScaler: noScaling)`, the paragraph style from `TextStyle.getParagraphStyle(textAlign: center, textDirection: ltr, textScaler: noScaling)`, **a first layout at infinite width, then a second layout at the paragraph's maximum intrinsic width** (the content width, so the centred paint offset is 0), and `width` and `height` read from the second. A single layout at infinite width would give an infinite width and a different centring. The "cheaper measuring" option (skip the second layout) is the highest-risk item and must pass the same identity test on its own.

**Recolor and adopt stay lazy.** Today `TextPainter.text =` costs nothing when only a colour changed: the paragraph is rebuilt at paint, for the painted cells only. The new entry therefore stores the style it was built with and a dirty flag; `recolor` and `adoptFrom` only update the stored style (and mark dirty if it differs by colour); the paragraph is rebuilt and laid out at paint, for painted cells only, at the same width. Rebuilding eagerly would cost up to 3,721 paragraphs on every resize step (27 in the 21×21 series) and every frame of a theme animation, which would undo Fix E.

## 4. Tasks (only if the Phase 0 gate is passed and the owner approves)

Branch `task/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render`. Commands from `packages/feature_square` with the pinned SDK (`/c/Users/user/fvm/versions/3.50.0/bin/flutter test <file>`, `flutter analyze`).

**Task 13: Phase 0** as in section 2. Commit: `docs(ZOD-NFR-005): record the Phase 0 measurements`.

**Task 14: Fix C.**
- [ ] **Names.** A new `SquareLabelParagraph` (holds the built `ui.Paragraph` or null when dirty, the text, the stored style, `width`, `height`, `paint(Canvas, Offset)`, `dispose()`) replaces `TextPainter` in `SquareLabelEntry.primary` and `.secondary` and in the marks (`markFor`). The `@visibleForTesting` `SquareTextPainterFactory` seam becomes a `SquareParagraphFactory` seam with the same use (counting layouts).
- [ ] **Existing tests to migrate, keeping their meaning** (lazy layout counts per `entryAt`, adopt, recolor, dispose): `test/canvas/square_label_cache_test.dart`, `square_label_cache_lazy_test.dart`, `square_label_adopt_test.dart`, `square_labels_layer_test.dart`, `square_marks_layer_test.dart`, `square_painter_test.dart`, `square_canvas_test.dart`, and `apps/astro_mobile/integration_test/square_refresh_latency_test.dart` if it reads them.
- [ ] **Red.** New `test/canvas/square_label_paragraph_test.dart`: in the same process, with the real cell fonts loaded through `test/support/load_cell_fonts.dart` (not Ahem), render both paths to a `ui.Image` through a `PictureRecorder` with the real labels and marks layers, and compare the raw RGBA bytes plus width and height, for every entry and mark of a 9×9 and a 21×21 square in the three modes, both themes, every highlight category, the centre, an axis, a diagonal and a scaled-to-fit cell; `recolor` then paint equals a fresh build in the new colour; `adoptFrom` with an unchanged style builds zero paragraphs; `recolor` builds none until paint and then one per painted cell only; the new path uses `TextScaler.noScaling` (a label's size does not change with the ambient text scale). Run: `flutter test test/canvas/square_label_paragraph_test.dart`. Expected failure: compile error, `SquareLabelParagraph` undefined.
- [ ] **Green.** Implement `SquareLabelParagraph` and switch the cache; migrate the tests above.
- [ ] **Verify.** Whole `feature_square` suite, `flutter analyze`, `astro_mobile` host tests, `melos run lint`, architecture tests. Commit: `perf(ZOD-NFR-005): build label paragraphs directly`.
- [ ] **Device** (with the owner's approval of the runs): NFR-005 and NFR-003 again, since the label path is shared. If any pixel comparison differs by one byte, Fix C is not used.

## 5. Risks

- The doubling in the gate's state is unexplained; if its cause is outside the labels, Fix C may not matter, and a different, equally pixel-neutral fix needs its own plan.
- A prototype that gains less than the table promises: the go or no-go rule stops it.
- Memory: one paragraph per laid-out cell, as now.

## 6. What this plan does not do

It changes no threshold, delays no label (**Fix D is excluded, which also removes Revision 3's remark that Fix D is the fallback for O1; this plan supersedes that line**), changes nothing that is drawn, does not touch scrolling, and leaves the production app alone. It does not close NFR-005: the scroll raster criterion is in `ZOD-NFR-005-app-shell-raster-investigation.md`.

## 7. Decisions for the owner

- **ND1 (how Phase 0 proceeds), given that the label path alone cannot reach 100 ms at 61×61:** (a) run Phase 0 as written; (b) widen it to explain the doubling first, because that may be the real fix; (c) add a second lever on the non-label 78 ms (the page's layout change at the 700 dp breakpoint), with its own plan. **Recommended: (b), then (c) if the doubling is not the cause.**
- **ND2 (margin 1):** the visible cells do not change (every cell in view is laid out in the paint that shows it), but a repaint happens when the view leaves the painted range, so the repaint rate during a scroll rises (about every 0.14 s against about every 0.4 s), which touches the scroll criterion; the scroll runs must be repeated with it. It is decided only if Phase 0 shows it is the difference between go and no-go.
