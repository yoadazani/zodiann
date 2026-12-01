# ZOD-FND-016: why `Full suite` fails without a failing test

Investigated 2026-12-01 from the CI logs, the Dart SDK 3.14.0 source and runs on the development computer (Windows).

## 1. The failed attempts

Seven `Full suite` attempts failed with no failing test. (Two early failures on Linux, ZOD-FND-004, were real test failures and are not counted; neither are the deliberately broken proof pull requests.)

| Run, attempt | Date | Head | Package | Cause |
|---|---|---|---|---|
| 45916185437, 1 | 2026-11-27 | `5dfd492` | `astro_mobile` | SQLite download: `504 Gateway Timeout` |
| 46616346555, 1 | 2026-12-01 | `ae0af79` (`main`) | `ephemeris_astronomy` | tooling crash |
| 46627991159, 1 | 2026-12-01 | `7e66536` | `astro_mobile` | SQLite download: `618 jwt:expired` |
| 46666780544, 1 | 2026-12-01 | `1a13997` (`main`) | `ephemeris_astronomy` | tooling crash |
| 46691284016, 1 and 2 | 2026-12-01 | `a77d663` | `shared_storage` | SQLite download: `618 jwt:expired` |
| 46697165650, 1 | 2026-12-01 | `3423176` | `ephemeris_swiss` | tooling crash |

## 2. The tooling crash

Signature: `FileSystemException: File closed, path = '…\dart_native_assets_<id>\concatenated.dill'`, about 10 to 20 s into the pure-Dart packages, before the crashed package reports a test.

### Mechanism (Dart SDK 3.14.0, `pkg/dartdev`)

1. `dart test` runs a compiled test runner, `<workspace>/.dart_tool/dartdev/bin/test/bin/test.dart.snapshot`. The path is shared by every package of the pub workspace. A process that finds it missing or stale compiles it and publishes it (`executable_compiler.dart`).
2. On Windows, `_renameFile` deletes the published file and then renames the new one over it (copying over it if that keeps failing). Elsewhere it renames in one step.
3. For a package with build hooks (`ephemeris_swiss`, `ephemeris_astronomy`), `concatenateNativeAssetsKernel` (`native_assets.dart`) reads that file to write `concatenated.dill`.
4. If the read fails, the open output is closed in a `finally`, which throws `File closed` and **replaces the real error**.

On a fresh CI runner every pure-Dart package starts `dart test` at once, so each may compile and publish the file while another reads it.

### Evidence

| Check | Result |
|---|---|
| The body of step 3, fed a missing file, in a script | A `PathNotFoundException` reached the caller as `File closed … concatenated.dill` |
| 4 packages, `dart test` started together with no compiled runner, 3 trials | Published by every process; seen missing in each trial |
| The same after `dart test --version` | Present throughout; never replaced |
| The real `melos run test:dart`, cold | Published 5 times, seen missing 2 times |
| The same after `dart test --version` as a Melos script, 2 trials | Never replaced; `package_config.json` unchanged |
| The file replaced on purpose while a hook package ran `dart test` | The exact CI error in 6 of 14 runs |

The natural race did not crash in 64 runs from a clean state on the development computer. The forced replacement shows what produces the message, not how often it happens.

### What it is not

* **Not the C compiles.** The first crash (`ae0af79`) came before any test compiled C, and a crash happens before the package's tests start.
* **Not a shared temporary folder.** `dart_native_assets_<id>` is created per process.
* **No sign of resource pressure:** no memory error in the logs.

It is a defect in the Dart tooling (steps 2 and 4), exposed by this project's setup: concurrent `dart test` processes in one workspace, two packages with build hooks, and no compiled runner on a fresh machine. The source on the SDK's `main` branch had the same two code paths on 2026-12-01.

## 3. A second race on `native_assets.yaml`

`pkg/dartdev` copies each hook package's `native_assets.yaml` over the shared `.dart_tool/native_assets.yaml`, not atomically (`commands/test.dart`). Two hook packages can collide there: `PathExistsException: Cannot copy file to '…\.dart_tool\native_assets.yaml'`; the package that hits it runs no test. Never seen in CI.

Compiling the runner first lets both hook packages reach the copy together. Runs on the development computer:

| State | Hit |
|---|---|
| 4 packages started together, no compiled runner (noop test) | 1 of 16 trials |
| The two hook packages, runner compiled, the shared file present (noop test) | 0 of 28 runs |
| The same with the file removed before each pair, hooks already built (noop test) | 0 of 24 pairs |
| Real `test:dart` after `dart test --version` at the root, file absent, hooks not built | 2 of 12 runs (2 of 4, and 0 of 8) |
| Real `test:dart` without preparation, file absent | 0 of 2 |
| Real `test:dart`, runner compiled, file present | 0 of 5 |
| Real `test:dart` after preparing inside `ephemeris_swiss` (file present) | 0 of 12 |

**Fix:** the two packages never run at once. `test:dart` runs every pure-Dart package but `ephemeris_astronomy`, then that one. Measured locally from a cold state, 3 trials each: the packages at once 47.8 to 53.2 s, the two parts 58.5 to 60.3 s, so about 9 s more, with `ephemeris_astronomy` alone for 7 to 10 s. CI is expected to pay more: it took 32 to 52 s there while sharing the runner (seven logs since ZOD-TST-017), against 28 to 30 s locally, so a projected 10 to 20 s is added to the timed step, 219 to 231 s on the last three passing runs, against the 240 s budget. A projection, not a CI measurement; the plan gates on it (D6). A third pure-Dart package whose tests run build hooks would need the same.

## 4. The SQLite download

`package:sqlite3` 3.9.1's build hook downloads a precompiled library from its GitHub release, checks it against a SHA-256 shipped in the package, and keeps it in `.dart_tool/hooks_runner/shared/sqlite3/`. A fresh CI runner has no copy, so every run downloads it. The failures were GitHub's answers (`618 jwt:expired`, `504`).

Measured, with the download blocked by a dead proxy (`flutter test` of one `shared_storage` file):

| Case | Result |
|---|---|
| No cached library | Fails: `Original cause: SocketException … refused` |
| The library copied into the folder | 19 tests pass |
| The copy changed by one line | Fails the same way as with none: the hook rejects it and tries to download |

**Owner decision: cache the folder in CI.** The first run after the package's library changes, or after GitHub drops the cache, still downloads.

## 5. Open

* **Why the crash started on 2026-12-01 is not explained.** None in about 57 `Full suite` attempts from 2026-11-22 to 11-30, then 3 in about 23 on 12-01. The runner image was the same from 11-29, and sampled logs show the same start-up timing.
* CI never showed the original error, so which failure of the read occurred (the file missing, or briefly locked) is not known. Compiling the runner first removes the replacement in both cases.
* Whether the crash is gone can only be judged over many runs.

## 6. What the CI runs showed (2026-12-01)

| Run | Head | `Full suite` timed step | Notes |
|---|---|---|---|
| 46740880710 (pull request #87, one run) | `9fa931a` | 246.8 s (over the 230 s gate and the 240 s budget) | prepare about 8 s, pure-Dart packages about 63 s, `ephemeris_astronomy` alone about 9 s, Flutter packages about 162 s; no race message; cache saved; the library's SHA-256 matches the one the package ships |
| 46742809750 (`main` after the merge) | `ac86706` | 225.2 s of 240 s | all three checks passed; `Cache not found` for the SQLite key on this first run on `main`, then saved |

The 230 s gate of D6 was exceeded on the first run; the task was merged and closed as Done. The budget and the tests were not changed. **Still unobserved:** a run that restores the cache, and the long-run rate of the crash.
