# ZOD-NFR-005 Plan: investigation of the app shell's raster floor

**Status: partly run, then closed.** Only the backend experiment (Vulkan) and the Square ablations were run; nothing is kept. Closed on 2026-12-16 by the product owner's acceptance of the NFR-005 results.

**Task:** ZOD-NFR-005 (spec NFR-P4), same branch. It is an investigation plan: no experiment keeps a change; any fix that comes out of it is a separate, reviewed plan that the owner must approve.

**Owner's decisions in force:** option (c): investigate the app shell (top bar, page structure, rendering-engine configuration); keep every experiment reversible; do not modify the Square's drawing code further; the 16 ms raster p99 limit stays; no criterion is relaxed; the UI/UX is preserved exactly.

## 1. Evidence so far

- The scroll's raster p99 is 20.3 to 26.6 ms in 18 of 18 runs (limit 16 ms). A plain Settings screen dragged the same way has p99 20.3 ms, worst frame 44.9 ms; About 10.2 ms.
- Ablations of the Square screen (record: `ZOD-NFR-005-profiler-investigation.md`, last section): with **nothing drawn in the canvas** the raster p99 is still **17.4 ms**; no single layer or page widget changes it; `isComplex` changes nothing; removing the top bar's backdrop blur changed nothing; Skia is worse; Impeller on OpenGLES is the default.
- The drive loop (`moveTo`, then `tester.pump()` on the live binding) waits for one real engine frame per iteration, so frames are paced by the display (the 484 timings counted in the ablation run covered the 6 s drag plus a 2 s settle: about 60 per second; an earlier draft of this plan misread that as 80 per second). What differs from a finger is the input: synthetic, one move per frame, no touch resampling, with the harness and the VM service running; and a frame's raster time can include waiting for a free buffer when the GPU is behind.

## 2. Hypotheses, in the order they are cheapest to test

| ID | Hypothesis | Experiment (all local, reverted) | What would confirm it |
|---|---|---|---|
| H0 | **Device conditions drift.** Temperature, battery, brightness and GPU clocks on this phone make consecutive runs correlated. | Alternate variants A B A B A B (never AAA BBB), cool down between variants, record battery level and temperature at each run. | A drift across runs larger than the differences between variants. |
| H1 | **The measurement path inflates the raster time:** synthetic input, harness overhead, buffer-queue back-pressure counted as raster. | Zero cost first: log the `FrameTiming` count, the loop's frames and the duration of each run, and state the real frame rate. Then drive the same screens with real input outside the harness (repeated `adb shell input swipe`, or a finger drag by the owner if they wish) on the same profile devicetest build and read the raster time from `dumpsys gfxinfo` (or the performance overlay). A vsync-paced variant of the drive is a secondary check only. | p99 under 16 ms with real input, or a gap between harness and real input larger than the spread. |
| H1b | **Build mode.** The gate and the probes run a profile build with the test harness. | One measurement of a plain Settings drag in a build without the harness (profile app without `integration_test`; a release build only if the devicetest id supports it, else say why not). | The floor is lower without the harness. |
| H2 | **A bare Flutter app on this phone already has p99 above 16 ms.** | A bare `MaterialApp` with a scroller of plain boxes and text, with the same axis, viewport and overdraw as each screen it is compared with; Settings and About are vertical lists and the Square gate drags horizontally, so the comparison is per axis and the plan records which axis each screen was dragged on. | p99 above 16 ms with nothing of Zodiann in it. About (10.2 ms) already shows that some screens pass, so the conclusion "unreachable" is drawn only for a bare app that matches the Square's axis and viewport. |
| H4 | **Engine configuration:** Impeller's backend on this GPU. | First read the logcat line that reports the active backend (the claim that this phone has no Vulkan path is not verified). Then, in `apps/astro_mobile/android/app/src/profile/AndroidManifest.xml` only, add `<meta-data android:name="io.flutter.embedding.android.ImpellerBackend" android:value="vulkan"/>` inside `<application>`, build the profile devicetest APK, confirm the active backend in logcat, and revert the file. If the log still shows OpenGLES, record "not available on this device". The devicetest id is a Gradle property (`-PzodiannDeviceTest=true`) on the debug and profile variants, not a separate manifest, so the edit also affects any other profile build until reverted. A lower render resolution is a diagnostic only, not a candidate (it changes quality). | The Vulkan backend gives p99 under 16 ms on the same drive. |
| H3 | **A shell widget costs the extra:** the page background (gradient or shader), the navigation or drawer, the theme's surfaces and shadows (`BoxShadow` is a blurred draw on GLES), `Scaffold`, page transitions. The top bar's blur is already ruled out. | Ablate each in turn in the app shell (`apps/*/lib`, and `packages/shared_ui`; **never the Square's drawing code**) on the Settings drive, count `saveLayer`s per frame (8 per frame, spike record), and re-measure any variant that moves Settings on the Square screen too before saying anything about the Square. | One removal that moves the p99 by more than the spread. |

Order: H0 as method throughout, H1, H1b, H2, then H4 (one line) and H3 only if the log shows Vulkan is usable or H1 and H2 leave a gap.

If H1 confirms, the criterion's *measurement method* is the problem, not the app. **A change of the measurement method is not a relaxation of the threshold, but it changes how the gate is measured, so it would be presented to the owner with the evidence (both methods, all screens) and applied only with the owner's approval. `square_render_performance_test.dart` is not edited in this investigation.** If H1 is refuted and H2 confirms, the limit cannot be reached by app code on this device and the owner decides. H3 and H4 follow the order above.

## 3. Method

- Device: only the dev/test package `com.zodiann.app.devicetest`, installed over itself (approved earlier for measurement builds; each run says so); never the production app, its data, or an emulator.
- Each experiment is a local edit or a temporary integration test (named `*_probe_test.dart`, `square_shell_*`), deleted or reverted afterwards; after each, `git status --short` shows no change to `packages/` or `apps/*/lib`, and no stray probe file.
- Probes use the gate's drive, with its 4 s warm-up and its 10 s runs (a p99 over 6 s is not comparable with one over 10 s). Each variant runs three times, alternated with the others; the reported figures are the raster average, p99 and worst frame per run. The spread of a variant is its minimum to maximum over its runs (the 18 gate runs span 6.3 ms, so differences under the measured spread are not reported as an effect). Logcat is captured to a file from the start.
- Records go to a new section of `docs/spikes/ZOD-NFR-005-profiler-investigation.md`.

## 4. Tasks

**Task 15: H1 and H2 (measurement method and floor).**
- [ ] Log frame counts and real frame rate; add a real-input drive (`adb shell input swipe` loop) outside the harness, and the paced variant, to probes (not to the gate).
- [ ] Run Square 61×61 dates, Settings and About with the gate's drive and with real input, three alternated runs each; H1b; the bare app (H2) per axis.
- [ ] Record the table; state which of H1, H1b and H2 hold.

**Task 16: H3 and H4 (only if Task 15 leaves a gap to explain).**
- [ ] Shell ablations on the Settings drive; count `saveLayer`s per frame.
- [ ] The backend check and, if usable, the Vulkan run (edit of the profile manifest, reverted).
- [ ] Record; list candidate fixes with their effect on the p99 and on the look.

**Task 17: the report.** A short table of every hypothesis (confirmed, refuted, not run) and what the owner decides: accept a changed measurement method (H1), accept the floor (H2, relaxing, the owner's alone), approve a separate plan for a pixel-neutral shell fix (H3, H4), or, if every hypothesis is refuted and no fix is found, whether to keep NFR-005 In Progress as a standing gap or to open a separate task for the app-wide baseline.

## 5. What this plan does not do

It changes no product code, no threshold and no acceptance criterion, does not touch the Square's drawing code, and keeps the production package untouched. NFR-005 stays In Progress until every criterion passes.
