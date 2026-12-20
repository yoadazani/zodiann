# Continuous integration (ZOD-FND-004)

Status: **implemented and verified; [PR #41](https://github.com/yoadazani/zodiann/pull/41) merged as `b042b8d` (2026-11-20).** `Core`, `Lint` and `Full suite` all pass on GitHub; `Full suite` runs on `windows-latest` by owner decision after it failed two cases on `ubuntu-latest` (section 6). Plan: [`docs/plans/ZOD-FND-004-ci-pipeline.md`](plans/ZOD-FND-004-ci-pipeline.md).

## 1. What runs

One workflow, `.github/workflows/ci.yml`, on `push` to `main` and `pull_request` targeting `main` (owner decision O4). Feature-branch pushes are verified through draft pull requests with base `main`; a PR with another base, or one that conflicts with `main`, gets no checks. `Core` and `Lint` run on `ubuntu-latest`; `Full suite` runs on `windows-latest`, the platform its pixel-fidelity tests were calibrated on (O1, amended 2026-11-20). No containers. The jobs are independent so each reports on its own; `defaults.run.shell: bash` gives every step one syntax (Git Bash on Windows).

| Check | Runs | Budget |
|---|---|---|
| `Core` | `dart analyze --fatal-warnings --fatal-infos packages/astro_core packages/gann_core`; `dart test` in those two packages (`melos exec --scope`); `dart test test/architecture` (ARCH-2 no-Flutter guard, L-8 key parity, and the other root guards) | 5 min: the sum of the three timed steps, setup excluded (a warning, never a failure) |
| `Lint` | `melos run lint` (`l10n:check`, `icons:check`, `launcher:check`, `analyze`, `format:check`) | none |
| `Full suite` | `melos run test` (every package; Flutter widget and pixel tests; two tests compile C and need `gcc` on `PATH`, below) | 4 min (240 s): 1.5 times the first green run's 144.0 s test step, rounded up to the next whole minute (O3). SDK install and workspace setup (about 2 min) are outside the timed step |

**Golden images (ZOD-UI-015).** `Full suite` also runs the `shared_ui` golden tests (dark/light × EN/HE for every public widget), compared pixel-exact on `windows-latest` with no tolerance; they add no job and no required check. After `Full test suite` one step, `Upload the golden failure images` (`if: always()`, `if-no-files-found: ignore`), uploads `packages/shared_ui/test/goldens/failures` as the `golden-failures` artifact, so a failing run shows what the runner rendered. `Core` runs `test/architecture/golden_manifest_test.dart`, which fails when a committed PNG does not match `MANIFEST.sha256`. The update and adopt workflow is in [ui-goldens.md](ui-goldens.md).

The L-8 test is `test/architecture/l10n_key_parity_test.dart` › `every language has exactly the template's keys` (ZOD-L10-014). It reads `packages/shared_ui/l10n.yaml`, compares every `app_*.arb` to the template, and fails listing `<file> is missing: <keys>` and `<file> has keys not in <template>: <keys>`. `arb_keys_test.dart` proves that file-reading path on fixture packages. Mutation proof: deleting `signAries` from `app_he.arb` fails with `app_he.arb is missing: signAries`; deleting it from `app_en.arb` fails with `app_he.arb has keys not in app_en.arb: signAries` (both restored). It runs in `Core` (`dart test test/architecture`) and in `Full suite` (the root is the Melos package `zodiann_workspace`).

**`gcc` in `Full suite` (ZOD-TST-006, ZOD-TST-017).** Two tests compile C and run it, each once per run: `packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart` (the vendored Swiss Ephemeris source) and `packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart` (the shim and the vendored astronomy-engine). Each fails, and is not skipped, if `gcc` is missing. On `windows-latest` the Swiss one found `x86_64-w64-mingw32` GCC 15.2.0 (MinGW-Builds), already on `PATH`, so the workflow installs nothing. A local `melos run test` needs `gcc` too. The Swiss file was `astrolog_cross_check_test.dart` until ZOD-TST-017.

**It costs step time.** `melos run test` runs the pure-Dart packages first and the Flutter packages after the last of them ends, so a slow pure-Dart package delays the whole step. Since ZOD-FND-016 `melos run test` first compiles the shared test runner (`test:prepare`), and `ephemeris_astronomy` runs after the other pure-Dart packages, so its whole time is added (about 9 s on a development computer; [the record](decisions/ZOD-FND-016-ci-reliability.md) section 3). The table below is from before that change. Measured, with how long `ephemeris_swiss` ran past the next-latest pure-Dart package:

| Run | Code | Compiles in the file | `ephemeris_swiss` ended after the next package | Timed step (budget 240 s) |
|---|---|---|---|---|
| 46630909233 | `main` before the test | none | it was not last | 195.6 s |
| 46650110192 | `4a40cc4` | 3 | 25 s later | 195.3 s |
| 46655882383 | `52df4c8` | 3 | 35 s later | **248.7 s, over** |
| 46662103436 | `f875e4e` | 1 | 9 s later | 178.9 s |
| 46666780544, attempt 2 | `1a13997` (`main`, after PR #81) | 1 | 3 s later | 222.4 s |
| [46685253431](https://github.com/yoadazani/zodiann/actions/runs/46685253431) | `7a01349` (ZOD-TST-017: the new comparisons) | 1 | 5 s later | 146.3 s |

Later runs with the new comparisons took 200.7 s (run [46686358321](https://github.com/yoadazani/zodiann/actions/runs/46686358321), passed) and, on `a77d663`, 232.0 s and **252.1 s, over** (run [46691284016](https://github.com/yoadazani/zodiann/actions/runs/46691284016), attempts 1 and 2). Both attempts failed without a test failure: `shared_storage` did not run because the `sqlite3` package's build hook could not download its precompiled library from GitHub (`Unexpected response code: 618 jwt:expired`). In attempt 2 the pure-Dart packages took about 69 s, `ephemeris_swiss` ending 1 s after the next one, and the Flutter packages about 177 s.

The final code of ZOD-TST-017 (`693e0a5`, [run 46695744008](https://github.com/yoadazani/zodiann/actions/runs/46695744008)) passed with a timed step of 174.3 s.

The next push, `3423176` (documentation only), failed: [run 46697165650](https://github.com/yoadazani/zodiann/actions/runs/46697165650), `ephemeris_swiss` crashed about 14 s after starting, before reporting any test, with the same `FileSystemException: File closed` on `dart_native_assets_*concatenated.dill` as run 46666780544, while `ephemeris_astronomy` was running its build hooks; the Flutter packages did not run. `Core` and `Lint` passed. A rerun of the failed job passed (attempt 2, timed step 211.2 s). The pull request merged as `07c4111`; its head run ([run 46705268667](https://github.com/yoadazani/zodiann/actions/runs/46705268667)) took 208.8 s and the run on `main` ([run 46706657080](https://github.com/yoadazani/zodiann/actions/runs/46706657080)) 210.8 s. The crash is investigated under ZOD-FND-016.

In run 46685253431 both host compiles used GCC 15.2.0, `ephemeris_astronomy` (which compiles the astronomy shim since ZOD-TST-017) ended 7 s before `ephemeris_swiss`, and the worst differences were 0.5598″ (T-EPH-1, Uranus) and 17.5894″ (ACC-2, Neptune).

Attempt 1 of run 46666780544 failed without a test failure: `ephemeris_astronomy` crashed before reporting any test with `FileSystemException: File closed` on `dart_native_assets_*\concatenated.dill`, and the Flutter packages did not run. The same commit passed on a rerun of the failed job. The cause is not confirmed.

The step also varies widely between runs without this test (135.6 to 234.7 s over 14 earlier runs), so one run under the budget does not show that every run will be: `ephemeris_swiss` was the last pure-Dart package to end (before ZOD-FND-016, which runs `ephemeris_astronomy` after it).

Setup in each job: checkout; read the Flutter version from `.fvmrc`; install that SDK; export `MELOS_SDK_PATH` (Melos 8.10.1 prefers it over `sdkPath: .fvm/flutter_sdk`, which does not exist on a runner); `flutter pub get`; restore the tracked generated l10n files (`git checkout -- packages/shared_ui/lib/l10n`, because a root pub get deletes them); fail if `git status --porcelain` is not empty. Plain `dart pub get` cannot resolve the Flutter members, and `dart run melos bootstrap` needs Melos resolved first, so setup uses `flutter pub get`.

**The SQLite library is cached (ZOD-FND-016).** `Full suite` restores `.dart_tool/hooks_runner/shared/sqlite3` before the tests (`actions/cache`, key `sqlite3-<os>-<hash of pubspec.lock>`, with the key without the hash as fallback), because `sqlite3` 3.9.1's build hook downloads its library from GitHub at build time and that download failed in four attempts (`618 jwt:expired`, `504`). The cache is only storage: the hook, unchanged, checks whatever file it finds there against the SHA-256 shipped in the package, on a cache hit as on a miss, and downloads again when it differs (a copy changed by one line was rejected locally with the download blocked). Nothing in the workflow copies a file into that folder or turns the check off; `test/architecture/ci_workflow_test.dart` fails if another step touches the folder. The step `Show the reused files` lists the compiled test runner and the library with their times and prints the library's SHA-256, to compare with the entry `sqlite3.x64.windows.dll` of `lib/src/hook/asset_hashes.dart` in the package. The cache is saved only when the job succeeds; the first run after the package's library changes, or after GitHub drops an unused cache (seven days), downloads again.

Every action is pinned to a commit SHA; the tag is in a comment beside it. Current pins (each release at least two weeks old on 2026-11-20):

| Action | Tag | Commit |
|---|---|---|
| `actions/checkout` | v7.0.1 | `3d3c42e5aac5ba805825da76410c181273ba90b1` |
| `subosito/flutter-action` | v2.23.0 | `1a449444c387b1966244ae4d4f8c696479add0b2` |
| `actions/upload-artifact` | v7.0.2 | `cf430e030ddbb5b0abf93d22962f4752f3646cd9` |
| `actions/cache` | v6.1.0 | `55cc8345863c7cc4c66a329aec7e433d2d1c52a9` |

To update one: take a release at least two weeks old, resolve its commit with `gh api repos/<owner>/<repo>/git/ref/tags/<tag>` (dereference an annotated tag with `git/tags/<sha>`), edit `ci.yml`; `test/architecture/ci_workflow_test.dart` fails if an action is not a 40-hex SHA.

A newer push to a PR cancels that PR's older run; the newer run reports the required checks. A push to `main` is never cancelled. The workflow has `permissions: contents: read`, no secrets, and downloads only the actions, the Flutter SDK, pub packages and the SQLite library (below; the cache restore is the one other download).

## 2. Runtime tracking

`tool/ci/timed.dart` wraps a command, records its wall time and exits with the command's own exit code (127 when the program is not found, 2 on a usage error). Each step appends a row to `build/ci-timing.csv` (uploaded as the artifact `ci-timing-core`, `ci-timing-lint`, `ci-timing-full`) and to the job summary table, and prints a non-failing `::warning title=CI runtime budget::` annotation when a step exceeds its `--budget-seconds`.

Recording is best effort: a timing or summary file that cannot be written is reported on stderr and never changes the exit code; a program that is found but cannot be started exits 126. On Windows a `.bat` shim (`dart.bat`, `flutter.bat`) is started directly and `cmd.exe` re-parses its arguments, so an argument containing `,`, `;`, `=`, `&` or `%` can be split or interpreted. Only `melos run test` goes through the timer on the Windows job today, which is safe; if the Core job (its `--scope="astro_core,gann_core"` has a comma) were ever moved to Windows, that would have to be solved first. The timer's own tests (`test/tool/ci_timing_test.dart`) run inside `melos run test`, so only on the Windows job; on Linux the timer is exercised by `Core` and `Lint` using it, not by its own tests (an accepted gap).

Reproduce a job locally with the pinned SDK first on `PATH` (the shell's own `dart` may be older):

```
export PATH=/c/Users/user/fvm/versions/3.50.0/bin:$PATH   # the .fvmrc SDK
export MELOS_SDK_PATH=/c/Users/user/fvm/versions/3.50.0
flutter pub get && git checkout -- packages/shared_ui/lib/l10n
dart run melos run test   # test:prepare (compile the test runner once), test:dart (ephemeris_astronomy last), test:flutter
dart run tool/ci/timed.dart analyze-core -- dart analyze --fatal-warnings --fatal-infos packages/astro_core packages/gann_core
```

## 3. Measured runtimes

| Run | Core | Lint | Full suite |
|---|---|---|---|
| Local Windows, `main` at `0599611` (`melos run test`) | n/a | n/a | 2 min 29 s, all passing |
| Local clean clone of the task branch, pinned SDK | 8.4 + 18.2 + 12.9 s | 124.1 s | not run |
| GitHub, PR #41, first run, `Full suite` on `ubuntu-latest` | 1 min 13 s (pass) | 1 min 23 s (pass) | 2 min 23 s (**fail**, section 6) |
| GitHub, PR #41, [run 44728342176](https://github.com/yoadazani/zodiann/actions/runs/44728342176) at `ce8aa00` (the reviewed head), `Full suite` on `windows-latest` | job 45 s (pass); timed steps 1.5 + 11.5 + 8.8 s | job 1 min 8 s (pass); timed step 45.7 s | job 4 min 29 s (**pass**); timed step 119.3 s, under the 240 s budget (no warning) |
| GitHub, push to `main` after the merge, [run 44731049475](https://github.com/yoadazani/zodiann/actions/runs/44731049475) at `b042b8d` | pass | pass | job 5 min 13 s (**pass**); timed step 144.6 s, under the 240 s budget |
| GitHub, PR #41, [run 44727158369](https://github.com/yoadazani/zodiann/actions/runs/44727158369) at `d1de352` | job 45 s (pass) | job 1 min 11 s (pass) | job 4 min 9 s (**pass**) |
| GitHub, PR #41, [run 44726200501](https://github.com/yoadazani/zodiann/actions/runs/44726200501), `Full suite` on `windows-latest` (the first green run; the budget is taken from it) | job 44 s (pass); timed steps 1.5 + 11.7 + 8.4 s | job 59 s (pass); timed step 30.5 s | job 5 min 22 s (**pass**); timed step 144.0 s, the rest is SDK install (about 99 s) and setup (28 s) |

## 4. Guard test

`test/architecture/ci_workflow_test.dart` pins the triggers, read-only permissions, the concurrency group, SHA pinning, the three job names, the runner per job (`ubuntu-latest` for Core and Lint, `windows-latest` for Full suite), the shared `bash` shell, the 240 s Full-suite budget, that no step can be neutralised (`continue-on-error`, a conditional other than `always()`, `|| true`, a chained command) and that Flutter comes from the `.fvmrc` through the action input, timeouts, no `needs`, the `.fvmrc` / `MELOS_SDK_PATH` setup, the pub-get and l10n-restore order, and the core job's scope, strictness and budget, and (ZOD-FND-016) that `Full suite` restores the SQLite folder with exactly one `actions/cache` step (exactly the `path`, `key` and `restore-keys` of section 1, no condition, after `flutter pub get` and before the tests) and that no other step of the job mentions that folder or uses the cache action's restore or save variants. Mutation proof (each edit made the matching test fail and nothing else; then restored): remove `--fatal-warnings`; replace a SHA with a tag; add `paths-ignore`; rename `Core`; add `flutter test` to `core`; drop `gann_core` from the analyze line; `permissions: write-all`; remove a job's `timeout-minutes`; replace `flutter pub get` with `dart pub get`; remove `MELOS_SDK_PATH`; change a trigger to `branches: ['**']`; `core` to `windows-latest`; `full` to `ubuntu-latest`; remove `defaults.run.shell`; change the Full-suite budget to 2400; add `continue-on-error: true` to a core step; add `if: false` to a core step; append `|| true` to a core step; replace the `flutter-version` input with a literal; chain a second command after a timed step; add a job-level `if:`; change the `t > 300` threshold (this one was first missed by a substring check and the assertion was tightened). For the cache step (ZOD-FND-016, each restored): remove it; move it after `Full test suite`; replace its SHA with `v6.1.0`; add `lookup-only: true` to its `with`; add `cp x .dart_tool/hooks_runner/shared/sqlite3/y` to another step; add `cp x y` to `Show the reused files`. Editing only the summary echo's `budget 300 s` text is not caught, because the warning line carries the same text.

## 5. Negative scenarios on GitHub (draft PRs against `main`, closed unmerged, branches deleted)

| Scenario | Change | Result |
|---|---|---|
| Failing core test | expected value in `gann_core/test/spiral/spiral_test.dart` changed | `Core` failed at "Test the core packages" (expected 2, actual 1); `Lint` passed. (`Full suite` also failed, but it ran on `ubuntu-latest` then and failed on every run, so that cell is not evidence of this scenario; no scenario has been re-run against the Windows job.) [run](https://github.com/yoadazani/zodiann/actions/runs/44722853597) |
| Flutter import in a core package | `import 'package:flutter/foundation.dart';` in `astro_core/lib` | `Core` failed at "Analyze the core packages" (unused_import warning, and the `depend_on_referenced_package` info, fatal with `--fatal-infos`). [run](https://github.com/yoadazani/zodiann/actions/runs/44722869473). The ARCH-2 test was not reached in CI because analyze stops the job first; run locally on the same code it fails with `packages/astro_core/lib/src/crossing.dart` named. There are two guards for this case, both in the `Core` job: the analyzer with `--fatal-infos` (the import resolves in this workspace, and a used import still raises the fatal `depend_on_referenced_packages` info) and the ARCH-2 test (`pure_dart_test.dart`, which scans `lib/` for `dart:ui` and `package:flutter` imports and checks the dependency closure). The guard test does not pin `--fatal-infos`; ARCH-2 running in the same job is what keeps the case covered if it were dropped |
| `dart:ui` import in a core package | `import 'dart:ui';` in `gann_core/lib/src/model/compass_direction.dart` (second commit of the same PR) | `Core` failed at "Analyze the core packages" (unused_import warning). [run](https://github.com/yoadazani/zodiann/actions/runs/44723452688) |
| Failing core test, **final configuration** (`Full suite` on `windows-latest`) | the same literal in `spiral_test.dart`, on a branch from `ce8aa00` | `Core` failed at "Test the core packages"; **`Full suite` failed at "Full test suite" on `windows-latest`** with the planted test named (expected 2, actual 1), so a test failure propagates through the timer and `dart.bat`; `Lint` passed. The PR was `BLOCKED`, `gh pr merge` and `gh pr merge --admin` were both refused ("2 of 3 required status checks are failing"). [run](https://github.com/yoadazani/zodiann/actions/runs/44729079066) |
| Missing ARB key | `signAries` deleted from `app_he.arb` | `Core` failed at "Architecture guards (ARCH-2, L-8)" (`l10n_key_parity_test`: every language has exactly the template's keys); `Lint` failed at `l10n:check`. (`Full suite` also failed on Ubuntu, failing anyway; not evidence.) [run](https://github.com/yoadazani/zodiann/actions/runs/44722886608) |
| Analyzer warning in core | an unused local variable in `astro_core/lib` | `Core` failed at "Analyze the core packages" (`unused_local_variable`); `Lint` failed. [run](https://github.com/yoadazani/zodiann/actions/runs/44722901066) |

## 6. Resolved by owner decision: `Full suite` on Windows (it failed two cases on Ubuntu)

Decision (2026-11-20, option 1 of three): run `Full suite` on `windows-latest`, keep `Core` and `Lint` on `ubuntu-latest`, no Docker, no change to tolerances, goldens, hashes, geometry or tests, no skipped test. The first Windows run passed all three checks (section 3). The Ubuntu evidence follows as history.

On `ubuntu-latest` two tests failed, both in `packages/feature_wheel/test/canvas/degree_scale_fidelity_test.dart`: "compact dark matches the Chrome reference" (mean 1.341, ceiling 1.15) and "compact light" (mean 1.749, ceiling 1.5). Everything else in the suite passed. The ceilings were calibrated on Windows (measured 0.75 and 0.98). The Linux measurements of the other checks equal the Windows ones for ticks and label radius (tick centroid 0.046, tick tip 0.5, label radius 0.765) and differ slightly for label centroids (compact dark 0.68 against 0.46; desktop 1.22 against 1.08); the desktop means (0.96, 1.26) are at or below the Windows values. This points to the small compact labels' text rasterisation, not to geometry. It has not been isolated by a label-only measurement. No tolerance, golden or hash was changed (owner decision O1). Options and the recommendation are in the task report.

## 7. Ruleset on `main` (owner decision O2; tightened by ZOD-TST-017)

**Current (since 2026-12-01).** Two parameters of `required_status_checks` changed: `strict_required_status_checks_policy` is `true` (a pull request must contain the latest `main` before it can merge), and `Core`, `Lint` and `Full suite` each carry `integration_id` `15368`, the GitHub Actions app, so a commit status with the same name from another source no longer satisfies them. Applied with `gh api -X PUT repos/yoadazani/zodiann/rulesets/27719587` and read back identical to what was sent; nothing else changed. The way back is the same `PUT` with `strict_required_status_checks_policy: false` and the three contexts without an `integration_id`. The strict rule is verified by read-back only: no pull request behind `main` has been tried. The control and blocking proofs are in section 9.

**As created.** Created 2026-11-20 with `gh api -X POST repos/yoadazani/zodiann/rulesets`, id `27719587`, named `main protection`, enforcement `active`, target `refs/heads/main`, **no bypass actors**, exactly three rules: `non_fast_forward`; `pull_request` (required approving reviews 0, a sole owner cannot approve their own PR; no code-owner, last-push, stale-review or thread rule); `required_status_checks` with `Core`, `Lint`, `Full suite` (not strict). No deletion, update, linear-history or signature rule. Read-back diff against the posted JSON: the same rules and parameters; GitHub added defaults that were not set: `allowed_merge_methods` (merge, squash, rebase), `require_extra_approval_for_unattributed_changes: true`, `required_reviewers: []`, `do_not_enforce_on_create: false`. As created, the required checks carried no `integration_id`; pinning the GitHub Actions app was not part of the approved O2. Before creation: no ruleset existed and `branches/main/protection` returned 404.

Blocking proof: on the proof PR with a failing core test, `mergeStateStatus` was `BLOCKED`; `gh pr merge --merge` was refused ("base branch policy prohibits the merge") and `gh pr merge --merge --admin` was refused ("2 of 3 required status checks are failing"); the PR stayed open until it was closed unmerged. The same result was observed again on the final configuration (section 5, the "final configuration" row). The task's own PR (#41) was marked ready and merged after its three checks passed (merge commit `b042b8d`).

## 8. Not covered

iOS or Android builds and any macOS runner (outstanding from ZOD-FND-005 and ZOD-FND-008), and an automatic dependency-update bot.

## 9. Gate 1

Gate 1 is the roadmap's "the core passes every accuracy test" (ZOD-TST-017). Mechanically it is the files below. Those in `Core` and `Full suite` run on every pull request, and the `main` ruleset (section 7) requires those checks, so **a pull request that breaks one of them cannot merge**. The phone-only files cannot block a pull request; they are the release checklist. The same list is in `test/architecture/gate_1.dart`, and `test/architecture/gate_1_guard_test.dart` fails the build when a listed file is missing, switched off, loses the piece of source it is listed with, or is not named here; when an accuracy test under a `test/accuracy/` folder is not listed; or when a test script, a test step of the workflow or a `dart_test.yaml` would run less (the guard also pins `test:prepare`, which compiles the test runner once, and the split of `test:dart` that keeps the two packages with build hooks apart, ZOD-FND-016), or the workflow names a `MELOS_` setting other than `MELOS_SDK_PATH`, or `DART_TEST_CONFIG`; or a package under `apps/` or `packages/` is missing from the root `workspace:` list.

### What CI proves, and what only a phone proves

| ID | In CI | Only on a phone |
|---|---|---|
| T-EPH-1, ACC-1 | The app's Swiss adapter over the vendored library built on the runner, against JPL Horizons; the lunar node against Swiss reference values; the app's wiring over replayed data | The Android library, the FFI binding and the lock |
| T-EPH-2 | The whole test | |
| T-EPH-3 | The published retrograde windows over the host-built library; the classifier | The Android library |
| T-CRS-1 | **Synthetic motion only** | The shipped ephemeris |
| T-CRS-2, ACC-4 | **The synthetic dense scan, the oracle's isolation and the comparison's own rules only** | The real comparison |
| T-CRS-3, T-ASP-1, T-GAN-1 to T-GAN-4, T-FMT-1 | The whole test | |
| ACC-2 | The backup adapter over the shim built on the runner, against JPL Horizons; its node | The Android library and the FFI binding |
| ACC-3 | The Swiss adapter over the host-built library and the node, against Astrolog | The Android library, the FFI binding and the lock |
| ACC-5 | The permanent regression test over replayed data, and its guard | The Android libraries' own frame |

The host libraries are x86_64 builds by the runner's `gcc`, with other flags than the Android build.

### `Core`

`test/architecture` also runs in `Full suite`, and so do the two core packages.

| File | IDs | What it proves |
|---|---|---|
| `packages/astro_core/test/accuracy/t_eph_2_mean_node_test.dart` | T-EPH-2 | The mean node equals the formula |
| `packages/astro_core/test/ephemeris/body_motion_test.dart` | T-EPH-3 | The retrograde classifier |
| `packages/astro_core/test/accuracy/zodiac_position_exact_test.dart` | none (ZOD-EPH-005) | Sign, degree and minute are exact |
| `packages/astro_core/test/accuracy/t_crs_1_crossing_precision_test.dart` | T-CRS-1 | Crossing precision on synthetic motion |
| `packages/astro_core/test/crossings/crossings_dense_scan_test.dart` | T-CRS-2, ACC-4 | The rows match a small-step scan on synthetic motion |
| `test/architecture/crossing_oracle_isolation_test.dart` | T-CRS-2, ACC-4 | The comparison's scanner stays in test code |
| `packages/astro_core/test/accuracy/t_crs_3_zero_boundary_test.dart` | T-CRS-3 | The 359.9999 to 0 boundary |
| `packages/astro_core/test/accuracy/t_asp_1_aspect_boundary_test.dart` | T-ASP-1 | Every aspect at and outside its orb |
| `packages/gann_core/test/accuracy/t_gan_1_spiral_test.dart` | T-GAN-1 | Spiral position and direction |
| `packages/gann_core/test/accuracy/t_gan_2_ring_counts_test.dart` | T-GAN-2 | Highlight counts per ring |
| `packages/gann_core/test/accuracy/t_gan_3_axes_test.dart` | T-GAN-3 | The axes and diagonals |
| `packages/gann_core/test/accuracy/t_gan_4_date_mapping_test.dart` | T-GAN-4 | Date mapping, daylight saving and leap years |
| `packages/gann_core/test/accuracy/t_fmt_1_date_format_test.dart` | T-FMT-1 | The date format |
| `packages/astro_core/test/accuracy/horizons_reference_test.dart` | ACC-1 | The reference dataset's shape and provenance |
| `packages/astro_core/test/accuracy/mean_node_vs_swiss_test.dart` | ACC-1 | The node against Swiss reference values |
| `packages/astro_core/test/accuracy/reference_dates_test.dart` | ACC-1 | The shared dates stay |
| `packages/astro_core/test/accuracy/astrolog_reference_test.dart` | ACC-3 | The Astrolog reference and the node against it |
| `test/architecture/double_precession_guard_test.dart` | ACC-5 | The permanent regression test stays |

### `Full suite`

| File | IDs | What it proves |
|---|---|---|
| `packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart` | T-EPH-1, ACC-1, T-EPH-3, ACC-3 | The Swiss adapter over the host-built library: Horizons, the retrograde windows, Astrolog |
| `packages/ephemeris_swiss/test/horizons_reference_time_test.dart` | ACC-1 | The dataset's time conversion |
| `packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart` | ACC-2 | The backup adapter over the host-built shim, against Horizons |
| `packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart` | ACC-2 | The backup's node |
| `apps/astro_mobile/test/backup_reference_test.dart` | ACC-2 | The rows the phone gate judges, and the refused ones |
| `apps/astro_mobile/test/accuracy/double_precession_test.dart` | T-EPH-1, ACC-5 | No precession correction is added |
| `apps/astro_mobile/test/horizons_reference_match_test.dart` | ACC-1 | The phone's copy of the dataset is current |
| `apps/astro_mobile/test/astrolog_reference_match_test.dart` | ACC-3 | The phone's copy of the Astrolog reference is current |
| `apps/astro_mobile/test/crossings/crossing_comparison_test.dart` | T-CRS-2, ACC-4 | The comparison's rules |
| `apps/astro_mobile/test/crossings/crossing_runs_test.dart` | T-CRS-2, ACC-4 | The runs the comparison makes |
| `apps/astro_mobile/test/crossings/crossing_scan_test.dart` | T-CRS-2, ACC-4 | The scanner |
| `apps/astro_mobile/test/retrograde/retrograde_windows_test.dart` | T-EPH-3 | The retrograde judgement |

### Release checklist (phone only)

**All of these must pass on the release head.** Run them on an Android phone under the no-data-loss rules of [`superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md`](superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md), section 9 (a separate application id; nothing overwrites or removes the installed app).

| File | IDs |
|---|---|
| `apps/astro_mobile/integration_test/swiss_ephemeris_accuracy_test.dart` | T-EPH-1, ACC-1 |
| `apps/astro_mobile/integration_test/swiss_mean_node_test.dart` | ACC-1 |
| `apps/astro_mobile/integration_test/backup_suite_test.dart` (one build that includes the next file) | ACC-2 |
| `apps/astro_mobile/integration_test/astronomy_accuracy_test.dart` | ACC-2 |
| `apps/astro_mobile/integration_test/astrolog_cross_check_test.dart` | ACC-3 |
| `apps/astro_mobile/integration_test/retrograde_marking_test.dart` | T-EPH-3 |
| `apps/astro_mobile/integration_test/crossing_solver_test.dart` | T-CRS-1 |
| `apps/astro_mobile/integration_test/crossing_completeness_test.dart` (about 22 minutes on a Galaxy S22 Ultra) | T-CRS-2, ACC-4 |

The files are also due **before merging** a change to:

| Changed | Phone files |
|---|---|
| The splitter, the solver or the query | `crossing_solver_test`, `crossing_completeness_test` |
| The Swiss adapter or its flags, its data files or the vendored library | `swiss_ephemeris_accuracy_test`, `swiss_mean_node_test`, `astrolog_cross_check_test`, `retrograde_marking_test`, `crossing_solver_test`, `crossing_completeness_test` |
| The time conversion or the leap-second table | The files of the row above, and `backup_suite_test` |
| `motionOf` | `retrograde_marking_test` |
| The astronomy shim, the backup adapter or the vendored astronomy-engine | `backup_suite_test` |
| A build hook, an FFI binding or a native source | The files of that library |

A new version of a library also reruns T-EPH-1 and T-EPH-2 before merging (the specification's rule). This is a rule people follow; nothing checks it.

**Departure from the specification.** "Automated tests in the pipeline" has all unit tests run on every change. The phone-only comparisons do not.

### Changing the group

A new Gate 1 test is listed in `test/architecture/gate_1.dart` and in the tables above, with the check that runs it.

### Blocking proof (2026-12-01)

Pull requests against `main` from the task branch at `05c50ab`, under the ruleset of section 7. No merge was attempted; each was closed unmerged and its branch deleted.

| PR | Change | Result | Merge state |
|---|---|---|---|
| [#83](https://github.com/yoadazani/zodiann/pull/83), control | an empty commit | `Core`, `Lint` and `Full suite` passed ([run](https://github.com/yoadazani/zodiann/actions/runs/46686358321)) | `CLEAN` |
| [#84](https://github.com/yoadazani/zodiann/pull/84) | the spiral's direction reversed in `gann_core` | `Core` and `Full suite` failed on the T-GAN-1 tests (T-GAN-3 and spiral unit tests too); `Lint` passed ([run](https://github.com/yoadazani/zodiann/actions/runs/46687670377)) | `BLOCKED` |
| [#85](https://github.com/yoadazani/zodiann/pull/85) | 0.02° added to the backup's longitude in the C shim | **only the host ACC-2 test** failed, in `Full suite`; `Core` and `Lint` passed ([run](https://github.com/yoadazani/zodiann/actions/runs/46687699326)). Before ZOD-TST-017 no test in CI compiled the shim | `BLOCKED` |
| [#86](https://github.com/yoadazani/zodiann/pull/86) | the T-ASP-1 group switched off | `Core` and `Full suite` failed in the guard (`every Gate 1 test is present and runs`); `Lint` passed ([run](https://github.com/yoadazani/zodiann/actions/runs/46687720552)) | `BLOCKED` |

### Limits

* The guard holds one piece of source per entry: removing other tests of a file, or loosening a tolerance, passes it (ACC-5's guard holds more).
* A pull request that edits the guard, the list or the workflow together with the code can still merge; review is the only protection. The repository owner can edit the ruleset.
* The phone-only comparisons do not block a merge: a change the real ephemeris alone would expose can merge.
