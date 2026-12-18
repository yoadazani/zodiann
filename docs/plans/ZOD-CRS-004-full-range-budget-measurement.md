# ZOD-CRS-004 Full 3,660-Day Budget Measurement Plan

> Task: `docs/development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md`
> Scope: close criterion 2 only. ZOD-CRS-001/002/004 code is not changed.

**Goal:** measure, on the Galaxy A51 in a profile build, how long the product's own crossing search takes for a full 3,660-day query, and decide criterion 2 ("a query spanning the full 3,660-day limit returns within the 2-second-per-year budget scaled appropriately") from that measurement.

## Global Constraints

- No production code is changed. Only a new integration test, the plan, a measurement record and documentation.
- Device safety (`docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md` section 9): physical phone only; only the test app id `com.zodiann.app.devicetest` (Gradle `-PzodiannDeviceTest=true`); `com.zodiann.app` is never launched, replaced, cleared or uninstalled; no `flutter run/test/drive/install` against the device; no `pm clear`; no `adb uninstall`; the package id of each APK is read with `aapt2` before any install; replacing the installed test app needs explicit owner approval first. Device ids are never written to the repository.
- Work happens on the existing branch `task/ZOD-NFR-004-crossing-table-2s-budget` (owner's instruction; its PR #146 is merged and the branch was fast-forwarded to `main`). Commits use `(ZOD-CRS-004)`.
- Pinned SDK called by path, never the FVM launcher.

## Decisions

- **D1 Device, build, path:** Galaxy A51 (SM-A515F), profile build, the production search `wheelCrossingSearchProvider` as bound by `bootstrapOverrides` (the ZOD-NFR-001 isolate), timed from the call that starts the run to `CrossingRun.result`, as in ZOD-NFR-004 (D3 there). Drawing the rows is not timed.
- **D2 Range:** `start` + `CrossingQuery.maxSpan` (3,660 days), the longest range the API accepts. Two start years, **2026 and 2000**, as in NFR-004; both end well inside the supported range (the ZOD-CRS-004 test covers the last supported instant separately).
- **D3 Queries per start year:** for each of the 11 `Body.values`: one body, every degree (`degreeInSign` null, the most crossings the API can be asked for; the Moon is expected to be slowest and exceeds the 2,500-row cap, so the cap path is timed) and degree 0 (the panel's own filter); then `AllExceptMoon` with every degree and with degree 0 (the default selection of the product).
- **D4 Runs and launches:** per cell, 6 runs in sequence inside a launch; **three separate launches** (force-stop and start between them), so each cell has 18 runs. Only the first query of a launch is labeled `cold`. The verdict is the slowest run of all runs of all launches, the cold ones included; each launch is reported separately.
- **D5 Limit:** the criterion scales 2 s per year: 3,660 / 365 × 2 s = 20.05 s; the limit used is **20 s** (the figure the ZOD-CRS-004 debug test used; slightly strict). The test prints times and does not assert the limit, so one slow run cannot hide the others; it asserts only what was computed (success, rows inside the range, `rows.length <= CrossingQuery.maxRows`, `total >= rows.length`, time order).
- **D6 Conditions:** phone awake, screen on, app in front, USB power, battery saver off, source read from the app's own `zodiann ephemeris source:` log line (must be `primary`), log lines selected by process id because the device log is not cleared. A launch is **valid** only if the screen was on and the app in front throughout, evidenced by a read-only `dumpsys power` screen-state check and the foreground app before and after the launch (the owner may set the screen timeout to maximum or "stay awake while charging"; any device setting change needs the owner approval).

- **D7 Result handling:** Met (every run at most 20 s) means criterion 2 is ticked and ZOD-CRS-004 is Done in the task file, `TASKS.md` and `docs/PROGRESS.md`. Any run over 20 s, a non-primary source, a failed assertion, or any other issue means stop and report with the figures; nothing is marked Done and nothing is merged. A launch with a run over 20 s and evidence of a sleep or background episode is **invalid**: it is repeated and reported as such, not counted as a miss. A run over 20 s in a valid launch is a miss.
- **D8 Old figures:** the S22 Ultra debug figures (Moon capped 1,986 ms; all-except-Moon 1,289 ms) stay as history in the task Notes and PROGRESS; the A51 profile measurement is the gate.
- **D9 Out of scope:** optimization, the one-year budget (ZOD-NFR-004, merged), row drawing, export, completeness against the dense scan (ZOD-TST-007, already verified for criterion 4). Edge-year timing (start near 1900, end near 2100) is not measured here.
- **D10 Criterion wording:** the criterion text ("performance verified in ZOD-NFR-004") is unchanged. The Result Notes line says criterion 2 is verified by this task's own full-range measurement (`docs/spikes/ZOD-CRS-004-full-range-budget.md`), and that the ZOD-NFR-004 one-year figure (587.4 ms) is corroborating context only. The stale Notes sentence "the criterion also names ZOD-NFR-003" is corrected when the Notes are made consistent.
- **D11 Branch name:** the branch keeps its ZOD-NFR-004 name by the owner's instruction; commits and the PR title name ZOD-CRS-004.

## Review Focus

Whether 20 s is the right reading of "scaled appropriately"; whether the cells cover the most expensive query the API accepts; whether the documentation closes the task consistently (task file, `TASKS.md`, PROGRESS) without changing acceptance criteria text.

## Tasks

### Task 1: The device test (Red, then real)

- [ ] Create `apps/astro_mobile/integration_test/crossing_full_range_budget_test.dart`, modeled on `crossing_year_budget_test.dart` with `end = start.add(CrossingQuery.maxSpan)`, `FULLRANGE_BODIES` and `FULLRANGE_YEARS` compile-time defines, the cells of D3, `FULLRANGE` print prefix, a 30-minute test timeout, and the assertions of D5.
- [ ] The test prints `FULLRANGE start` before the first query and `FULLRANGE done <n> runs` after all cells, and wraps the body in try/catch that prints `FULLRANGE FAILED <error>` and rethrows. Extra assertions: the Moon every-degree cell returns exactly `CrossingQuery.maxRows` rows with `total` above it; the all-except-Moon every-degree cell has `total` above its row count (the cap path is proven, not assumed).
- [ ] `dart format`, `flutter analyze` (pinned SDK) on the file; `melos run lint` at the end.
- [ ] Build the Red APK with `--dart-define=FULLRANGE_YEARS=1500` (out of the supported range, so every query is rejected and the test must fail on the success assertion) and the real APK; read each package id with `aapt2` (must be `com.zodiann.app.devicetest`).

### Task 2: The phone run (needs the owner's explicit approval first)

- [ ] Present the planned installs (`adb install -r -t` of the Red APK, then the real APK over the existing test app) and wait for approval. Never touch `com.zodiann.app`; verify it is still absent or unchanged.
- [ ] Red: install and start the Red build; confirm the failure is the `outsideSupportedRange` rejection on the success assertion.
- [ ] Install the real build; three launches (`am force-stop` and `am start` of the test app only), each with the phone awake and the app in front; select log lines by process id; wait for each launch's own completion line.
- [ ] A launch counts only if its `FULLRANGE done 288 runs` line (48 cells x 6) is found for its own process id; a `FULLRANGE FAILED` line or a missing `done` line is a failed launch. Red evidence: the Red build prints `FULLRANGE FAILED` with `outsideSupportedRange`.
- [ ] Check the source line is `primary` in each launch.

### Task 3: The record and the documents

- [ ] Write `docs/spikes/ZOD-CRS-004-full-range-budget.md`: device, build, code commit, conditions, per-launch tables (min, median, max per cell, cold runs), the overall slowest run, the verdict against 20 s.
- [ ] If Met: tick criterion 2 of the ZOD-CRS-004 task file (criterion wording unchanged), set its status Done with a Result Notes line; mark the ZOD-CRS-004 row Done in `docs/development/TASKS.md`; update `docs/PROGRESS.md` (Completed Tasks, Current Task, Next Recommended, Blockers, Verification, Git State); search the repository docs for other ZOD-CRS-004 status mentions (for example the ZOD-NFR-004 task and spike notes that say criterion 2 is open) and make them consistent.

### Task 4: Review, verification and PR

- [ ] Independent whole-branch review by a fresh reviewer; fix Critical and Important findings.
- [ ] `dart run melos run lint` (pinned SDK by path, repository root); `dart test test/architecture` (from the repository root); a device-id scan of `git log -p origin/main..HEAD` (0 hits).
- [ ] Commit, push, open a PR into `main`. Merge only when CI passes and no Critical or Important finding is outstanding (the owner authorized this merge for this PR).

## Risks

- The Moon at every degree over 3,660 days may be the slowest cell by far; if it exceeds 20 s the result is a miss, reported, not optimized.
- A sleeping phone gives 7 to 120 s figures (seen before); runs are timed only while the phone is awake and the app in front.
- The 30-minute test timeout is a safety limit, not a verdict.

## Plan review

### Round 1

Verdict: approve after corrections. No Critical, no decision needed.

- I1 (Important, applied): the test prints start, done and FAILED lines; a launch counts only with its own done line for 288 runs.
- I2 (Important, applied): valid-launch rule and sleep handling added to D6 and D7.
- I3 (Important, applied): D10 records that criterion 2 is verified by this task's measurement and corrects the stale NFR-003 note.
- M1 (applied): cap-path assertions. M2 (applied as D9: edge years not measured). M3 (applied): lint and architecture commands. M4 (applied as D11).

Open items: none.

### Whole-branch review (after the measurement)

Verdict: approve; no Critical or Important finding. Minor findings applied: two stale sentences in the ZOD-CRS-004 Notes, the "no launch was invalid" wording, and a note on the per-launch table. The plan's architecture-test directory was corrected (the tests run from the repository root).
