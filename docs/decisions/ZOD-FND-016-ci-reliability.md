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

## 3. A second race, not fixed

`pkg/dartdev` also copies each hook package's `native_assets.yaml` over the shared `.dart_tool/native_assets.yaml`, not atomically (`commands/test.dart`). Two hook packages can collide there: `PathExistsException: Cannot copy file to '…\.dart_tool\native_assets.yaml'`. Seen once in 16 cold trials on the development computer, none in 28 runs with the runner already compiled, never in CI. Removing it means running the two packages one after the other, an estimated 40 s on a check with about 30 s of room under its 240 s budget. **Owner decision: record it.** If it appears, this is it.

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
