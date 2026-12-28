# ZOD-XLS-009 Frame-impact isolation test: Test Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native) to carry out the tasks below, only after the owner approves this plan and, for every device step, the device run itself. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A reproducible Galaxy A51 test, with its measurement procedure, controls, sample size, metrics and decision rules fixed before any new result is collected, that can tell an export-related UI or raster frame effect apart from the phone's normal idle variability, so criterion 2 of ZOD-XLS-009 can be judged on evidence that discriminates.

**Architecture:** One in-memory recording of every frame of a launch (build time, raster time, vsync start) while a constant animation runs, printed only after the last block. Within it, blocks of three equal-length windows (one with a single export, two idle) in a seeded, balanced random order. The idle-versus-idle contrast in the same blocks is the noise yardstick (A/A); a separate injected-load run proves the test can see an effect of a stated size. The analysis is a pure Dart module with host tests; the on-phone harness only records.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM, `.fvm/flutter_sdk/bin/flutter` called by path); `integration_test` in `apps/astro_mobile`; `adb logcat` capture; `buildExportBytes` from `packages/shared_export_xlsx` (unchanged).

**Spec:** `assets/zodiann-specification.md` EX-5; task file `docs/development/excel-export/ZOD-XLS-009-meet-the-export-performance-budget-3s-at-61-61-non-blocking.md` (criterion 2, "no dropped frames"); ZOD-NFR-002's frame rule as quoted in the main plan's D5; evidence in `docs/spikes/ZOD-XLS-009-evidence/`.

**Status of this document:** a test plan, **left open and not pursued**: criterion 2 was closed by an owner-approved exception (`docs/spikes/ZOD-XLS-009-export-performance.md`, "Closure of criterion 2"), so no further frame-isolation testing is planned. It is kept as historical evidence. Only the pilot recorder and its host tests are built, and two pilots have been run (instrument validity only; no performance metric was computed). Pilot 2 captured every record intact but two of its technical checks failed (`docs/spikes/ZOD-XLS-009-frame-study/pilot2/README.md`). The analysis module, the controls and the confirmatory run are not built or run, and the owner's decisions D-A to D-F stay unresolved. It changes no production code, no assertion and no threshold, does not alter D5 or the amendment, and does not close criterion 2.

## Historical decisions (kept as they stand)

Not reopened or edited by this plan; the main plan `docs/plans/ZOD-XLS-009-export-performance-budget.md` remains their record.

- **D5, as approved:** per export window, build and raster thread each p99 at most 16 ms and worst at most 32 ms; worst gap between frames at most max(33.4 ms, the paired idle window's worst gap) and no more gaps over 33.4 ms than the paired idle window. Result: both parts held in 9 of 24 pairs; recorded as not demonstrated.
- **The amendment:** the build (UI) thread meets the NFR-002 rule in every export window (passed, 24 of 24); the raster thread and the frame gaps are "no worse than the idle windows across all pairs" (not demonstrated; no numeric meaning was ever set). An amendment, not an accepted exception.
- **(Historical, as written when the plan was made; criterion 2 was later closed by an owner-approved exception, see the status line above.) Criterion 2 stays In Progress.** No outcome of this study marks it passed, failed or excepted by itself. This study does not retire or change D5; the per-window D5 figures are recomputed on the new windows and **reported, labelled "not a gate"**. Only the owner can change D5's standing, in a separate recorded decision.

## Why the existing evidence cannot decide (measured, from `results/pairs.json`; 24 real-export pairs)

| weakness | evidence |
|---|---|
| Too noisy to resolve a small effect | Idle raster p99 per window: mean 15.9 ms, sd 4.6 ms. Paired export-minus-idle difference +1.35 ms, sd 5.95, standard error 1.22 at n = 24, so the 95% interval is about ±2.4 ms; the raster worst-frame difference has sd 22 ms. |
| The baseline itself sits at the limit | 11 of 24 idle windows fail the raster p99 limit; an absolute gate cannot attribute a miss to the export. This also lowers the chance of a "no regression" verdict at a tight margin (D-B). |
| Window start late in 18 of 24 pairs | Only L6 used the corrected start (`lastFrameMicros - 20000`). |
| Fixed order | The export window always came first, so order, heat and garbage-collection state are confounded with the condition. |
| No noise yardstick | No idle-versus-idle comparison existed, so "no worse than idle" had nothing to be measured against. |
| No proof of sensitivity | Nothing shows the test would see a regression of a known size. |
| Few frames per summary | A window of about 175 frames makes a "p99" the second-worst frame; the summaries discarded the frames. |
| Unlike real use | A window held three back-to-back exports (about 2.6 s of export in 3 s); one export lasts about 0.8 s. The animation was stopped and restarted per window, and a log print per window ran in the measured period. |
| Hand-made verdicts | The test printed figures; the verdict came from throwaway scripts saved afterwards. |

## Methodology (fixed before any new data)

### Instrument

- **Frame record.** Every `FrameTiming` of a launch is kept **in memory** with its frame number, `vsyncStart`, build duration, raster duration and raster-finish time (five fields). The animation (the solid rotating box of the existing test) runs without a break from warm-up to the end of the launch. **Nothing is printed while blocks run**: after the last block the animation stops and the totals are taken first and then the records are printed in lines of at most 25 records and 900 characters (the phone's print path cuts a line at **1,023 characters**, measured in the first pilot, not at logcat's 4 KB), each with its chunk number, record count and checksum, and a closing line with the totals taken before printing, so printing adds no work inside any window and a lost line is detectable.
- **Window rule (one rule for all conditions).** A window starts at the call (`t0`, the engine clock from the persistent frame callback, as in the existing test) and keeps every frame whose `vsyncStart` lies in `[t0 - 20,000 µs, t0 + W]` (`leadUs = 20000`, one 60 Hz frame plus margin, the value the corrected L6 start used). The same code, `W` and margin apply to an export, an idle and an injected-load window; the single export call is the only difference, so a residual boundary error is the same for every condition and cancels in every contrast. **A window is valid only if at least one kept frame has `vsyncStart` in `[t0 - 20,000 µs, t0]`** (the frame before the call is present); otherwise its whole block is invalid.
- **Window length `W` = 2.0 s.** The slowest export measured was 1,010 ms (cold); 2.0 s covers it plus about a second of aftermath. The pilot checks every export finishes within `W - 0.5 s`; otherwise `W` is raised and the pilot repeated.
- **One export per window**, 61×61, date-and-time mode, bytes written to the temporary directory and deleted inside the window.

### Design

- **Block = three windows** (`E`, and two idle windows named by time: `I_early` and `I_late`, the earlier and the later idle window of the block) in a seeded random order, with a gap of plain animation between windows (start value 1.5 s, a parameter checked by V4). Because the idle windows are named by time, a block has only **three** distinct orders, `E,I,I`, `I,E,I` and `I,I,E`; they are cycled in a seeded shuffle so each occurs equally often. A block lasts about 10.5 s.
- **Launches.** A launch is **1 cold block plus 3m analysed blocks** (so the three orders occur equally often within it); at most 36 analysed blocks plus the cold block (37 blocks, about 6.5 minutes; a design parameter that keeps heat and logging in the range the pilot checks); at least 3 launches; the number of launches grows with `N`. `N` always counts analysed (non-cold) blocks. A launch that is invalid is rerun and the owner told, never dropped, so `N` is not reduced silently.
- **Controls.**
  - **Noise control (A/A):** `I_early` against `I_late`, in the same blocks. It measures run-to-run idle variability and any drift or position bias (it is labelled by time, so it can show them).
  - **Sensitivity control (S):** a separate run with the same number and structure of blocks as the confirmatory run, where `E` is replaced by an injected-load window, analyzed by the same code (V2).
  - **Device state, recorded not changed:** battery temperature, thermal status, charging state, brightness, refresh rate and foreground package before and after every launch (`adb shell dumpsys` output saved verbatim); the same installed side-by-side build throughout; continuous `adb logcat -s flutter` to a file (never `-d`). The phone rests between launches (the length is recorded). Nothing on the phone is changed except installing the test build; `com.zodiann.app` is never touched.
- **Exclusions.** A window with a lost log line, a wrong frame count or no frame before the call invalidates its **whole block** (all three windows); the block is listed. Nothing else is excluded: no outlier removal, no dropping of blocks for how they look. If more than 10% of blocks of a launch are invalid (a design parameter) the launch is declared invalid and rerun with the owner told; invalid blocks never silently reduce `N`.
- **Cold blocks.** The first block of a launch is reported as its own row and is **not** in the primary analysis (n = one per launch cannot support inference, and its heavy tail would dominate the rare-event metrics); decision D-F lets the owner change this.

### Metrics

The block is the unit. Each metric is computed **per window, then per block**, never pooled across frames.

| ID | per-window metric | note |
|---|---|---|
| R16 | share of the window's frames with raster time over 16 ms | the corresponding pooled rate of NFR-002's "p99 at most 16 ms" (which is at most 1% of frames over 16 ms); not identical to the per-window p99 of the historical gate |
| R32 | count of frames with raster time over 32 ms | NFR-002's worst-frame limit as a count |
| G33 | count of intervals over 33.4 ms | the approved cap as a count per window (all windows have equal length) |
| U16, U32 | the same share and count for the build (UI) thread | the amended UI clause; secondary |

R16, R32 and G33 are the primary metrics. Reported, not decision metrics: the per-window p99 and worst frame of both threads and the per-window worst gap and D5's two parts on the new windows (continuity with the 24 historical pairs, **not a gate**); a severity figure, missed vsyncs per window = Σ over intervals of (round(interval / 16.67 ms) − 1), because counts treat a 34 ms gap and a 500 ms freeze alike; and the **absolute** pooled R16 and U16 of the `E` windows against NFR-002's 1% level (NFR-002's level is absolute and not an allowance on top of idle). Note on dilution: at W = 2.0 s the export fills about 40% of the window, so a per-window share is diluted about 2.5-fold; margins are in per-window units.

### Estimation and decision rule

- **Contrast.** Per valid non-cold block: `d_E(m) = m(E) − mean(m(I_early), m(I_late))` and `d_AA(m) = m(I_early) − m(I_late)`. Intervals for all three primary metrics use a **moving-block bootstrap** over the consecutive analysed blocks of each launch (block length 3 blocks; resampling never crosses a launch boundary; the resampled series are concatenated per launch with the same total `n`; 10,000 resamples; fixed seed). For the zero-inflated count metrics R32 and G33 a **sign-flip permutation test** is used only for V1 (the A/A contrast, where exchangeability of `I_early` and `I_late` justifies it); it is not used for `d_E`, whose distribution is not symmetric about a shift. The lag-1 autocorrelation of `d_AA` is reported. The interval **conditions on the launches measured**; per-launch `d_E` and a heterogeneity check are reported; generalisation to other launches is not claimed.
- **Levels.** *No regression beyond the margin* needs `U <= δ_m` for **every** primary metric from a two-sided 95% interval (a one-sided 97.5% test; an intersection, so no further correction). *Regression beyond the margin* is claimed per metric from a two-sided 98.3% interval (0.05/3, because it is a union over three metrics): `L > δ_m`.
- **V1, no position bias or drift:** the `d_AA` interval of each primary metric (at 98.3%) contains 0, **and** the `d_AA` mean is reported with its interval. If not, the study is invalid and the cause is fixed first.
- **V2, sensitive:** two sensitivity runs at the same `N` and structure as the confirmatory run, one with an injection calibrated to an achieved effect of at least `δ_m` and one to at least 2·`δ_m`, for each primary metric. V2 holds when the achieved effect of each injection, measured in the run itself, is at least its target **and** the interval of the injected run has `L > 0` at the 98.3% level (first run) and the verdict function returns "regression beyond the margin" (second run). A raster injection cannot be set exactly, so the achieved size is what counts, not the intended one. If V2 fails the sensitivity run is repeated once with the owner told; if it fails again the study status is `not_sensitive` and it cannot support "no regression".
- **V3, precise:** at the final `N`, the 95% half-width of both the export interval and the `d_AA` interval of each primary metric is at most `δ_m / 2`. The sizing rule below uses the i.i.d. formula and ignores autocorrelation, so V3 can still fail; then the status is `not_precise`, the margin stays unchanged, and the owner decides whether to extend the study up to the cap. A metric that cannot be sized (too few events) has the verdict `inconclusive`.
- **V4, no carry-over:** the difference of the mean `d_AA` of the blocks of order `E, I, I` and the mean `d_AA` of the blocks of order `I, E, I` (a carry-over of size `c` gives `+c` and `−c`, so the difference is `2c`; the order `I, I, E` has no post-export idle window), with a per-group moving-block bootstrap interval at 98.3%. If it excludes 0 the gap is lengthened (a pilot-checked parameter) and the pilot repeated; the idle window after `E` is not dropped from the idle mean after the fact.
- **V5, no thermal drift:** the slope of the A/A contrast `d_AA` on block index within a launch, for each primary metric at 98.3%; a trend whose interval excludes 0 invalidates that launch (rerun, owner told).
- **V6, unreported frames are counted, never discarded or estimated; it is a validity condition for the raster and build verdicts.** A frame the engine began but never reported to `FrameTiming` shows as a gap in `frameNumber`. The first pilot found 52 of 12,276 (0.4%). In the 36 gaps visible in uncut lines (44 of the 52 frames; the other 8 were not examined) one frame callback lay between the reported neighbours: for the 29 single-frame gaps that is one callback per skipped slot; the 7 multi-frame gaps had one callback for two or three slots, and display cadence was not observed at all. The cause is not established. One hypothesis, not a finding, is a built frame dropped while the raster thread was behind (the frame before a gap had a raster time over 16 ms in 13 of 36 cases, against 16.6% of all frames). **The count per window** (from `frameNumber` gaps, each gap attributed to the window containing the reported frame that follows it) is reported for `E`, `I_early` and `I_late` with the same moving-block bootstrap and the 98.3% level used to claim a regression (a level chosen here for consistency; the owner may revise it). Windows with unreported frames stay in the analysis (excluding them would remove the frames most likely to be jank). **Which series each metric uses:** R16, R32, U16, U32 are computed on the reported frames only and cannot see an unreported frame; G33 and the missed-vsync severity use the series the window rule defines (`FrameTiming` `vsyncStart` intervals), and the cap is unchanged. Limitation, recorded: a single unreported frame makes an interval of 33.3 to 33.4 ms, which sits on the 33.4 ms cap, so whether G33 counts it depends on a few microseconds, and the callback series, which keeps a 16.7 ms rhythm there, does not show it. Changing the series that G33 uses would be an owner pre-registration decision, not something to settle from pilot data. **Effect on verdicts:** if the unreported count differs between `E` and idle (interval excludes 0), the verdicts for R16, R32, U16 and U32 are withheld ("inconclusive: unreported frames differ"), and if the cause stays unestablished that is recorded as the limitation.
- **Study verdict** (given V1 to V5, and V6 not withholding): per metric *no regression beyond the margin*, *regression beyond the margin* or *inconclusive* (otherwise); a clear effect inside the margin (`L > 0`, `U <= δ_m`) is reported as such. If any of V1 to V5 fails, the verdict is "test not valid / not sensitive / not precise / carry-over / drift", never a pass. A margin is **never re-estimated from confirmatory data**, and the same raw logs are never re-analysed under a different margin. The additive line checksum is order-insensitive (swapped records or fields inside a line pass it); that is accepted because the real threat is truncation, which it detects at every cut position, and reordered records are caught by the strictly increasing `frameNumber` and `vsyncStart` checks.

### Margin `δ_m` (decision D-A, owner; no recommendation)

The approved documents give no number for "no worse than idle". The plan does not choose one, and does not claim any option is derived from the spec. NFR-002's 1% level is an absolute level for a whole window, not an allowance on top of idle. The owner chooses, before any pilot data is collected, one of:

- **(a) Absolute level plus an owner increment:** the `E` windows' pooled absolute R16 (and U16) is reported against 1%, and `δ_m` is an increment named by the owner for each primary metric.
- **(b) A noise quantity, with the multiple named by the owner:** `δ_m = k × σ_idle(m)`, where `σ_idle(m)` is the sd of the single-window metric around its block, estimated as the sd of `(I_early − I_late) / √2` over the **18 analysed pilot blocks** (fixed set, never re-estimated), and `k` is the owner's (one `k` or one per metric, as the owner states). It carries the wide uncertainty of 18 blocks. For a count metric with no events in the pilot `σ_idle` is 0, so the owner names a **fallback `δ` for that metric before the pilot**.
- **(c) δ = 0:** "no worse" taken literally; a "no regression" verdict is then unattainable by finite data and the study can only show a regression or stay inconclusive.

Which gives the most information: (a) and (b) can be reported side by side from the same data; this is a statement about information, not a recommendation.

### Sample size

- **Minimum (design parameter):** 3 launches × 18 analysed blocks = 54 analysed blocks, plus 3 cold blocks, about 10 minutes of recording.
- **Final `N` from the pilot:** the smallest `N` with `1.96 × sd_pilot(d_E(m)) / sqrt(N) <= δ_m / 2` and the same for `d_AA`, for every primary metric whose pilot has at least 20 events in total (for rare count metrics with fewer, the study states that the margin is unresolvable at the cap and says so instead of sizing it), rounded up to a multiple of 3 × the number of launches, capped at **288 analysed blocks** (8 launches of 36 analysed blocks plus the cold block, about 52 minutes of recording). If the cap is not enough the study is declared unable to resolve `δ_m`, the owner is told, and neither the cap nor `δ_m` is changed silently.
- **Pilot:** one launch of 1 cold block plus 18 analysed blocks, plus the sensitivity calibration. Pilot data sizes `N`, calibrates the injected load and shows feasibility; it is **not** pooled into the confirmatory result, and it is reported.
- Design parameters chosen for cost and convention, **not derived**, stated here so they cannot move after results: `W` = 2.0 s, the 1.5 s gap, `leadUs` = 20,000 (the value the corrected L6 start used), the minimum of 54 analysed blocks, the cap of 288, 36 analysed blocks per launch, the 10% invalid-block share, the moving-block length of 3, the 95% and 98.3% levels, 10,000 resamples (500 in the host coverage test, for speed), the half-width rule `δ_m / 2`, the 20-event rule, the 50 ms stall and the 2·`δ_m` injection, the coverage threshold of 930 of 1,000 (about 2.9 standard deviations below the nominal 950, a false failure about 0.2% of the time), and the seeds.

### Sensitivity injections (Controls S)

One injection per target: **UI thread**, busy stalls on the UI isolate of 50 ms each (more than the 33.4 ms cap) at pre-stated points of the window, the number of stalls per window set from the pilot calibration to reach the target count of `δ_G33` (and `2·δ_G33`), targets G33 and U32; **raster thread**, extra paint work (an added layer cost) calibrated in the pilot to raise R16 by `δ_R16` (and `2·δ_R16`) and to push frames over 32 ms for R32. A single raster load cannot meet three margins exactly; each target is calibrated and checked separately, and the achieved effect of every injection is recorded. The calibration and the points of the window are in the protocol before the first confirmatory launch.

### Pre-registration

**Two commits.** Before the pilot: the margin option and its inputs (the increments for (a), or `k` and the fallback `δ` for (b)), the seed, the metrics, the decision rule, and the analysis module with its tests, with the commit hash written in the protocol. After the pilot and before the first confirmatory launch: the numeric `δ_m`, `N`, the launch layout and the injection calibration, again with the hash. The analysis runs unchanged on the confirmatory data; any later change is a new commit that says what changed and why and affects only data collected after it.

### Failure paths of the pilot

- **V1 fails in the pilot:** stop, report the bias, fix the schedule or the window rule (a new plan revision), repeat the pilot.
- **The cap (288 analysed blocks) is insufficient for a metric:** report which metrics and by how much; the owner decides (a wider margin, a different workload, or stopping); nothing proceeds on its own.
- **An injection is not detected at `δ_m`:** the test cannot support a "no regression" verdict for that metric; report it and let the owner decide.

## What each outcome means (it never closes criterion 2 by itself)

| study outcome | recorded status of criterion 2 |
|---|---|
| V1 to V5 hold and every primary metric is "no regression beyond the margin" | Evidence that the raster-and-gaps clause of the amendment is met under the operationalization **if the owner approves D-D**. The owner decides whether that closes criterion 2 and what it means for D5 as approved. |
| any primary metric "regression beyond the margin" | The clause is not met; the export has a measured raster or gap cost. The owner decides: fix the export, or accept an exception on the recorded figures. |
| inconclusive, or any of V1 to V5 failed | Not demonstrated, as now. The record states which check failed. |

The UI-thread result (U16, U32 and the absolute figures) is reported in every case; the UI thread is already known to be slower with the export.

## Decisions for the owner before implementation

- **D-A:** the margin (above), including `k` (one or per metric) and the fallback `δ` for a count metric with no pilot events under (b), or the increments under (a); no recommendation.
- **D-B:** the workload. The existing rotating box keeps continuity with the 24 pairs and keeps the export the only difference, but its idle raster tail is already near the limit (lowering the chance of "no regression" at a tight margin) and it is not a real screen. A lighter or more realistic proxy would be less noisy but breaks continuity. The plan assumes the existing box unless the owner says otherwise; the real status UI is checked in ZOD-XLS-010.
- **D-C:** permission for each device step (pilot, sensitivity, confirmatory) and for the `adb` commands that only read device state. Only the side-by-side `com.zodiann.app.devicetest` is used; `com.zodiann.app` is never installed over, removed or modified.
- **D-D:** how the study maps to the criterion: whether "no worse than idle across all pairs" is taken to mean "no regression beyond `δ_m` on R16, R32 and G33 in the pooled valid blocks"; D5 is unchanged and kept as reported figures unless the owner decides otherwise in a separate decision. Until D-D is settled the study cannot close criterion 2.
- **D-E:** one device. A second device and iOS are not covered.
- **D-F:** the cold blocks: excluded from the primary analysis and reported separately (as written), or included.

## File structure (when approved)

| file | responsibility |
|---|---|
| `apps/astro_mobile/integration_test/support/frame_study_analysis.dart` (new) | pure Dart: window extraction, metrics, intervals, V1 to V5, verdict |
| `apps/astro_mobile/integration_test/support/frame_study_schedule.dart` (new) | pure Dart: the seeded, balanced block order and the window plan |
| `apps/astro_mobile/integration_test/support/frame_study_log.dart` (new) | pure Dart: the log line encoding, the 900-character guard, per-line checksum and the reconciliation of lines against the closing totals |
| `apps/astro_mobile/test/frame_study/frame_study_analysis_test.dart`, `frame_study_schedule_test.dart`, `frame_study_log_test.dart` (new) | host tests of the three modules, run with `flutter test` |
| `apps/astro_mobile/integration_test/export_frame_study_test.dart` (new) | the on-phone recorder; no verdict in the phone test |
| `apps/astro_mobile/tool/xls009_frame_study.dart` (new) | reads the logcat files, runs the analysis, writes the report |
| `docs/spikes/ZOD-XLS-009-frame-study/` (new) | protocol with commit hash and seed, device-state records, raw logs, results, report |
| `apps/astro_mobile/integration_test/export_budget_test.dart` | not changed |

## Tasks (only the pilot recorder of Task 2 is built; the rest is not started and not pursued)

### Task 1: The analysis and schedule modules, host tests first

**Interfaces (Produces):**
- `FrameRecord({required int seq, required int vsyncUs, required int buildUs, required int rasterUs})`.
- `WindowMetrics({required int frames, required double r16, required int r32, required int g33, required double u16, required int u32, required double worstGapMs, required int missedVsyncs, required double rasterP99, required double rasterWorst, required double buildP99, required double buildWorst})`.
- `List<FrameRecord> windowFrames(List<FrameRecord> all, {required int t0Us, required int windowUs, int leadUs = 20000})`; `bool hasLeadFrame(List<FrameRecord> w, int t0Us, {int leadUs = 20000})`; `WindowMetrics windowMetrics(List<FrameRecord> frames)`.
- `BlockResult({required int launch, required int block, required bool cold, required bool valid, required List<Cond> order, required WindowMetrics e, required WindowMetrics iEarly, required WindowMetrics iLate})` (an injected-load window of a sensitivity run is stored in `e`; `order` is the block's order of the three windows, needed by V4).
- `Interval({required double lo, required double hi, required double mean, required int n})`; `Interval movingBlockBootstrap(List<List<double>> perLaunchDiffsInTimeOrder, {int blockLen = 3, int resamples = 10000, required int seed, double level = 0.95})`; `bool signFlipContainsZero(List<double> diffs, {required int seed, double level = 0.983, int resamples = 10000})` (V1 on counts only).
- `Margins({required double r16, required double r32, required double g33})`; `StudyVerdict judge(List<BlockResult> confirmatory, List<BlockResult> sensitivityAtDelta, List<BlockResult> sensitivityAt2Delta, Margins margins, {required int seed})` (launch segmentation is read from `BlockResult.launch` and `block`)` returning per-metric `no_regression`, `regression` or `inconclusive` plus a study status in `valid`, `invalid_position_bias`, `not_sensitive`, `not_precise`, `carry_over`, `drift`.
- Schedule: `blockOrders({required int blocks, required int seed})` returning, for each block, the `Slot` (`export` or `idle`) of its three windows in time order (the three orders, equal counts for a multiple of three; any other count is refused).

- [ ] **Step 1: write the failing tests.** `windowFrames keeps the frame before t0 so a freeze at the call is an interval`; `the same window rule gives the same frame count for an export window and an idle window of equal length`; `hasLeadFrame is false when the only frame before t0 is more than 20 ms earlier`; `R16 on a constructed 100-frame window equals the share over 16 ms`; `movingBlockBootstrap is identical for the same seed and differs for another`; `signFlipContainsZero is true for all-zero differences and false for a constant shift`; `coverage: for two draws of a zero-inflated generator with positive autocorrelation the A/A interval contains 0 in at least 930 of 1000 seeded repetitions` (the moving-block bootstrap with 500 resamples, and the sign-flip test); `a synthetic shift of exactly delta is judged regression only when the lower bound exceeds delta`; `judge never returns no_regression when a sensitivity run is not detected or its achieved effect is below its target`; `judge never returns no_regression when the A/A interval excludes 0`; `judge returns not_precise when a half-width exceeds delta / 2`; `judge returns carry_over for a synthetic post-export idle inflation in the E,I,I blocks only`; `judge returns drift for a synthetic trend over block index`; `a block with a missing frame is invalid as a whole and listed`; `blockOrders gives every order equally often and the same schedule for the same seed`.
- [ ] **Step 2: run them and see them fail** (`.fvm/flutter_sdk/bin/flutter test test/frame_study/<file>` from `apps/astro_mobile`, one file at a time; `dart test` is not used because `test` is not a dev dependency there). Expected: all fail, the functions do not exist.
- [ ] **Step 3: implement both modules** to the signatures above.
- [ ] **Step 4: run them again, then `flutter analyze` and `dart format --set-exit-if-changed`.** Expected: all pass; no issues.
- [ ] **Step 5: commit.**

### Task 2: The on-phone recorder (no verdict in it)

**Interfaces:** consumes `buildExportBytes` (unchanged) and Task 1's `blockOrders` and constants; produces the log lines of the protocol (`XLS009S frames <chunk> <n> <records> #<checksum>` and `XLS009S ftimes ...`, produced by `support/frame_study_log.dart` with a count and checksum per line; `XLS009S window ...` and `XLS009S end <totals taken before printing>` with no checksum; every printed line is refused past 900 characters), printed after the last block.

- [ ] **Step 1:** the recorder compiles under `flutter analyze`; a host-level check that it imports only `support/` modules for scheduling.
- [ ] **Step 2:** implement: the continuous animation, in-memory `addTimingsCallback` capture, the persistent-frame-callback marker, the `E`, idle and injected-load windows, the post-run print in chunks, and `--dart-define` flags `XLS009S_BLOCKS`, `XLS009S_SEED`, `XLS009S_MODE=pilot|study|sensitivity`.
- [ ] **Step 3:** build for the phone (`flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_frame_study_test.dart`). Expected: APK builds; `aapt dump badging` shows `com.zodiann.app.devicetest`; `export_budget_test.dart` byte-identical.
- [ ] **Step 4: commit.**

### Task 3: Pilot (after the owner's D-A to D-D and the device approval)

- [ ] **Step 1:** commit the first pre-registration (the margin option and its inputs, the seed, the metrics, the rule, the analysis) and write its commit hash into the protocol, before the first launch.
- [ ] **Step 2:** install the side-by-side APK, record device state, run one launch (1 cold block plus 18 analysed blocks), then the sensitivity calibration.
- [ ] **Step 3:** run the analysis. Expected: lead check passes in every window; logcat complete; V1 holds on the pilot A/A; V4 null; injections reach their targets; `N` at most 288. Otherwise follow "Failure paths of the pilot".
- [ ] **Step 4:** commit the second pre-registration (the numeric `δ_m`, `N`, the launch layout, the injection calibration) with its hash, before any confirmatory launch.

### Task 4: Confirmatory run (after the owner's go following the pilot)

- [ ] **Step 1:** the launches (1 cold block plus 3m analysed blocks each, at most 36 analysed, at least 3 launches) with the final `N`, the sensitivity run, device state before and after each launch.
- [ ] **Step 2:** run the unchanged analysis; save raw logs, per-window and per-block results, intervals and verdict.

### Task 5: Records

- [ ] **Step 1:** the report in `docs/spikes/ZOD-XLS-009-frame-study/`; update the spike, the main plan's notes, the task file and `PROGRESS.md` with the outcome as the outcome table states; criterion 2 is ticked only on the owner's decision.
- [ ] **Step 2:** independent review of the records.

## Review Focus

1. A boundary error that differs between conditions (the export call shifting `t0`): one mechanical rule; Task 1 pins the lead frame and equal counts.
2. Frames lost in `logcat`: in-memory capture, chunked print after the run, completeness check, whole-block invalidation.
3. A drifting phone (heat, background work): balanced random order, V1 (A/A labelled by time), V5.
4. Carry-over of the export into the next window: V4.
5. A test that cannot see an effect: V2 with injections sized to the margin.
6. The decision rule drifting after the data is seen: pre-registered rule, margin, seed and analysis; no re-estimation.

## Not verified (stated before any run)

- That the engine-clock markers and `FrameTiming` stay aligned across a launch of about 7 minutes (the existing test showed alignment over windows of about 3 s; the pilot's lead check measures it).
- That `logcat` keeps every line of a post-run print of about 25,000 frame records per launch (a full launch of about 25,000 frames gives about 1,250 frame lines and 1,000 clock lines, about 1.8 MB; a pilot-sized launch about 1,150 lines, 0.9 MB; both above the default 256 KB logcat ring buffer): the mitigations are the continuous capture to a file, the paced printing, the per-line checksum and the line-count check; the second pilot tests it.
- That the A51 noise allows `δ_m` to be resolved within 288 analysed blocks, and that the rare count metrics R32 and G33 have enough events to be sized at all.
- That a raster injection can be calibrated to a stated size on this phone.
- That the rotating box is representative of the screen the user exports from.
- That the lag-1 autocorrelation of blocks is small enough for a 3-block moving bootstrap, and the coverage of the count-metric intervals under positive autocorrelation (the host test checks a generator, not the phone).
- Anything about a second device or iOS.
- Whether the margin option the owner picks matches what the owner meant by "no worse than idle".

## Execution method

Sequential and native (no independent tasks). The plan review before approval and the independent whole-branch review after implementation are separate gates.

## Plan review

### Round 1 (independent `plan-reviewer`, comprehensive)

Verdict: **revise**. The reviewer re-derived the historical figures (idle raster p99 mean 15.9 and sd 4.6; paired difference mean 1.35, sd 5.95, standard error 1.22, ±2.38; 11 of 24 idle windows over 16 ms; 18 of 24 late starts; 9 of 24 both D5 parts) and confirmed them, and confirmed that D5 and the amendment are preserved unaltered, that `export_budget_test.dart` is left untouched, and that the device rules are respected.

| ID | severity | finding | disposition |
|---|---|---|---|
| C1 | Critical | the noise-anchored margin used the confidence interval of the A/A mean, which shrinks with 1/√n; with V3 it made the sample-size rule circular | applied: option (b) now uses the sd of idle windows around their block, from a fixed set of 20 pilot A/A blocks, with the multiple `k` named by the owner; never re-estimated |
| C2 | Critical | the "spec-anchored 1 pp" margin was an invented increment presented as spec-derived, and "recommended" | applied: removed; NFR-002's 1% level is reported as an absolute figure only; options (a) to (c) with no recommendation |
| I1 | Important | multiplicity and one-sided logic unstated | applied: levels stated (95% two-sided = one-sided 97.5% for "no regression", an intersection; 98.3% for "regression", a union) |
| I2 | Important | V1 passes trivially when data are noisy; I1/I2 labelling undefined | applied: `I_early`/`I_late` by time; V1 plus A/A precision in V3; V5 drift check |
| I3 | Important | carry-over from the export into the next window is not removed by order balancing | applied: V4 and the gap as a pilot-checked parameter |
| I4 | Important | R32 and G33 are zero-inflated; percentile bootstrap and sd/√N are wrong for them | applied: count metrics with an exact sign-flip interval; coverage property test of 1,000 repetitions on a zero-inflated generator; sizing rule for rare metrics |
| I5 | Important | "between-launch variation is in the estimate" was wrong; blocks are autocorrelated | applied: moving-block bootstrap, lag-1 autocorrelation reported, per-launch `d_E`, conclusions condition on the launches measured |
| I6 | Important | per-window shares dilute the export; counts hide gap size; "pooled" ambiguous; p99 equivalence wording | applied: dilution stated, the block is the unit, severity (missed vsyncs) and worst gap reported, wording changed to "corresponding pooled rate" |
| I7 | Important | sensitivity control under-specified | applied: one injection per target, same `N` and structure, V2 at `δ_m` and at 2·`δ_m`, achieved size recorded |
| I8 | Important | printing frame lines during the run adds work inside windows and can lose lines | applied: in-memory capture, print after the last block in chunks of 30 to 60 frames |
| I9 | Important | launch length and thermal drift untested | applied: at most 40 blocks per launch, at least 3 launches, device state per launch, V5 |
| I10 | Important | `dart test` is not available in `apps/astro_mobile`; scheduler test not host-runnable; types undefined | applied: `flutter test`; scheduler moved to a pure `support/` module with its own test; all types defined in Task 1 |
| I11 | Important | outcome table read as if D-D were approved; D5's standing | applied: "if the owner approves D-D"; D5 unchanged, old figures reported as "not a gate" |
| M1 to M8 | Minor | cold blocks, window margin and lead numbers, invalid-block share, pilot failure paths, pre-registration hash, pilot size uncertainty, wording | applied (cold blocks excluded from the primary analysis by default, owner decision D-F; numbers stated; failure paths added) |

Needs user decision (not resolved by the plan): D-A (margin), D-B (workload), D-C (device runs), D-D (mapping to the criterion), D-E (one device), D-F (cold blocks).

### Round 2 (focused `plan-reviewer`, on the revision)

Verdict: **approve after corrections**; no Critical finding. Round-1 fixes confirmed in the text. The revision itself had these Important defects, all corrected in the plan:

| ID | finding | disposition |
|---|---|---|
| I1 | a sign-flip interval is not valid for the export contrast (asymmetric, ignores autocorrelation) | applied: the moving-block bootstrap is used for all three metrics; the sign-flip test only for V1 on counts; coverage under autocorrelation listed as not verified |
| I2 | the bootstrap took one series though resampling must not cross launches | applied: `movingBlockBootstrap` takes per-launch series |
| I3 | launch layout inconsistent with the balanced order and the cold block | applied: a launch is 1 cold block plus 6m analysed blocks; minimum 54, cap 288 analysed blocks; pilot 1 cold plus 18 |
| I4 | V4 and V5 not evaluable from `BlockResult` | applied: `order` added; V4 defined as the difference of `d_AA` between orders `E,I,I` and `I,E,I`; V5 level stated; invalid launches rerun |
| I5 | V2 and the injections under-specified | applied: two sensitivity runs (δ and 2δ), achieved effect must meet its target, level 98.3%, one repeat then `not_sensitive`, stalls per window set from calibration |
| I6 | pre-registration order contradicted option (b) | applied: two pre-registration commits (before the pilot, and after it with the numeric margins, `N` and calibration); fallback margin for zero-event count metrics named before the pilot |
| I7 | sizing ignored autocorrelation and the level | applied: V3 at 95%; `not_precise` leaves the margin unchanged; unsized metric is `inconclusive` |
| M1 to M5 | record volume, design-parameter list, test cost, coverage threshold, judge inputs | applied |

No new owner decision arose. Unresolved: none for the plan; the decisions D-A to D-F remain the owner's.

### Round 3 (independent review of the recorder fix, the plan update and the unreported-frame investigation, after the first pilot)

The rows of the two tables above quote the layout current when each round was written (for example "6m analysed blocks" and "chunks of 30 to 60 frames"); the plan text above them is the current one: three orders, `3m` analysed blocks, at most 25 records and 900 characters per line.

Verdict: **ready for the second pilot after corrections**; no Critical finding. Findings and what was done:

| ID | severity | finding | disposition |
|---|---|---|---|
| I1 | Important | V6 said G33 uses the callback times, which contradicts the window rule and the investigation (a single unreported frame leaves the callback rhythm unchanged and makes a 33.3 to 33.4 ms `FrameTiming` interval on the cap) | applied: V6 states which series each metric uses, records the limitation, and leaves any change of series to the owner |
| I2 | Important | V6 overstated the evidence ("normal display cadence"); a label in the investigation output was wrong | applied: V6 states 36 gaps, 44 of 52 frames, the 29 single and 7 multi-frame gaps, cadence not observed; label and results regenerated |
| I3 | Important | V6 said "reported" but withholds verdicts; its level and the boundary rule were unstated | applied: V6 is a validity condition that withholds the R16, R32, U16 and U32 verdicts; level 98.3% flagged as the owner's to revise; a gap belongs to the window holding the frame that follows it |
| I4 | Important | the pilot 2 checker was untested, and the cross-language checksum test checked nothing | applied: the test pins 784918373; `pilot2_check.js` self-tested on a synthetic log from the real encoder (clean passes, eight corruptions fail; `pilot2/results/checker_selftest.txt`) |
| M1, M2 | Minor | the 25-record cap and the second error branch untested; reconcile asserted only `isNotEmpty` | applied: tests added; reconcile takes `expectedLines` and tests assert each message |
| M3 | Minor | comments and Task 2 said every line has a count and checksum | applied: only frames and ftimes lines do; the rest are length-guarded |
| M4 | Minor | Dart decoder accepted `+5`, leading zeros, a trailing space | applied: plain integers only, tested |
| M5 | Minor | the additive checksum ignores order | documented as accepted (truncation is fully detected; reordering is caught by the monotonic checks) |
| M6 | Minor | the cut-line test in the investigation script never fired | applied: full payload length |
| M7, M8, M9 | Minor | the record fields, the line-volume estimate, historical rows | applied (five fields; about 1,150 lines for a pilot; this note) |
| M10 | Minor | `lateCallbacks` is read after printing; a small allocation per frame | documented in the recorder; no change |
| M11 | Minor | checker gaps: no end-of-data check, window gap assignment, an unexplained counter | applied |

The corrections above were not sent back for a second review round; the technical validity of the second pilot is checked mechanically by the self-tested checker.
