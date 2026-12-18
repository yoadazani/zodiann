# ZOD-NFR-004 Validate the 2-second-per-year crossing-table budget — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential). The work is one device test, one record and the documents; nothing is independent, so subagent-driven execution is not justified. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Measure, on the mid-range phone, how long the product's own crossing search takes for one body over one year, and record whether it is under 2 seconds. This is a measurement task: no production code changes.

**Architecture:** One profile-build device test (`integration_test/crossing_year_budget_test.dart`) reads `wheelCrossingSearchProvider` from a `ProviderContainer` built with the production overrides (`bootstrapOverrides` with `productionEphemerisDependencies()`), with no UI mounted. It starts each query through that provider (the isolate of ZOD-NFR-001) and times the call to the arrival of `CrossingRun.result`. It prints one line per run and asserts the result is a success whose rows lie inside the range. The verdict is made from the printed figures and written into a spike record.

**Tech Stack:** Flutter integration test (device only), Dart `Stopwatch`, Riverpod `ProviderContainer`, the existing `bootstrapOverrides`.

**Spec:** `assets/zodiann-specification.md` "Success criteria (measurable targets)", line 26 ("one planet over one year: under two seconds on a mid-range phone"); task file `docs/development/performance-accessibility-reliability/ZOD-NFR-004-validate-the-2-second-per-year-crossing-table-budget.md`; ZOD-CRS-004 task file (criterion 2 names this task); phone rules in `docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md` section 9, "Phone testing: no data loss".

## Global Constraints

- Phone testing follows the no-data-loss rules (PROGRESS memory notes and the design spec section 9): the physical phone only, no emulator; the test app has the id `com.zodiann.app.devicetest` through `-PzodiannDeviceTest=true`; no Flutter tool command touches the device (`flutter run`, `test`, `drive`, `install`); nothing overwrites, uninstalls or clears the installed `com.zodiann.app`; installing or replacing the test app is asked first. Documents write `-d <device id>`, never the id (public repository).
- Call the pinned SDK by path (`<pinned SDK>/bin/flutter`), not the FVM launcher, which swallows exit codes. Host tests run one package at a time (low memory).
- Time only while the phone is awake and the app is in front (the ZOD-CRS-004 note: asleep, the same query took 7 to 120 seconds).
- This task changes no acceptance criterion and no production code. If the budget is missed it stops and reports (D7).
- No approval history in the plan or PROGRESS beyond the decisions recorded as Decisions.

## Decisions

- **D1 Device and build:** Galaxy A51 (SM-A515F), the mid-range phone of ZOD-NFR-002, 003 and 005, as a **profile** build (`flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_year_budget_test.dart`). The earlier S22 Ultra debug figures in the task Notes are history, not the gate.
- **D2 What is timed:** one body at a time, over one year, for **each of the 11 bodies** (`Body.values`). The gate is the slowest body. A query is `CrossingQuery(bodies: <one body>, start, end, degreeInSign: null, sign: null)`, i.e. **every degree** (360 targets), the most crossings the API can be asked for; the Moon, with the most crossings, is expected to be the slowest. The panel's own filter always carries one degree (0 to 29), so the table a user sees is a subset of this worst case; the plan times it too (D4) so the record says what the user waits for.
- **D3 Code path:** the production search, `wheelCrossingSearchProvider` as bound by `bootstrapOverrides`, which starts the ZOD-NFR-001 isolate. The time runs from the call that starts the run to the completion of `CrossingRun.result`, so it includes isolate start-up, the computation and sending the rows back. The rows are not mounted in any widget (row mounting was ZOD-NFR-001's finding and is a frame cost, not a computing cost). The time from the result to a drawn table is **not** part of the "computes" figure and is not measured here.
- **D4 Reference queries (not gates):** (a) the panel's default filter for one body: sign any, degree 0, same year; (b) the default "all except the Moon" for the same year with degree 0, whose 2026 count is compared with the 50 crossings found for 2026 in the ZOD-NFR-001 record (Sun to Pluto and the node, degree 0, the calendar year; see D5). A different count is recorded, never a test failure; other years assert success only. These show typical use; the gate stays D2.
- **D5 Range and runs:** "one year" is 365 days: `start` 1 January at 00:00 UTC, `end` = `start + 365 days`, well inside `CrossingQuery.maxSpan` and the supported range. For 2026 (not a leap year) `end` is exactly 1 January 2027 00:00 UTC, so a 2026 count is comparable with the ZOD-NFR-001 record's. Two unrelated start years, **2026 and 2000**. Per (body, year, kind): **6 runs in sequence**, 2 years × 11 bodies × 2 kinds × 6 = 264 runs of about 1 to 2 s each, plus the D4(b) all-except-Moon runs (2 years × 6 runs = 12 more, with their own summary lines); the 15-minute test timeout is ample, and a timeout is not a verdict. Every run spawns its own isolate, so only run 1 of the very first query of a launch (Sun, 2026, all degrees) carries the first Swiss library use in the process: it is labeled `cold`, every other run `run1` to `run6`. The summary per body gives min, median and max over its runs; the cold figure appears on the first body's line only. The gate holds for **every** run, the cold one included (a user's first search in a session is a cold one).
- **D6 Source and conditions:** the figure names the active ephemeris source (Swiss normally; the backup source if the Swiss library fails to load, in which case that is stated and the record says it is not the normal path). Phone awake, charging state noted, the screen on and the app in front, no accessibility service, one test app process. Battery saver off. The record takes the active source from the app's own `zodiann ephemeris source: <name>` debug line in the log (printed at startup by the ephemeris wiring); the test prints no source line of its own.
- **D7 If a run is over 2 seconds:** the work stops and the miss is reported to the owner with the figures; the acceptance criterion is not changed and nothing is optimized without approval (the rule used for NFR-001). The task file says profile ZOD-CRS-001/002 for the bottleneck before optimizing; the plan prepares for that only by also recording the per-body split below, which names the slow body.
- **D8 What the test asserts:** it asserts correctness of what it timed, not the time: each result is a `CrossingQuerySuccess`, every row lies in `[start, end]`, `total` ≥ rows, rows are in time order, and no run is rejected. It **prints** the milliseconds and **does not assert** the 2-second limit, so one slow run cannot hide the others; the verdict is written from the printed figures. (A failing assertion would also stop the later bodies from being measured.)
- **D9 Out of scope:** the 10-year / 3,660-day budget (ZOD-CRS-004's own device test already covers it), the drawing of the result rows, export (ZOD-XLS-013), the dense-scan completeness comparison (ZOD-TST-007), Stop behavior (ZOD-NFR-001), and any optimization.

## Review Focus

- The timing starts at the provider call and ends at `result`, not at a `compute` function inside the isolate, so isolate start-up and the transfer of up to 2,500 rows are in the figure (D3).
- The test uses the same overrides the app uses; no test-only port or shortcut (D3).
- The Moon, every degree, one year is the slowest case and its figure is the gate; the panel-filter figures do not replace it (D2, D4).
- No device ids in the committed files or in git history (public repository).

---

### Task 1: The device test

**Files:**
- Create: `apps/astro_mobile/integration_test/crossing_year_budget_test.dart`

**Interfaces:**
- Consumes: `bootstrapOverrides(store:, deviceLocales:, ephemeris: productionEphemerisDependencies())` (`apps/astro_mobile/lib/src/bootstrap.dart`), `wheelCrossingSearchProvider` (`feature_wheel`), a `WheelCrossingSearch` called as `container.read(wheelCrossingSearchProvider)(query, (_) {})` and returning a `CrossingRun`, `CrossingQuery(bodies: SingleBody(body) | AllExceptMoon(), start:, end:, sign: null, degreeInSign: null | 0)`, `CrossingQuerySuccess`, `Body.values` (`astro_core`), `CrossingRun.result`. The row time field is read from the `Crossing` class in `packages/astro_core/lib/src/crossing.dart`. The container is disposed at the end of the test.
- Produces: log lines `NFR004 <year> <body> <kind> <cold|runN> <ms> ms <rows> rows <total> total` for kind `all-degrees` and `degree0`, and one `NFR004 summary <year> <body> <kind>` line per body and kind (min, median, max over its runs; the cold figure on the first body's line only). No source line: the record takes the source from the app's `zodiann ephemeris source:` log line (D6).

- [x] **Step 0: Set the task file's Status to In Progress** (`docs/development/performance-accessibility-reliability/ZOD-NFR-004-...md` and its `TASKS.md` row), with no other change.
- [x] **Step 1: Write the test.** The header comment follows the existing device tests (ZOD-NFR-001 `crossing_result_frame_test.dart`): the build command, the install rules in short, and how to read the log. `main()` calls `IntegrationTestWidgetsFlutterBinding.ensureInitialized()`, builds the overrides as the frame test does (`PrefsSettingsStore(SharedPreferencesAsync())`, locale `en`, `productionEphemerisDependencies()`), makes a `ProviderContainer(overrides: ...)`, and reads `wheelCrossingSearchProvider`. A helper `timed(query)` starts the run, times it with a `Stopwatch` until `await run.result`, asserts D8 and prints the line. The loop is year, then body, then kind, with the cold run of the very first query labeled `cold`. The test timeout is 15 minutes. Two documented `String.fromEnvironment` knobs narrow a run: `NFR004_BODIES` (body names) and `NFR004_YEARS` (any integer years, including one outside the supported range, which exists so the Red check of Task 2 can run from a second build with `--dart-define=NFR004_YEARS=<unsupported year>`). The test asserts D8 (success, rows in range, `total` ≥ rows, time order) and no time limit.
- [x] **Step 2: Check it on the host,** from the repo root and one package at a time, with the pinned SDK by path (`.fvm/flutter_sdk/bin`): `dart run melos run lint` (expected exit 0, format 0 changed), then `dart test test/architecture` (expected exit 0), then from `apps/astro_mobile` `../../.fvm/flutter_sdk/bin/flutter test test/di/crossing_search_wiring_test.dart` (expected all pass). A device test cannot run on the host; these show it compiles and breaks nothing.
- [x] **Step 3: Commit** `test(ZOD-NFR-004): device test of the one-year crossing query through the production search`.

### Task 2: The phone run

**Files:** none changed; the figures go to the record in Task 3.

- [x] **Step 1: Ask the owner** before installing, once, for both installs below: the test app `com.zodiann.app.devicetest` is installed with `adb install -R -t`, the production app is not touched, the phone must be awake and on the app. If the test app is already installed (the owner's earlier instruction keeps it until removal), replacing it, first with the Red build and then with the real build, needs the owner's approval. Without that approval the Red check is recorded as not done and only the real build is installed (where replacing is still approved).
- [x] **Step 2: Red build and check.** Build a profile APK with the command in D1 plus `--dart-define=NFR004_YEARS=<an unsupported year>` (the knob is a compile-time define, so this is a separate build). Read its package id with `aapt2 dump packagename` and stop unless it is `com.zodiann.app.devicetest`. Record the production app's version and install and update times before and after (they must be unchanged). Install, start, read the log. Expected: the test fails on the "result is a success" assertion (an unsupported range returns `CrossingQueryRejected`), not silently passes. This build is never used for measurement.
- [x] **Step 2a: Real build.** Rebuild the APK with the command in D1 and no define, repeat the package-id check on this APK, and install it.
- [x] **Step 3: Install, start, read the log.** Install per the rules, start with `am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`, read `adb -d <device id> logcat -d -s flutter` to the end of the run, keep the log in the scratchpad. Nothing is cleared.
- [x] **Step 4: Repeat the launch twice more** (three launches in all; see D10), so a single noisy launch does not decide the verdict. Each launch stops the test app and starts it again (`am force-stop` and `am start` of `com.zodiann.app.devicetest` only), which also makes the first query of each launch a cold one. Restarting the installed test app replaces nothing and needs no further install.

### Task 3: The record and the documents

**Files:**
- Create: `docs/spikes/ZOD-NFR-004-crossing-year-budget.md`
- Modify: `docs/development/performance-accessibility-reliability/ZOD-NFR-004-validate-the-2-second-per-year-crossing-table-budget.md` (Status and a Notes line only; the acceptance criterion is untouched), `docs/development/TASKS.md` (status), `docs/PROGRESS.md` (Current Task or Completed Tasks, Next Recommended Task, Verification, Git State, plan path), `docs/development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md` (a pointer line only, D11)

- [x] **Step 1: Write the spike record** in the form of `ZOD-NFR-003-square-refresh-latency.md`: setup (phone, Android version, build type, code commit, active source, conditions), method (D3 timing points), a table per year (body × kind: cold, warm min, median, max, rows, total), the slowest run overall against 2,000 ms, the verdict (**Met** or **Not met**, stated plainly), and "What this does not show" (another phone, release build, asleep phone, the time to draw the rows, the 3,660-day range).
- [x] **Step 2: Update the task file and indexes.** (a) Always: one Notes line in the task file with the interpretation used (Galaxy A51, profile build, the slowest of the 11 bodies at every degree, through the production search, cold run counted), the verdict, the worst figure and the record path. (b) Only if Met: Status Done in the task file and in `TASKS.md`. If not met, the status stays In Progress and the miss is reported (D7).
- [x] **Step 3: PROGRESS.md by section:** the plan path, the verification evidence naming the commands, the results of the three launches and the code commit they cover, Git State with the branch. Keep approval history out of it.
- [x] **Step 4: Scan for device ids** (`git log -p origin/main..HEAD`, and the new files) before pushing; commit `docs(ZOD-NFR-004): record the one-year crossing timing`.

### Task 4: Review, verification and PR

- [x] **Step 1: Independent whole-branch review** with `requesting-code-review` (fresh reviewer): the test file, the record and the documents; fix important findings.
- [x] **Step 2: Verify** (`verification-before-completion`): the three commands of Task 1 Step 2 again on the final branch head (`dart run melos run lint`, `dart test test/architecture`, `flutter test test/di/crossing_search_wiring_test.dart`). Record the actual results with the commit they cover.
- [x] **Step 3: Push** the branch and open the PR into `main`; record its link in PROGRESS as a small follow-up commit. No merge without the owner.

## Risks

- **A slow phone state.** A phone that dozed or throttled gives long figures. Mitigation: the awake rule (D6), three launches (D10), the verdict from the slowest run of all, and a note of the charging and battery state.
- **The cold run is the worst run.** The first isolate start-up and library use may exceed the warm figure. It counts (D5); if it alone is over 2 s, the record says so and the owner decides (D7).
- **The Moon every degree may exceed 2 s on this phone.** Earlier awake figures on a faster phone (S22 Ultra, debug build) were 1,986 ms for 3,660 days of the Moon capped, so one year is expected to be far under; that is an expectation, not verified on this phone. If it is over, D7 applies.
- **The 2,500-row cap.** The result carries at most `maxRows` rows (not `allRows`), as the panel asks; `total` counts all. The record states that the figure is for the capped result.

## Decisions that closed the open items

- **D10 Launches and runs (terms used throughout):** a **launch** is one start of the test app on the phone, which runs the whole test once. A **run** is one timed query. Each launch contains, per (year, body, kind), 6 runs (D5): 2 × 11 × 2 × 6 = 264 runs, plus the 12 runs of D4(b). **Three launches** are made, so each cell has 18 runs in all, and there are three cold runs, one at the start of each launch. **The verdict is the slowest of all runs of all three launches, the three cold runs included.** The scope is unchanged by this wording: the six runs per cell were always inside one launch, and the three launches are the repetition of Task 2 Step 4. The record reports each launch separately and the overall maximum.
- **D11 Closing ZOD-CRS-004 criterion 2:** if the verdict is Met, one pointer line to the record is added to the ZOD-CRS-004 task file Notes. Its criterion is not ticked and its status is not changed (criterion 4 waits for ZOD-TST-007).
- **D12 The cold run counts toward the gate** (as D5 says), in every launch.

## Plan review

**Round 1 (comprehensive): approve after corrections.** No Critical findings.

- **I1 (Important), D5 contradicted itself on "cold":** applied. Six runs per (body, year, kind); only the first query of the test is `cold`; run count stated.
- **I2 (Important), the Red check needed a device install before the install approval:** applied. It moved to Task 2 Step 2a, after approval, on a narrowed run with `NFR004_YEARS` at an unsupported year; Task 1 keeps only host checks.
- **I3 (Important), the task file never recorded the interpretation and was never set In Progress:** applied. Task 1 Step 0 sets In Progress; Task 3 Step 2 always writes a Notes line, and sets Done only if Met.
- **I4 (Important), the host check named no exact command:** applied. `dart run melos run lint`, `dart test test/architecture` and the DI wiring test, by the pinned SDK path.
- **M1 to M5 (Minor):** applied (call shape and container disposal; source taken from the app's log line; "two unrelated years" and the expectation marked unverified; decision tags removed; the 50-crossing comparison stated exactly and never a failure).

**Round 2 (focused): approve after corrections.** No Critical findings.

- **I5 (Important), the Red check's mechanism was incoherent (a compile-time define cannot change an installed build; two replacements; shared output file):** applied. Task 2 now builds and runs the Red APK first (Step 2, never used for measurement), then rebuilds and installs the real APK with its own package-id check (Step 2a); one approval covers both installs; the Task 1 knob text matches.
- **I6 (Important), Task 1 contradicted D8 on what the test asserts:** applied; the sentence now states D8.
- **M6 (Minor):** applied (D4(b) runs counted, 12 more, with summary lines). **M7 (Minor):** applied (the pinned SDK's relative path spelled out).

The two-round limit is reached; the round 2 corrections are wording and sequencing fixes, applied as the reviewer wrote them, with no third round.

**Open items:** none; U1 to U3 were closed as D10 to D12.

**Terminology revision (wording only):** D10 to D12 fix the terms launch (one start of the test app) and run (one timed query), after the plan used "three full runs" and "six runs" for different things. The measurement scope is unchanged: 6 runs per cell inside a launch, three launches, the slowest run of all decides, the three cold runs included. Typo-level wording, so no new review cycle.
