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

- **D1 Device and build (owner, this session):** Galaxy A51 (SM-A515F), the mid-range phone of ZOD-NFR-002, 003 and 005, as a **profile** build (`flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_year_budget_test.dart`). The earlier S22 Ultra debug figures in the task Notes are history, not the gate.
- **D2 What is timed (owner):** one body at a time, over one year, for **each of the 11 bodies** (`Body.values`). The gate is the slowest body. A query is `CrossingQuery(bodies: <one body>, start, end, degreeInSign: null, sign: null)`, i.e. **every degree** (360 targets), the most crossings the API can be asked for; the Moon, with the most crossings, is expected to be the slowest. The panel's own filter always carries one degree (0 to 29), so the table a user sees is a subset of this worst case; the plan times it too (D4) so the record says what the user waits for.
- **D3 Code path (owner):** the production search, `wheelCrossingSearchProvider` as bound by `bootstrapOverrides`, which starts the ZOD-NFR-001 isolate. The time runs from the call that starts the run to the completion of `CrossingRun.result`, so it includes isolate start-up, the computation and sending the rows back. The rows are not mounted in any widget (row mounting was ZOD-NFR-001's finding and is a frame cost, not a computing cost). The time from the result to a drawn table is **not** part of the "computes" figure and is not measured here.
- **D4 Reference queries (not gates):** (a) the panel's default filter for one body: sign any, degree 0, same year; (b) the default "all except the Moon" for the same year with degree 0, whose count is cross-checked against the 50 crossings found for 2026 in the ZOD-NFR-001 record (the check is only for 2026; other years assert success only). These show typical use; the gate stays D2.
- **D5 Range:** "one year" is 365 days: `start` 1 January at 00:00 UTC, `end` = `start + 365 days`, well inside `CrossingQuery.maxSpan` and the supported range. Two start years, **2026 and 2000**, so one retrograde-light and one different year are covered. Per (body, year): **1 cold run** (the first run after the app starts, which includes the first isolate spawn and the first library use; only the first query of the test is cold) and then **5 warm runs**. The gate holds for **every** run, the cold one included (a user's first search in a session is a cold one). The cold run's figure is reported on its own line.
- **D6 Source and conditions:** the figure names the active ephemeris source (Swiss normally; the backup source if the Swiss library fails to load, in which case that is stated and the record says it is not the normal path). Phone awake, charging state noted, the screen on and the app in front, no accessibility service, one test app process. Battery saver off. The reading of the active source comes from the test's own log of `productionEphemerisDependencies()` / the `zodiann ephemeris source:` debug line.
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
- Consumes: `bootstrapOverrides(store:, deviceLocales:, ephemeris: productionEphemerisDependencies())` (`apps/astro_mobile/lib/src/bootstrap.dart`), `wheelCrossingSearchProvider` (`feature_wheel`), `CrossingQuery`, `CrossingBodies`, `CrossingQuerySuccess`, `Body.values` (`astro_core`), `CrossingRun.result`. The exact `CrossingBodies` constructor for one body is read from `packages/astro_core/lib/src/crossings/crossing_query.dart` at the start of the task.
- Produces: log lines `NFR004 <year> <body> <kind> run<N> <ms> ms <rows> rows <total> total` for kind `all-degrees` and `degree0`, plus one `NFR004 source <name>` line and one `NFR004 summary` line per body (min, median, max over the warm runs, and the cold figure).

- [ ] **Step 1: Write the test.** The header comment follows the existing device tests (ZOD-NFR-001 `crossing_result_frame_test.dart`): the build command, the install rules in short, and how to read the log. `main()` calls `IntegrationTestWidgetsFlutterBinding.ensureInitialized()`, builds the overrides as the frame test does (`PrefsSettingsStore(SharedPreferencesAsync())`, locale `en`, `productionEphemerisDependencies()`), makes a `ProviderContainer(overrides: ...)`, and reads `wheelCrossingSearchProvider`. A helper `timed(query)` starts the run, times it with a `Stopwatch` until `await run.result`, asserts D8 and prints the line. The loop is year, then body, then kind, with the cold run of the very first query labeled `cold`. The test timeout is 15 minutes. A `NFR004_BODIES` / `NFR004_YEARS` `String.fromEnvironment` may narrow the run for a retry.
- [ ] **Step 2: Check it on the host.** Run `dart analyze` for the app package and confirm the file compiles (`flutter analyze` through the pinned SDK path, one package). A device test cannot run on the host; the check is that it compiles and that the architecture tests still pass (`dart test test/architecture` from the repo root).
- [ ] **Step 3: Confirm the Red on the device.** The first on-device run is the check that the test can fail for the expected reason: temporarily point the range at an unsupported year (a throwaway local edit, never committed) and confirm the test fails on the "result is a success" assertion rather than passing silently; then restore. Record that this was done.
- [ ] **Step 4: Commit** `test(ZOD-NFR-004): device test of the one-year crossing query through the production search`.

### Task 2: The phone run

**Files:** none changed; the figures go to the record in Task 3.

- [ ] **Step 1: Ask the owner** before installing: the test app `com.zodiann.app.devicetest` is installed with `adb install -R -t`, the production app is not touched, the phone must be awake and on the app. If the test app is already installed (the owner's earlier instruction keeps it until removal), replacing it needs the owner's approval first.
- [ ] **Step 2: Build** the profile APK with the command in D1, read its package id with `aapt2 dump packagename` and stop unless it is `com.zodiann.app.devicetest`. Record the production app's version and install and update times before and after (they must be unchanged).
- [ ] **Step 3: Install, start, read the log.** Install per the rules, start with `am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`, read `adb -d <device id> logcat -d -s flutter` to the end of the run, keep the log in the scratchpad. Nothing is cleared.
- [ ] **Step 4: Repeat the whole run twice more** (three full runs), so a single noisy run does not decide the verdict. The verdict reads the worst run of the three. Each repeat's restart needs the owner's approval if it means replacing the test app; restarting the installed one does not.

### Task 3: The record and the documents

**Files:**
- Create: `docs/spikes/ZOD-NFR-004-crossing-year-budget.md`
- Modify: `docs/development/performance-accessibility-reliability/ZOD-NFR-004-validate-the-2-second-per-year-crossing-table-budget.md` (Status and a Notes line only; the acceptance criterion is untouched), `docs/development/TASKS.md` (status), `docs/PROGRESS.md` (Current Task or Completed Tasks, Next Recommended Task, Verification, Git State, plan path), `docs/development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md` (a Notes line pointing to the result; see U2)

- [ ] **Step 1: Write the spike record** in the form of `ZOD-NFR-003-square-refresh-latency.md`: setup (phone, Android version, build type, code commit, active source, conditions), method (D3 timing points), a table per year (body × kind: cold, warm min, median, max, rows, total), the slowest run overall against 2,000 ms, the verdict (**Met** or **Not met**, stated plainly), and "What this does not show" (another phone, release build, asleep phone, the time to draw the rows, the 3,660-day range).
- [ ] **Step 2: Update the task file and indexes only if the verdict is Met:** the task's Status and TASKS.md status to Done, the Notes line with the worst figure and the record path. If it is not met, the status stays In Progress and the miss is reported (D7).
- [ ] **Step 3: PROGRESS.md by section:** the plan path, the verification evidence naming the commands, the three run results and the code commit they cover, Git State with the branch. Keep approval history out of it.
- [ ] **Step 4: Scan for device ids** (`git log -p origin/main..HEAD`, and the new files) before pushing; commit `docs(ZOD-NFR-004): record the one-year crossing timing`.

### Task 4: Review, verification and PR

- [ ] **Step 1: Independent whole-branch review** with `requesting-code-review` (fresh reviewer): the test file, the record and the documents; fix important findings.
- [ ] **Step 2: Verify** (`verification-before-completion`): `dart analyze` clean for the app package, `dart format --set-exit-if-changed` on the new file, `dart test test/architecture`, and the host tests of the app package's DI wiring (`test/di/crossing_search_wiring_test.dart`, one package, one file group at a time). Record the actual results.
- [ ] **Step 3: Push** the branch and open the PR into `main`; record its link in PROGRESS as a small follow-up commit. No merge without the owner.

## Risks

- **A slow phone state.** A phone that dozed or throttled gives long figures. Mitigation: the awake rule (D6), three full runs, the verdict from the worst of them, and a note of the charging and battery state.
- **The cold run is the worst run.** The first isolate start-up and library use may exceed the warm figure. It counts (D5); if it alone is over 2 s, the record says so and the owner decides (D7).
- **The Moon every degree may exceed 2 s on this phone.** Earlier awake figures on a faster phone (debug build) were 1,986 ms for 3,660 days of the Moon capped, so one year should be far under; if not, D7 applies.
- **The 2,500-row cap.** The result carries at most `maxRows` rows (not `allRows`), as the panel asks; `total` counts all. The record states that the figure is for the capped result.

## Open items for the owner (the review may add more)

- **U1:** Are three full runs enough, or should the verdict use more? (Plan: three, worst run decides.)
- **U2:** When the figure is under 2 s, does the owner want ZOD-CRS-004 criterion 2 closed by a Notes line pointing at this record (ZOD-CRS-004 stays In Progress until criterion 4 is verified by ZOD-TST-007), or left for the owner to close? (Plan: add the pointer line only; do not tick the criterion.)
- **U3:** The cold run counts toward the gate (D5). Say if the gate should instead be the warm runs only.
