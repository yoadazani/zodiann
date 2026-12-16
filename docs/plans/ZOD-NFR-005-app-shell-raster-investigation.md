# ZOD-NFR-005 Plan: investigation of the app shell's raster floor

**Task:** ZOD-NFR-005 (spec NFR-P4), same branch. **Status: proposed. Nothing in this plan is implemented.** It is an investigation plan: no experiment keeps a change; any fix that comes out of it is a separate, reviewed plan that the owner must approve.

**Owner's decisions in force:** option (c): investigate the app shell (top bar, page structure, rendering-engine configuration); keep every experiment reversible; do not modify the Square's drawing code further; the 16 ms raster p99 limit stays; no criterion is relaxed; the UI/UX is preserved exactly.

## 1. Evidence so far

- The scroll's raster p99 is 20.3 to 26.6 ms in 18 of 18 runs (limit 16 ms). A plain Settings screen dragged the same way has p99 20.3 ms, worst frame 44.9 ms; About 10.2 ms.
- Ablations of the Square screen (record: `ZOD-NFR-005-profiler-investigation.md`, last section): with **nothing drawn in the canvas** the raster p99 is still **17.4 ms**; no single layer or page widget changes it; `isComplex` changes nothing; removing the top bar's backdrop blur changed nothing; Skia is worse; Impeller on OpenGLES is the default.
- The probe's own drive loop produced about 480 frames in 6 s (80 per second, a 60 Hz phone), so frames are produced faster than the display consumes them.

## 2. Hypotheses, in the order they are cheapest to test

| ID | Hypothesis | Experiment (all local, reverted) | What would confirm it |
|---|---|---|---|
| H1 | **The measurement inflates the raster time.** The test's `pump()` loop drives frames back to back, faster than the 60 Hz refresh; the raster thread never idles, and the GPU queue is saturated. A real finger scroll is paced by vsync. | Drive the same horizontal drag paced to the vsync: one pointer move per frame, awaiting the frame (`binding.endOfFrame` or a `Ticker`) instead of pumping as fast as possible. Run on the Square, Settings and About. | Raster p99 under 16 ms on the paced drag, with the same ordering between screens. |
| H2 | **A bare Flutter app on this phone and engine already has p99 above 16 ms.** | A bare `MaterialApp` with a `ListView` or horizontal scroller of plain boxes and text, the same drive, same window size. | p99 above 16 ms with nothing of Zodiann in it: the limit is not reachable on this device and configuration by any app code. |
| H3 | **A shell widget costs the extra.** The shell is the top bar (blur, already ruled out), the page background (gradient or shader), the bottom navigation or drawer, the theme's surfaces and shadows (`BoxShadow` becomes a blurred `saveLayer`-like draw on GLES), `Scaffold`, page transitions. | Ablate each in turn on the Settings screen drive (the screen without the Square): shadows removed, background gradient replaced by a flat colour, the navigation hidden, the top bar replaced by a plain box. Count `saveLayer`s per frame in the timeline as before (8 per frame measured). | One removal that moves the p99 by more than the run spread (about 3 ms). |
| H4 | **Engine configuration:** Impeller's OpenGLES backend on this GPU (the phone has no Vulkan path in use), the surface size (1079 × 2273 px), `FlutterView` blending, the display's refresh. | Try the Vulkan backend of Impeller (manifest flag `io.flutter.embedding.android.ImpellerBackend`) on the devicetest build only; try a lower render resolution only as a diagnostic (not a candidate fix: it changes quality). | Vulkan backend gives p99 under 16 ms on the same drive. |

H1 is run first. If it confirms, the criterion's *measurement method* is the problem, not the app. **A change of the measurement method is not a relaxation of the threshold, but it changes how the gate is measured, so it would be presented to the owner with the evidence (both methods, all screens) and applied only with the owner's approval.** If H1 is refuted and H2 confirms, the limit cannot be reached by app code on this device and the owner decides. H3 and H4 are only run if H1 and H2 leave room for a fix.

## 3. Method

- Device: only the dev/test package `com.zodiann.app.devicetest`, installed over itself (approved earlier for measurement builds; each run says so); never the production app, its data, or an emulator.
- Each experiment is a local edit or a temporary integration test (named `*_probe_test.dart`, `square_shell_*`), deleted or reverted afterwards; after each, `git status` and `git diff --stat packages apps/*/lib` are empty.
- Each variant runs three times, 6 s per run; the reported figures are the raster average, p99 and worst frame per run, with the run-to-run spread; a difference smaller than the spread is not reported as an effect. Logcat is captured to a file from the start.
- Records go to a new section of `docs/spikes/ZOD-NFR-005-profiler-investigation.md`.

## 4. Tasks

**Task 15: H1 and H2 (measurement method and floor).**
- [ ] Add the paced drive helper to a probe (not to the gate).
- [ ] Run Square 61×61 dates, Settings and About with the current drive and the paced drive, three runs each; run the bare app (H2) with both.
- [ ] Record the table; state which of H1 and H2 hold.

**Task 16: H3 and H4 (only if Task 15 leaves a gap to explain).**
- [ ] Shell ablations on the Settings drive; count `saveLayer`s per frame.
- [ ] The Vulkan backend run on the devicetest build.
- [ ] Record; list candidate fixes with their effect on the p99 and on the look.

**Task 17: the report.** A short table of every hypothesis (confirmed, refuted, not run) and what the owner decides: accept a changed measurement method (H1), accept the floor (H2, relaxing, the owner's alone), or approve a separate plan for a pixel-neutral shell fix (H3, H4).

## 5. What this plan does not do

It changes no product code, no threshold and no acceptance criterion, does not touch the Square's drawing code, and keeps the production package untouched. NFR-005 stays In Progress until every criterion passes.
