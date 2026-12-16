# ZOD-NFR-005 Plan: Fix C, cheaper label paragraphs for the 700 dp resize step

**Task:** ZOD-NFR-005 (spec NFR-P4), branch `task/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render`. Follows Revision 3 of `ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render.md` (Fix E, committed `f1be9ae`; records in `docs/spikes/ZOD-NFR-005-profiler-investigation.md`).
**Status: proposed. Nothing in this plan is implemented.**

**Owner's decisions in force:** Fix C is wanted; Fix D (laying labels out on later frames) is excluded; the plan must show a credible path to 100 ms for the numbers-mode 700 dp step, and no optimisation that only improves it partially may go ahead; every threshold stays; the UI/UX (appearance, label timing, scrolling, interactions, accessibility, responsiveness) is preserved exactly.

## 1. The problem, with the numbers

The gate's resize step at 700 dp (the label font changes from the phone's 12 to the theme's cell style, and the cell size from 38 to 52) in numbers mode: **148 ms at 61×61 and 124 ms at 21×21** (limit 100). Dates and date and time pass (73 ms and 66 ms at worst).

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

Fix C replaces `TextPainter(...)..layout()` for a label by building the paragraph directly with `dart:ui` (`ParagraphBuilder` with one `ParagraphStyle` and one `TextStyle` per label style, shared by every cell, instead of one `TextSpan`, one style conversion and one `TextPainter` per cell). It removes the Dart-side share only. The native layout (56 ms in the profile) stays.

| | 61×61 after scroll | 21×21 after scroll |
|---|---|---|
| step today | 159 ms | 121 ms |
| at most, if all Dart-side creation (42 ms) were free | 117 ms | about 90 ms |
| realistic (half of it) | about 138 ms | about 105 ms |

**Fix C alone does not give a credible path to 100 ms at 61×61.** Even a free paragraph creation leaves about 117 ms. The owner's rule is that such a fix must not go ahead on its own. This plan therefore does not propose Fix C alone, but a gated programme:

1. **Phase 0, measure the ceiling (no kept change).** On the phone, in the real gate's state (after the scroll runs), measure the 700 dp step with (a) the labels layer removed (the ceiling of any label work), (b) a prototype of Fix C's paragraph path, (c) the in-view margin at 1 cell instead of 3, each alone and together, and find what the scroll runs leave behind that doubles the cost (heap size, native cache) by repeating the step after a forced settle and after a recreated app. Prototype code is local and reverted (`git diff --stat` on `packages/` empty after each).
2. **Go or no-go.** Fix C (with the options below) is implemented **only if** Phase 0 shows the step under **90 ms in the gate's state** at 61×61 and 21×21 numbers (a 10 % margin under the limit; the run-to-run spread of one step is about 10 ms). If it does not, the result is reported to the owner with the evidence, and nothing is implemented.
3. **Options that may be combined with Fix C, each pixel-identical and none touching label timing**, to be used only if Phase 0 proves them necessary:
   - *Margin 1 instead of 3 cells* (open decision O1 of Revision 2). The visible cells are all still laid out before they are painted; only the cells that are about to scroll in are fewer, so a fast scroll lays out its next cells during a later paint instead of in advance. Shrinks the 432 cells to about 280. This changes when cells off the screen are prepared, not what is shown, and needs the owner's decision.
   - *Reuse of the paragraph builder state:* one `ParagraphStyle` and one `TextStyle` per label style (primary, time line, each highlight ink), created once per cache.
   - *Cheaper measuring:* the label layer needs each label's width and height (scale to fit). Nothing else of the paragraph is needed before painting.

## 3. Pixel-identity of Fix C (what must not change)

A paragraph built with `dart:ui` from the same `TextStyle` values (font family and package, size, weight, height, letter spacing, colour, locale, `textScaler`, `textHeightBehavior`, strut, centre alignment, `ltr`) lays out and paints the same glyphs as `TextPainter` does, because `TextPainter` builds its paragraph the same way. The risks are the style values `TextPainter` derives from the `TextSpan` and the ambient scale (`textScaler` of the cell labels, the fonts' fallback, the `textHeightBehavior`) that a hand-built paragraph could omit. Mitigation: the paragraph is built from the same `TextStyle.getTextStyle(textScaler:)` and `getParagraphStyle(...)` calls the `TextPainter` uses; and the tests below compare against `TextPainter` for every label the app produces.

## 4. Tasks (only if the Phase 0 gate is passed)

**Task 13: Phase 0 (measurement, no kept change).** Steps: prototype and revert as above; record the table (step times in the real gate's state: today, labels removed, Fix C prototype, margin 1, both) in the profiler record; apply the go or no-go rule; stop and report if no-go. Device runs install only `com.zodiann.app.devicetest`; the production app is never touched.

**Task 14: Fix C (only after Task 13 is go, and after the owner has read its result).**
- [ ] Red tests, added to `test/canvas/square_label_cache_lazy_test.dart` and a new `square_label_paragraph_test.dart`: for every cell of 9×9 and 21×21 squares in the three modes and the three themes, text scales 1.0 and 1.5, phone and tablet label sizes, the new path gives the same paragraph size (width, height, baseline) and the same recorded `drawParagraph` pixels (a golden comparison of a rendered cell sheet against the `TextPainter` path, byte-identical); `recolor` still reaches every entry; `dispose` disposes every paragraph once.
- [ ] Green: the entry holds a prepared paragraph instead of a `TextPainter`; `recolor` (a theme change) rebuilds the paragraph of the laid-out cells with the new colour (cheap: the same text and layout); the label layer, the marks layer and the semantics read the same sizes.
- [ ] Whole `feature_square` suite, `astro_mobile` host tests, lint, architecture tests.
- [ ] Device: the NFR-005 run (with the owner's approval of the device run) and the NFR-003 run again, since the label path is shared; record both.
- [ ] If any golden or size comparison differs by a single pixel, Fix C is not used; nothing is merged.

## 5. Risks

- The doubling in the gate's state is unexplained; Phase 0 exists to explain it first. If the cause is outside the labels (heap or native caches), Fix C may not matter at all, and the answer is a different, equally pixel-neutral fix, which then gets its own plan.
- A prototype that gains less than the table promises: the go or no-go rule stops it.
- Memory: unchanged (one paragraph per laid-out cell, as now).

## 6. What this plan does not do

It does not change any threshold, delay any label (no Fix D), change what is drawn, touch the scroll behaviour, or change the production app. It does not close NFR-005: that also needs the scroll raster criterion (see `ZOD-NFR-005-app-shell-raster-investigation.md`).
