# ZOD-NFR-005: profiler investigation of the failed gates

Investigated 2026-12-16, after the NFR-005 gate and the NFR-003 gate were not met (records `ZOD-NFR-005-square-61-rendering.md` and `ZOD-NFR-003-square-refresh-latency.md`). Nothing in the product was changed. This record says what the profiler shows and what it does not.

## Method

- `apps/astro_mobile/integration_test/square_cpu_profile_test.dart` (a profile build, package `com.zodiann.app.devicetest`, code at the commit that adds it) connects to the app's own Dart VM service and uses the VM's sampling profiler (the one DevTools shows) on the main isolate, with a 250 µs sampling period. For each action it prints the functions with the most inclusive and exclusive time. For a horizontal scroll it reads the engine's `Embedder` timeline stream (the raster thread's events).
- Phone: Galaxy A51 (SM-A515F), Android 13, 60 Hz, 411 × 866 logical, Impeller on OpenGLES. The log was captured to a file.
- Real taps for the mode change; the resize is the same stand-in as the NFR-005 test (`tester.view.physicalSize`).
- A sampling profiler adds overhead, so its milliseconds are read as shares and orders of magnitude, not as the gate figures; they agree with the frame figures (a 61×61 build frame of 738 to 1,041 ms against 712 to 975 ms of painting here).

## Build side: confirmed

All numbers are milliseconds of main-isolate time inside the one frame (or 2 s window) of the action.

| Action | Paint (`SquarePainter.paint`) | `SquareLabelCache._build` | of it `TextPainter` layout | of it native paragraph layout | of it paragraph creation |
|---|---|---|---|---|---|
| first render 61×61 dates | 1,100 | 1,046 | 1,007 | 618 | 422 |
| first render 61×61 date and time | 837 | 754 | 718 | 300 | 448 |
| first render 61×61 numbers | 712 | 664 | 644 | 395 | 286 |
| first render 17×17 dates (control) | 86 | 81 | 79 | 65 | – |
| mode numbers → dates, 61×61 | 783 | 735 | 716 | 429 | 296 |
| mode dates → date and time, 61×61 | 975 | 896 | 853 | 353 | 499 |
| resize 660 → 720 dp (cell size changes), 61×61 dates | 781 | 736 | 718 | 424 | 296 |
| select a cell, 61×61 date and time | 67 | none | none | – | – |

- **Cause 1 (confirmed): the label cache lays out every label on the first paint after any change of its key.** `SquareLabelCache._build` builds all 3,721 cells' text and `TextPainter`s (7,442 lines in date and time mode). It takes 91 to 96 % of the paint time, and the paint is nearly all of the build frame, in every event that changes the mode, the anchor, the side or the cell size, and in the first render. The work per cell is about 0.17 to 0.28 ms (0.28 ms for the 17×17 control, 0.18 numbers, 0.20 dates in the later runs and 0.28 on the first, 0.20 date and time at 61×61), so the time scales with the cell count, which is why the 17×17 control is more than ten times faster and 21×21 is 115 to 150 ms.
- **Where the per-cell time goes:** about 60 % in the engine's text layout (`_NativeParagraph._layout`, the shaping and line breaking) in numbers and dates mode and about 40 % in date and time mode; the rest, 40 % and 60 %, in creating the paragraph (`TextPainter._createParagraph`: `TextSpan.build`, `pushStyle`, `build`). Building the label strings, the highlight class and the styles is about 34 ms of the 1,041 ms (3 %): not the cost.
- **The first reader is the highlight layer, not the labels layer.** `SquareHighlightLayer.paint` reads `labels.entries` only for each cell's highlight category, and that read builds and lays out every label (the labels layer then finds them built). The category is a cheap function of the cell number; it is not tied to the text.
- **Disposing the replaced cache** is a further 35 to 99 ms (`_NativeParagraph.dispose`) inside the same frames.
- **A repaint with no relayout** (selecting a cell) costs 67 ms of paint in the main isolate at 61×61, 46 ms of it recording the 3,721 label paragraphs into the picture. It is below the 100 ms limit, but it is a cost proportional to all 3,721 cells, visible or not.
- **Why the size-down events take 130 to 217 ms (not profiled, consistent with it):** the same cause on 441 cells (a 21×21 square is 441 labels: 0.28 ms × 441 ≈ 120 ms), plus the rest of the frame.

## Raster side during a scroll: partly confirmed

A 6 s back-and-forth horizontal drag at 61×61 dates, 304 raster frames (`Embedder` stream, mean per frame):

| Event | Mean per frame (ms) |
|---|---|
| `GPURasterizer::Draw` (the whole raster work) | 12.4 |
| `SurfaceFrame::Encode` (Impeller encoding the display list) | 11.2 |
| of it `ReactorGLES::React` (running the GL commands) | 7.4 |
| `CreateGlyphAtlas` | 0.4 |
| `Canvas::saveLayer` (8 per frame) | 0.2 |

- **Confirmed:** every scroll frame spends 12 ms on average on the raster thread (the p99 of the NFR-005 runs, 20 to 27 ms, is the upper tail of it), and almost all of it is encoding the picture and executing its GL commands, not the layer tree or the glyph atlas. The picture is the one `RepaintBoundary` of the canvas, `61 × cell size` dp on each side (1,830 to 2,800 dp), so each scroll frame draws a picture that holds all 3,721 cells, of which only about 120 to 290 (3 to 8 %) are inside the view (estimate from the minimum cell sizes 46, 40 and 30 dp, and a view of about 380 × 700 dp).
- **Not confirmed:** how much of the 12 ms is the 92 to 97 % of the cells that are off screen. The profile cannot separate it: the engine does not report per-draw costs. Impeller may skip some draws outside the clip, and no such skipping appears in the events. The estimate that drawing only the visible cells cuts the raster time several times over is a hypothesis; the plan makes it a measured gate, not an assumption.
- **Not explained:** the four runs with a raster frame over 32 ms (32.5 to 40.2 ms). The timeline shows no event that stands out, and the profile does not cover garbage collection or other processes on the phone.

## What this does not show

- Real finger scrolling, a real window resize, another phone, a release build, TalkBack on (with semantics on, `SquareCellSemantics` builds a node for every cell; that is not measured here), iOS.
- The share of the raster time owed to off-screen cells (above).
- The shape of the sampler's overhead.

## After the fix: the raster side again (2026-12-16)

The build side is fixed (the first render and every NFR-003 event are well within the limits, see the two records). The scroll's raster time is not, and these runs were made to find out why. Probes: `square_raster_probe_test.dart` (6 s drags with the engine's timeline), `square_raster_control_test.dart` (vertical drags on other screens). Same phone, same drag.

| Run | Raster average | Raster p99 | Raster worst |
|---|---|---|---|
| Square, 61×61, before the fix (timeline run) | 12.4 | – | – |
| Square 61×61 (about 300 to 400 cells drawn), after the fix | 12.2, 12.9 | 22.1, 21.1 | 27.3, 30.4 |
| Square 17×17 (289 cells), after the fix | 11.7, 11.5 | 19.0, 17.9 | 56.6, 23.9 |
| Same, with the top bar's backdrop blur removed (a local experiment, reverted) | 12.4, 12.8 | 18.2, 19.7 | 25.8, 87.2 |
| Same, with Impeller turned off (Skia; a local experiment, reverted) | 13.8, 15.1 (61×61) | 48.7, 65.6 | 101, 125 |
| Settings screen, vertical drag | 6.5 | 20.3 | 44.9 |
| About screen, vertical drag | 6.8 | 10.2 | 13.1 |
| Square screen, vertical drag (same session) | 11.2 | 18.4 | 26.4 |

- **The raster time does not depend on how many cells are drawn.** It was 12.4 ms on average with 3,721 cells in the picture and 12.2 ms with about 300 to 400; a 17×17 square gives the same. The hypothesis F5 of the plan (the off-screen cells are most of the raster cost) is **refuted** by this.
- The top bar's backdrop blur is not the cost (removing it changed nothing), and Skia is worse than Impeller on this phone (p99 49 to 66 ms), so neither is a way out.
- The Square screen costs about 5 ms more per frame than the Settings or About screens, whatever the cells; the cause of that difference is not found (the timeline shows about 9 GLES operations and 8 `saveLayer`s per frame, with 7 to 9 ms spent running the GL commands, but not which widgets make them).
- **The limit is hard to reach on this phone in general:** a plain Settings screen dragged the same way has a raster p99 of 20.3 ms and a worst frame of 44.9 ms, over the same 16 and 32 ms limits the Square is held to.
- The timeline events measured per frame: `Rasterizer::DrawToSurfaces` 12 ms, of which `SurfaceFrame::Encode` 10 to 11 ms and `ReactorGLES::React` 7 to 9 ms.

## After Fix E, and the raster ablations (Revision 3, Tasks 11 and 12)

Code `f1be9ae` (Fix E: the laid-out labels are kept when the side or the cell size changes). Phone as before; the full NFR-005 run took 19 min 1 s and every assertion passed. Log of the run: the resize series below.

### Resize, after Fix E

| Series | Changed steps | Over 100 ms | Slowest changed step |
|---|---|---|---|
| 61×61 numbers | 2 | 1 | 148 ms (the 700 dp step) |
| 61×61 dates | 2 | 0 | 73 ms |
| 61×61 date and time | 2 | 0 | 66 ms |
| 21×21 numbers | 27 | 1 | 124 ms (the 700 dp step) |
| 21×21 dates | 7 | 0 | 96 ms |
| 21×21 date and time | 2 | 0 | 62 ms |

Before Fix E: 25 of 27, 3 of 7 and both 61×61 steps were over. Only the **700 dp step of the numbers series** is still over the limit, as the plan said (R2: the label font changes there). The profile of that step (`square_resize_profile_test.dart`, 2 s window, 250 µs period) for 61×61 numbers: `PipelineOwner.flushPaint` 48 ms (of which `TextPainter.layout` 44 ms, the labels laid out again at the new font), `BuildOwner.buildScope` 37 ms (the layout builder rebuild of the whole page: the details panel changes from compact to strip), `RenderView.compositeFrame` 73 ms (scene building, shown as sampled time of the engine call). So about 45 ms of the 148 ms is label layout; the rest is the page changing layout at the breakpoint.

### Raster of a scroll: ablations (Task 12)

`square_ablation_probe_test.dart` (temporary, not kept): 61×61 dates, the same horizontal drag, 6 s per variant, raster time per frame. Each part was removed from the Square page, or from the canvas, by a local edit that was reverted afterwards (`git diff` of `packages/` is empty).

| Removed | Raster avg | Raster p99 | Raster worst |
|---|---|---|---|
| nothing (run 1) | 12.0 | 19.6 | 25.0 |
| the controls panel | 12.8 | 19.1 | 22.9 |
| the details panel | 12.1 | 17.5 | 21.7 |
| the legend | 12.8 | 17.5 | 26.4 |
| controls, details and legend | 12.0 | 18.2 | 24.7 |
| nothing (rerun) | 13.8 | 18.8 | 29.6 |
| **nothing (rerun, second build)** | 12.0 | 16.8 | 27.7 |
| the grid layer | 10.8 | 14.6 | 29.8 |
| highlight / focus / border layer | 11.8 / 11.8 / 11.8 | 17.8 / 16.6 / 16.8 | 21.6 / 19.5 / 21.3 |
| the labels layer | 13.5 | 17.8 | 22.7 |
| the marks layer | 14.0 | 17.7 | 20.4 |
| **all six layers (nothing drawn in the canvas)** | **8.3** | **17.4** | 21.7 |
| `isComplex: true` on the canvas (raster-cache hint) | 11.8 to 14.6 | 17.2 to 19.8 | 20 to 34 |

- With **nothing drawn in the canvas**, the raster p99 is still 17.4 ms (limit 16). The p99 is the same with every single layer removed. The layers add about 3.6 ms to the average and nothing to the p99.
- The p99 therefore comes from the rest of the frame: the app shell and the scroll itself, as the Settings screen (p99 20.3) and the About screen (10.2) already showed.
- No page widget accounts for it, and the raster-cache hint changes nothing.
- The run-to-run spread of the same variant (p99 16.8 to 19.6) is as large as any difference between variants.

**Conclusion:** no change to the square's drawing can bring the scroll's raster p99 under 16 ms on this phone: an empty square already has 17.4 ms. A fix would have to change the app shell's rendering (the top bar, the page, the engine configuration), which is outside what NFR-005 may change without altering the design or the limit. Nothing was changed for it.

## The 700 dp step of the numbers series: the state matters (Revision 4 evidence)

Code `f1be9ae`; temporary probes, deleted afterwards; the product code was restored (`git status` clean).

| State before the 680 to 700 dp step | 61×61 numbers | 21×21 numbers |
|---|---|---|
| freshly started app, no scroll runs | 75 ms (build 66) | 82 ms (build 70) |
| after the gate's scroll runs | 159 ms (build 145) | 121 ms (build 111) |
| after the scroll runs, old cache never disposed (diagnostic) | 144 ms | 112 ms |

- Labels laid out in the step: **432** (61×61 numbers, after the scroll runs).
- Warm repeated 680 to 700 steps with everything on: 59 to 93 ms (61×61), 67 to 85 ms (21×21). Labels layer removed: 33 to 53 ms. Details panel also removed: 35 to 38 ms. Page content removed too: 24 to 26 ms. A step of the series at 680 or 720 dp costs 28 to 50 ms.
- The sampled profile of the step after the scroll runs (2 s window, 250 µs): `SquareLabelsLayer.paint` 81 ms (`TextPainter._createParagraph` 42, `_NativeParagraph._layout` 56 as sampled shares; they exceed 81 because the profiler's inclusive columns of the two calls overlap with the layout callers), `RenderView.compositeFrame` 73 ms, `BuildOwner.buildScope` about 37 ms. These are sampled milliseconds read as shares, as above.
- **Not explained:** why the same 432 cells cost about twice as much after the gate's scroll runs. Disposing the old cache is not the cause. The non-label part of the step also grows (about 53 ms fresh against about 78 ms), so it looks like process state (heap or native caches), not the labels.

## Iteration 1: margin 1 and the Vulkan backend (measured; the backend is not kept)

Phone as before, battery 27 to 29 % on USB (it drains under these runs; run-to-run drift is large, see below). Full NFR-005 run, 19 min 1 s, all assertions passed. The build had the view margin at **1 cell** (kept, see below) and Impeller on **Vulkan** (a manifest meta-data line `io.flutter.embedding.android.ImpellerBackend`, tried and **reverted**: it changes the engine for every user and needs the owner's decision).

**The backend.** Without the line the log reads `Using the Impeller rendering backend (OpenGLES)`; with it, `(Vulkan)`: the phone supports Vulkan 1.1, and Impeller does not choose it by default for this GPU. Probe, same drive, dates 61×61: raster p99 16.7 to 20.9 ms on OpenGLES, 14.5 to 16.5 ms on Vulkan; average 11.9 against 10.0 ms.

| Check | Result (margin 1 and Vulkan) | Limit |
|---|---|---|
| Scroll, raster p99 (18 runs) | 13.4 to 18.8 ms; over 16 in **9** of 18 runs | 16 ms |
| Scroll, a raster frame over 32 ms | in **6** of 18 runs (up to 40.5 ms) | none |
| Scroll, build p99 | at most 9.8 ms | 16 ms |
| Resize, 61×61 numbers | 2 changed steps, 1 over: **114 ms** (700 dp) | 100 ms |
| Resize, 21×21 numbers | 27 changed steps, 1 over: **116 ms** (700 dp) | 100 ms |
| Resize, dates and date and time (61×61 and 21×21) | at most 61 ms | 100 ms |
| First render, gated starts | slowest build at most 54.6 ms | 100 ms |

**Margin 1** takes the 700 dp numbers step from 148 and 124 ms to 114 and 116 ms and the dates steps from 96 ms to 61 ms at worst. It changes nothing that is drawn: every cell in view is laid out in the paint that shows it; a repaint happens when the view leaves the cells painted, which is more often (the first paint and the scroll tests were adjusted: 30 dp inside one cell does not repaint; a 10 s sweep repaints at most 90 times). It is kept.

**Device drift.** The 700 dp step of the numbers series, from the same app state, measured 68 to 126 ms in a fresh process and 160 to 280 ms after 40 s of scroll runs at 27 to 29 % battery; forcing a garbage collection did not change it (heap 18 to 28 MB), restarting the app did (about 100 to 120 ms). The effect of margin 1 inside that noise was 15 to 20 %.

**What is left.** The 700 dp step of the numbers series (114 and 116 ms) and the scroll raster p99 and its frames over 32 ms. The remaining lever for the step is Fix C (about 10 to 15 ms of the Dart-side paragraph creation), which would bring it to about 100 ms, within the noise. The scroll criterion "no frame over 32 ms" failed in 6 of 18 runs even on Vulkan and with nothing drawn in the canvas, and the same drag on the Settings screen has frames of 45 ms; the Square's drawing cannot change that.
