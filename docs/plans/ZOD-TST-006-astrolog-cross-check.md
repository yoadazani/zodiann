# ZOD-TST-006 Astrolog Cross-Check (ACC-3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, sequentially in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Compare the app's positions with Astrolog 8.00 under matched settings, in CI and on a phone, with every gap above one arcsecond explained and checked.

**Architecture:** A manual tool runs the pinned Astrolog program and writes a JSON fixture at the 64 shared reference instants. `Core` checks the fixture and the mean node in pure Dart. `Full suite` runs the app's `SwissEphemeris` adapter over the vendored Swiss Ephemeris source compiled with `gcc`. A device test runs the same comparison on the app's real Android library. No production code changes.

**Tech Stack:** Dart 3 / Flutter (pinned by `.fvmrc`), `package:test`, `flutter_test`, `integration_test`, C (`gcc`), Astrolog 8.00 (Windows command line, test tool only).

**Spec:** `assets/zodiann-specification.md` (ACC-3, "Computation settings that must be fixed and documented"), [the task file](../development/testing-qa/ZOD-TST-006-author-the-astrolog-cross-check-acc-3.md), and [the time-conversion record](../decisions/ZOD-EPH-002-time-scale.md).

## Global Constraints

- ACC-3: "A comparison against Astrolog with identical settings (geocentric, tropical, the same node type). A gap above one arcsecond must be explained."
- Criterion 2: a gap beyond 1″ gets a written explanation, **never a loosened tolerance**. The ten-body limit is 1″ with no exception at matched time.
- Astrolog is GPL v2 and is **never committed**: only its output numbers, switches and file hashes. It is run from a short, new folder outside the repository.
- No change under any `lib/` or `native/` (temporary mutation proofs are restored before each commit). `hook/build.dart` changes in a comment only. No existing fixture, tolerance or test expectation changes.
- One new dev dependency: `crypto: ^3.0.8` in `packages/ephemeris_swiss` (already in the workspace lock through the root). No runtime dependency, no network call from any test.
- The repository is public: no device identifiers, no user-profile paths. Write `%TEMP%`, `$env:TEMP`, `$HOME`, `-s <device id>`.
- SDK commands run on the pinned SDK through FVM, written `fvm.bat` in Git Bash and `fvm` in PowerShell; a bare `dart` or `flutter` in this plan means `fvm.bat dart` or `fvm.bat flutter`. Never the one on PATH. One test process at a time.
- Commands run from the repository root; a command for a package runs in a subshell.
- Tasks run in order. A failing acceptance criterion, or a need for a change outside this plan's scope, stops the work for the owner. Results are reported after each task, after Task 3 Step 8 and after the phone run.
- Never merge the pull request. It is opened as a draft (D7) and stays a draft until the owner says otherwise. The branch is first pushed in Task 3 Step 8, not before.

## Decisions

| ID | Decision |
|---|---|
| D1 | Astrolog **8.00**, the official `ast80cli.zip` from `https://www.astrolog.org/ftp/ast80cli.zip` (owner). The site publishes no checksum, so the hashes below are the pin; a different file is refused. |
| D2 | Two compared runs (owner). **Matched:** `-qj <jdTt> -Yz0 0`, so Astrolog computes at exactly the app's TT; ten bodies within 1″. **Default:** `-qj <jdUt>` with Astrolog's own delta T; every difference from the matched run must equal speed × (library delta T − app TT−UT) within 0.01″. |
| D3 | CI computes the app's side live (owner): the `SwissEphemeris` adapter and `calculateSwissBody` run over the vendored source compiled on the runner with `gcc`. The phone test covers what CI cannot: the Android build, the FFI binding and the lock. |
| D4 | The app has the mean node only (true node is ZOD-EXT-002). The app's formula is on the mean equinox of date; Astrolog's "mean node" includes nutation (true equinox). A third run, `=Yn0` (nutation off), splits the gap in two: formula against library mean node (bounded by the existing 0.01° node tolerance of ZOD-TST-001) and nutation in longitude (checked against a test-local series within 1″). No app change; the difference from astrology tools is noted in the record, with no new task (owner). |
| D5 | The instants are the shared date set (`reference_dates.json` version 2, 64 instants), with `jdTt` and `ttMinusUtSeconds` taken from `horizons_reference.json`. |
| D6 | The rows where the default run differs from the app by more than 1″ are pinned as a literal set of 39 rows (Task 3), so a new or a vanished gap fails. |
| D7 | A **draft** pull request into `main` is opened right after Task 3 (owner), so `gcc` on `windows-latest` and the `Full suite` time are proved before Task 4. A failing check, a missing `gcc` or a timed step over 240 s stops the work for the owner. |
| D8 | The phone run uses the **Galaxy A51** only (owner). `com.zodiann.app.devicetest` may be uninstalled from it after its identity is verified; nothing else is removed, and the Galaxy S22 Ultra gets no command at all (owner). |
| D9 | The host library is compiled **once** per run of the cross-check test, to bring the `Full suite` step back under 240 s (owner, after the final CI run took 248.7 s). The budget, the workflow and what the test judges are unchanged (Task 6). |

## Measured while planning (host trial, all 64 instants; the implementation must reproduce them)

| Check | Result |
|---|---|
| Matched run against JPL Horizons, worst per body (″) | Sun 0.243, Moon 0.243, Mercury 0.243, Venus 0.242, Mars 0.243, Jupiter 0.228, Saturn 0.252, Uranus 0.560, Neptune 0.198, Pluto 0.246 |
| Ten-body rows equal to a run with no data files | 0 of 640 (every value comes from the files) |
| Default minus matched, against speed × (delta T − offset), worst (″) | 0.00006 |
| Default run over 1″ | 39 rows: Moon 20 (from 2040, up to 15.02″), Mercury 7 (from 2080), Venus 7 (from 2090), Sun 5 (from 2099-12-31T23:59:59Z) |
| Astrolog mean-equinox node against `swiss_mean_node.json`, worst (″) | 0.0000018 |
| App formula against Astrolog mean-equinox node, worst (″) | 7.8 (limit 36) |
| Nutation split against the four-term series, worst (″) | 0.19 |
| App node against Astrolog default frame | 0.31″ to 25.2″; 60 of 64 over 1″ |

Not measured in the trial: the adapter against the matched run (the headline `Full suite` figure). The trial compared Astrolog with Horizons, not with the adapter.

Facts about Astrolog from its v8.00 source and the trial:

- It bundles Swiss Ephemeris **2.10.03**, the app's version, and calls it with `SEFLG_SWIEPH | SEFLG_SPEED`. Its `sepl_18` / `semo_18` files are also based on DE441 but are different files (generated 2026-04-14; the app's 2026-05-26). **ACC-3 therefore checks the app's settings, adapter and node, and that the adapter asks at the dataset's time; it checks neither the astronomy nor the time conversion.** ACC-1 (Horizons) covers the astronomy; `horizons_reference_time_test.dart` covers the conversion.
- **It falls back to the built-in Moshier ephemeris silently, with exit code 0,** when it cannot read its data files. This happened from a long folder path (it warns "Swiss Ephemeris file path longer than 255 characters") and from a folder without files (no warning at all).
- `-sd =b0 =b1` prints longitudes with 11 decimals.

## Review Focus

1. Astrolog silently not reading its data files (long path, missing folder): the generator compares with a no-files run and refuses (Task 1).
2. Astrolog exiting 0 with a partial or all-zero listing after a wrong switch: the parser refuses (Task 1).
3. Settings changed from outside: an `ASTROLOG` / `ASTR*` environment variable or an edited `astrolog.as` is refused (Task 1).
4. The host-built library falling back in CI: every row must be an adapter success, and a run with an empty data folder must be refused row by row (Task 3).
5. A difference across 0°/360° read as 360°: each suite's difference helper is tested at the wrap (Tasks 2, 3 and 4).

## File Map

| File | Change | Responsibility |
|---|---|---|
| `packages/ephemeris_swiss/tool/astrolog/astrolog.dart` | create | switches, parser, guards, fixture and copy builders (pure Dart) |
| `packages/ephemeris_swiss/tool/gen_astrolog_reference.dart` | create | manual generator: runs the program, writes the JSON |
| `packages/ephemeris_swiss/tool/gen_astrolog_copy.dart` | create | writes the device test's constant copy |
| `packages/ephemeris_swiss/tool/calc_grid.c` | create | host calculator for the adapter's calls |
| `packages/ephemeris_swiss/test/astrolog_tool_test.dart` | create | the tool's rules, with a fake runner |
| `packages/ephemeris_swiss/test/support/host_swiss_source.dart` | create | the adapter over the host-compiled library |
| `packages/ephemeris_swiss/tool/horizons/swiss_host.dart`, `test/horizons_fetch_test.dart` | modify (Task 6) | compile once, run many times |
| `packages/ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart` | create | ACC-3, ten bodies, CI |
| `packages/ephemeris_swiss/pubspec.yaml`, `hook/build.dart` | modify | dev dependency; comment |
| `packages/astro_core/test/fixtures/astrolog_reference.json` | create (generated) | Astrolog's output |
| `packages/astro_core/test/accuracy/astrolog_reference_test.dart` | create | fixture integrity and the node, in `Core` |
| `apps/astro_mobile/integration_test/astrolog_reference.dart` | create (generated) | constant copy |
| `apps/astro_mobile/integration_test/astrolog_cross_check_test.dart` | create | ACC-3 on the phone |
| `apps/astro_mobile/test/astrolog_reference_match_test.dart` | create | copy equals fixture |
| `docs/decisions/ZOD-TST-006-astrolog-cross-check.md` | create | settings, results, explanations, limits |
| `docs/ci.md`, `docs/decisions/ZOD-EPH-002-time-scale.md`, task files, `TASKS.md`, `PROGRESS.md` | modify | records |

Tasks are sequential in one session; none justifies a subagent.

---

### Task 1: The Astrolog tool

**Files:** create `tool/astrolog/astrolog.dart`, `tool/gen_astrolog_reference.dart`, `test/astrolog_tool_test.dart` (all under `packages/ephemeris_swiss`); modify its `pubspec.yaml`.

**Interfaces (produces, in `tool/astrolog/astrolog.dart`):**

```dart
const astrologVersion = '8.00';
const astrologArchiveUrl = 'https://www.astrolog.org/ftp/ast80cli.zip';
const astrologArchiveSha256 =
    '0f35b75b002a20aeea71554cc096f105febba5c73a7fa495b11a6b59af38d6d8';
const astrologFileSha256 = <String, String>{
  'astrolog.exe':
      '80b30f757434d2884a354e2ee12c1b56802816ef1e1613291e84027581d4c811',
  'astrolog.as':
      '682399329ce42e4f0f75218b7aaedb0705a3293f9f8133cf87c0dd2226b3469d',
  'ephem/sepl_18.se1':
      '20aa1c1d68d98895493aef8a4d67d596823309d55078f6d7a9bdbe0d0c7e8d80',
  'ephem/semo_18.se1':
      '1aca59fbd7f73d3882768a847890304261051c5ed965b952b4c9d7c5951833a4',
};

enum AstrologRun { matched, userDefault, meanEquinoxNode }

/// The full argument list of [run] at [julianDay].
List<String> astrologArguments(AstrologRun run, String julianDay);

/// Keys: `Body` names `sun` … `pluto` and `node`. Throws [FormatException].
Map<String, ({double degrees, double speed})> parseAstrologListing(String output);

/// Runs Astrolog and returns its standard output. [withDataFiles] false runs a
/// copy of the program and settings in a folder without ephemeris files.
typedef AstrologRunner =
    String Function(List<String> arguments, {required bool withDataFiles});

/// Throws [StateError], comparing names case-insensitively, for a variable
/// starting with ASTR or named SE_EPHE_PATH (it overrides the library's path).
void checkAstrologEnvironment(Map<String, String> environment);

/// Throws [StateError] unless [archive] and the files under [directory] named
/// in [fileSha256] have those SHA-256, or if `swe_deltat.txt`, `sedeltat.txt`
/// or `seleapsec.txt` (read by the library from its data path) is anywhere
/// under [directory]. The generator passes no pins, so the constants apply.
void checkAstrologFiles(
  File archive,
  Directory directory, {
  String archiveSha256 = astrologArchiveSha256,
  Map<String, String> fileSha256 = astrologFileSha256,
});

Map<String, Object?> buildAstrologReference({
  required Map<String, Object?> horizons,
  required AstrologRunner run,
  required String generatedOn,
});
```

**Switches (exact order):**

- `matched`: `-qj <jd> -Yz0 0 -sd =b0 =b1 _s _Yn _YT _YV _Yn0 -R0 -R Sun Moo Mer Ven Mar Jup Sat Ura Nep Plu Nor -v`
- `userDefault`: the same without `-Yz0 0`
- `meanEquinoxNode`: the same as `matched` with `=Yn0` in place of `_Yn0`

(`_s` tropical, `_Yn` mean node, `_YT` apparent, `_YV` geocentric, `_Yn0` nutation on.)

**Parser rules:** the output must hold a line starting `Astrolog 8.00:` and must not contain `Swiss Ephemeris` (the library's warnings). A body row matches `^(Sun |Moon|Merc|Venu|Mars|Jupi|Satu|Uran|Nept|Plut|Nort):`; the longitude is the first number after the colon, the speed the second-to-last whitespace token. All eleven rows exactly once, each longitude in [0, 360), and no row with longitude and speed both zero.

**`buildAstrologReference`:** instants in the dataset's order (one per `utc`); `jdTt` is the dataset's string; `jdUt = julianDayUt(utc).toStringAsFixed(9)`. Runs per instant: `matched` (with `jdTt`), `userDefault` (with `jdUt`), `meanEquinoxNode` (with `jdTt`), and `matched` with `withDataFiles: false`. It throws [StateError] naming body and instant if any of the ten bodies of `matched` is within 1e-9° of the no-files value. Document shape:

```json
{"version": 1, "referenceDatesVersion": 2, "horizonsDatasetVersion": 1,
 "generatedOn": "YYYY-MM-DD", "toleranceArcseconds": 1,
 "astrolog": {"version": "8.00", "archiveUrl": "…", "archiveSha256": "…",
              "fileSha256": {"…": "…"}, "swissEphemeris": "2.10.03"},
 "runs": {"matched": ["-qj", "<jdTt>", "…"], "userDefault": ["-qj", "<jdUt>", "…"],
          "meanEquinoxNode": ["-qj", "<jdTt>", "…"]},
 "entries": [{"body": "sun", "utc": "…", "jdTt": "…", "jdUt": "…",
              "matchedDegrees": 0, "matchedSpeedDegreesPerDay": 0, "defaultDegrees": 0}],
 "node": [{"utc": "…", "jdTt": "…", "jdUt": "…", "matchedDegrees": 0,
           "meanEquinoxDegrees": 0, "defaultDegrees": 0}]}
```

- [x] **Step 1: Write the failing tests** in `test/astrolog_tool_test.dart`. The sample listing is the program's output, with its files, for the `matched` switches at `2451545.000742870` (J2000 UTC as TT; join with `\r\n`):

```text
Astrolog 8.00: Sat Jan  1, 2000 12:01:04.183pm (ST 0:00W) 122.333055557W 47.609722224N
Body  Location       Ret. Latitude     Rul.      House  Rul. Velocity  Lat-Velocity

Sun : 280.36892285922   +0.00022735345 (-) [ 2nd house] [-] +1.0194342 -0.0000006
Moon: 223.32380084743   +5.17073980690 (f) [12th house] [-] +12.021303 -0.1780413
Merc: 271.88928344163   -0.99482901962 (-) [ 2nd house] [-] +1.5562581 -0.0974916
Venu: 241.56579335148   +2.06634893255 (-) [ 1st house] [d] +1.2090430 -0.0280739
Mars: 327.96330571344   -1.06778539029 (-) [ 3rd house] [-] +0.7756740 +0.0124757
Jupi:  25.25308734645   -1.26218782757 (-) [ 5th house] [-] +0.0407612 +0.0051735
Satu:  40.39566341323 R -2.44485470998 (-) [ 6th house] [-] -0.0199451 +0.0047433
Uran: 314.80918792927   -0.65833486050 (R) [ 3rd house] [-] +0.0503435 +0.0002500
Nept: 303.19301337154   +0.23499184316 (-) [ 3rd house] [-] +0.0355701 -0.0002237
Plut: 251.45477943973   +10.8552317111 (-) [ 1st house] [-] +0.0351529 +0.0014674
Nort: 125.04064583901 R +0.00000000000 (d) [ 9th house] [f] -0.0529518 +0.0000000
```

| Test | Assertions |
|---|---|
| `reads the eleven rows of a listing` | 11 keys; `sun` = (280.36892285922, 1.0194342); `jupiter` = (25.25308734645, 0.0407612); `saturn` speed −0.0199451; `node` = (125.04064583901, −0.0529518) |
| `refuses a listing with a missing, repeated or zero row, another version, or a warning` | `FormatException` for: Pluto's line removed; Sun's line doubled; Moon's row `Moon:   0.00000000000   +0.00000000000 (-) [ 4th house] [R] +0.0000000 +0.0000000`; header `Astrolog 7.80:`; the line `Swiss Ephemeris file path longer than 255 characters, so truncated.` prefixed |
| `the switches of each run` | the three lists equal the literals above for `jd` `2451545.0` |
| `refuses an environment that changes Astrolog` | throws for `{'ASTROLOG': 'x'}`, `{'Astr800': 'x'}`, `{'SE_EPHE_PATH': 'x'}`; passes for `{'PATH': 'x'}` |
| `refuses a file that is not the pinned one` | temp archive and four temp files, expected hashes computed in the test: passes; wrong archive bytes: `StateError` naming the archive; each of the four files altered in turn (`astrolog.as` among them): `StateError` naming that file; one file missing: `StateError` naming it; a `sedeltat.txt` added under `ephem/`: `StateError` naming it; with the default pins the temp files are refused |
| `builds one row per body and instant from the four runs` | two-instant fake dataset; the fake runner answers with the sample, shifting every longitude by a different amount per run (matched 0, default 0.001, mean-equinox 0.002, no files 0.0001); checks call order, the julian day given to each run, 20 entries, 2 node rows, that each fixture field carries its own run's value, `jdUt` of `2000-01-01T12:00:00Z` = `2451545.000000000` |
| `refuses a run that did not read its data files` | fake runner returning the same text with and without files → `StateError` containing `data files` |

- [x] **Step 2:** `(cd packages/ephemeris_swiss && dart test test/astrolog_tool_test.dart)`. Expected: compile failure, `astrolog.dart` does not exist.
- [x] **Step 3: Implement** the library; add `crypto: ^3.0.8` under `dev_dependencies` (comment: `ZOD-TST-006: the generator checks the Astrolog download`); `flutter pub get && git checkout -- packages/shared_ui/lib/l10n`.
- [x] **Step 4: Write the generator** `tool/gen_astrolog_reference.dart`, `main(List<String> args)` taking `<ast80cli.zip> <extracted folder>`. It calls both checks, starts `<folder>/astrolog.exe` with `workingDirectory: folder` (a non-zero exit throws), makes the no-files copy (`astrolog.exe`, `astrolog.as`) in `Directory.systemTemp.createTempSync('al')` (the no-files run's `workingDirectory` is that folder) and deletes it at the end, reads `../astro_core/test/fixtures/horizons_reference.json`, and writes `astrolog_reference.json` beside it with two-space indent and a final newline. Its header comment gives the PowerShell steps: `$d="$env:TEMP\zal"` (new, empty, short), `curl.exe -o "$d.zip" <url>`, `Expand-Archive "$d.zip" $d`, then the `dart run` line; it states that Windows is required and why the folder must be short.
- [x] **Step 5:** the tests pass (7); `dart analyze --fatal-infos packages/ephemeris_swiss` and `dart format --output=none --set-exit-if-changed packages/ephemeris_swiss` exit 0; `dart test test/architecture` passes.
- [x] **Step 6: Commit** `test(ZOD-TST-006): add the Astrolog reference tool`.

---

### Task 2: The fixture, and its checks in `Core`

**Files:** create `packages/astro_core/test/accuracy/astrolog_reference_test.dart` and (generated) `packages/astro_core/test/fixtures/astrolog_reference.json`.

**Interfaces:** consumes the Task 1 generator and document shape. The test imports from production code only `meanAscendingNodeAt` (`show`); it reads `reference_dates.json`, `horizons_reference.json`, `swiss_mean_node.json` and the new fixture; angle, Julian-day and nutation helpers are test-local.

Nutation helper (arcseconds; Meeus, *Astronomical Algorithms*, ch. 22, low-accuracy form), `T = (jdTt − 2451545.0) / 36525`:

```text
Ω  = 125.04452 − 1934.136261·T
L  = 280.4665  + 36000.7698·T
L' = 218.3165  + 481267.8813·T
Δψ = −17.20 sin Ω − 1.32 sin 2L − 0.23 sin 2L' + 0.21 sin 2Ω
```

- [x] **Step 1: Write the failing tests**

| Test | Assertions |
|---|---|
| `a signed difference wraps at 0 degrees` | helper (359.9999 → 0.0001) = +0.72″, reverse −0.72″ |
| `provenance` | version 1, `referenceDatesVersion` equal to the date file's, `horizonsDatasetVersion` equal to the dataset's, tolerance 1, version `8.00`, Swiss `2.10.03`, the five SHA-256 literals of Task 1, and the three switch lists (`-Yz0` in `matched` and `meanEquinoxNode` only; `=Yn0` in `meanEquinoxNode` only) |
| `every body at every shared instant, at the dataset's time` | 640 distinct (body, utc), 10 bodies × the 64 dates; each `jdTt` equals the dataset row's; `jdUt` equals the test-local Julian day to 9 decimals; 64 node rows over the same dates |
| `ACC-3: the matched run is within 1 arcsecond of Horizons` | all 640; prints the worst per body |
| `ACC-3 node: Astrolog without nutation is the Swiss mean node` | 64 rows within 0.001″ of `meanNodeDegrees`; prints the worst value and instant |
| `ACC-3 node: the app formula is within 0.01 degrees of it` | `meanAscendingNodeAt(utc)` within 36″ of `meanEquinoxDegrees`; prints the worst value and instant |
| `ACC-3 node: the rest of the gap is nutation` | `matched − meanEquinox` within 1″ of Δψ; prints the worst value and instant |
| `ACC-3 node: 60 of 64 instants differ by more than 1 arcsecond` | count of rows where the magnitude of the signed difference app − `matchedDegrees` exceeds 1″ is 60 (both signs occur); the largest magnitude is below 36″ + 20″; prints the range of magnitudes |
| `ACC-3 node: the default run is the matched run to 1 arcsecond` | 64 rows |

- [x] **Step 2:** `(cd packages/astro_core && dart test test/accuracy/astrolog_reference_test.dart)`. Expected: failures, the fixture does not exist.
- [x] **Step 3: Generate.** Follow the generator header (download into `$env:TEMP\zal`, hashes checked), then, in PowerShell from `packages/ephemeris_swiss`, `fvm dart run tool/gen_astrolog_reference.dart "$env:TEMP\zal.zip" "$env:TEMP\zal"`. Expected: it reports 640 entries and 64 node rows. If the site no longer serves the pinned file, **stop and ask**; do not repin.
- [x] **Step 4:** the tests pass (9) and the printed figures match "Measured while planning". Then `git add packages/astro_core/test/fixtures/astrolog_reference.json`, run the generator a second time and run `git diff --exit-code -- packages/astro_core/test/fixtures/astrolog_reference.json`. Expected: exit 0 on the same day; on another day only the `generatedOn` line differs.
- [x] **Step 5: Fault proofs**, each applied alone, observed failing, then restored: one Moon `matchedDegrees` + 0.0006 → the Horizons test; one `meanEquinoxDegrees` + 0.000001 → the Swiss-node test; one node `matchedDegrees` + 0.0006 → the nutation test. Restore each with `git checkout -- packages/astro_core/test/fixtures/astrolog_reference.json` (the staged copy), then `git diff --exit-code` on it exits 0. Production mutation: `meanNodeEpochLongitude` + 0.02 → the app-formula test; restore with `git checkout`. List the proofs in the commit message.
- [x] **Step 6: Commit** `test(ZOD-TST-006): add the Astrolog reference and its core checks`.

---

### Task 3: The app adapter against Astrolog in `Full suite`

**Files:** create `tool/calc_grid.c`, `test/support/host_swiss_source.dart`, `test/accuracy/astrolog_cross_check_test.dart`; modify the header comment of `hook/build.dart` (all under `packages/ephemeris_swiss`).

**Interfaces:**

- Consumes: `runSwissHostTool` and `libraryDeltaTSeconds` (`tool/horizons/swiss_host.dart`), `SwissEphemeris`, `SwissCalculationSource`, `SwissCalcResult`, `julianDayUt`, and the Task 2 fixture.
- `calc_grid.c`: `calc_grid <data dir> (<ut|tt> <julian day> <body> <flags>)...`; one line per request, `<longitude %.17g> <speed %.17g> <returned flags>|<serr with newlines replaced by spaces>`; `ut` calls `swe_calc_ut`, `tt` calls `swe_calc`; a negative return exits 1 with the text on stderr; a malformed argument list exits 2. A warning is not an exit: the adapter judges it.
- `host_swiss_source.dart`:

```dart
/// The app's [SwissEphemeris] over the host-compiled library: a first pass
/// records the adapter's calls, one run of calc_grid answers them, a second
/// pass replays the answers.
({
  Map<(Body, DateTime), EphemerisResult> results,
  Map<(Body, DateTime), ({String kind, double julianDay, int body, int flags})>
  requests, // what the adapter asked the library, kind 'ut' or 'tt'
}) hostAdapterPositions(
  Uri packageRoot,
  List<DateTime> instants,
  Iterable<Body> bodies, {
  String? dataDirectory, // default: <packageRoot>/assets/ephe
});
```

It throws [StateError] if `SE_EPHE_PATH` is set. The test file carries `@Timeout(Duration(minutes: 3))` (it compiles the library), in `setUpAll` first prints the output of `gcc -dumpmachine` and the first line of `gcc --version` (so a CI log shows what built the library, also when the compile fails), then computes the adapter results and the delta T once, and imports the code under test with `show`. Julian days cross as Dart's `double.toString()` (exact round trip). All requests go in one process: 640 × about 32 characters stays under the Windows 32,767-character command line.

- [x] **Step 1: Write the failing tests**

| Test | Assertions |
|---|---|
| `a signed difference wraps at 0 degrees` | as Task 2 |
| `the adapter asks the library at the fixture's times` | 640 requests; from 1972-01-01 `kind` is `tt` and `(julianDay − double.parse(jdTt)).abs() <= 1e-8`; before 1972 `kind` is `ut` and `julianDay.toStringAsFixed(9) == jdUt`; `flags` 258; body ids 0 to 9 from a literal table; before 1972 also `(julianDay + deltaT / 86400 − double.parse(jdTt)).abs() <= 1e-8`, with `deltaT` the `libraryDeltaTSeconds` value computed in `setUpAll` |
| `ACC-3: the adapter within 1 arcsecond of Astrolog at the same TT` | 640 results, all `EphemerisSuccess`; each within the fixture's `toleranceArcseconds` (asserted equal to 1) of `matchedDegrees`; prints the worst per body |
| `ACC-3: Astrolog's default run differs only by its time convention` | for all 640, `signed(default − matched)` within 0.01″ of `matchedSpeed × (deltaT − ttMinusUtSeconds) / 86400 × 3600`, `deltaT` from `libraryDeltaTSeconds` at the 64 instants, `ttMinusUtSeconds` from the Horizons dataset; prints the worst residual, body and instant |
| `ACC-3: the default rows over 1 arcsecond are exactly the explained ones` | prints the body, instant and difference in arcseconds of every row above 0.9″ in magnitude, marked over or under 1″, then asserts that the set of `(body, utc)` whose signed difference default − adapter exceeds 1″ in magnitude equals the literal below (39) |
| `without data files the adapter refuses every row` | `dataDirectory` an empty temp folder, instant `2000-01-01T12:00:00Z`: ten `OutOfCoveredRange` |

The literal (each line `body: instants`; its comment cites the record):

```text
moon (20):   2040-01-01T00:00:00Z 2045-01-01T00:00:00Z 2049-05-11T00:00:00Z 2050-01-01T00:00:00Z
             2055-01-01T00:00:00Z 2060-01-01T00:00:00Z 2061-07-28T18:30:00Z 2065-01-01T00:00:00Z
             2070-01-01T00:00:00Z 2075-01-01T00:00:00Z 2080-01-01T00:00:00Z 2085-01-01T00:00:00Z
             2090-01-01T00:00:00Z 2095-01-01T00:00:00Z 2099-12-31T23:59:59Z 2100-01-01T00:00:00Z
             2100-01-01T12:00:00Z 2100-07-01T00:00:00Z 2100-12-31T00:00:00Z 2100-12-31T23:59:59Z
mercury (7): 2080-01-01T00:00:00Z 2085-01-01T00:00:00Z 2099-12-31T23:59:59Z 2100-01-01T00:00:00Z
             2100-01-01T12:00:00Z 2100-12-31T00:00:00Z 2100-12-31T23:59:59Z
venus (7):   2090-01-01T00:00:00Z 2095-01-01T00:00:00Z 2099-12-31T23:59:59Z 2100-01-01T00:00:00Z
             2100-01-01T12:00:00Z 2100-12-31T00:00:00Z 2100-12-31T23:59:59Z
sun (5):     2099-12-31T23:59:59Z 2100-01-01T00:00:00Z 2100-01-01T12:00:00Z 2100-12-31T00:00:00Z
             2100-12-31T23:59:59Z
```

- [x] **Step 2:** `(cd packages/ephemeris_swiss && dart test test/accuracy/astrolog_cross_check_test.dart)`. Expected: compile failure, the support file does not exist.
- [x] **Step 3: Implement** `calc_grid.c` and the support file. Replace the two stale statements in the hook comment ("so host tests never need a C toolchain" and "`windows-latest` would otherwise pay a C build on every run") with true ones: the hook builds nothing for the host; `test/accuracy/astrolog_cross_check_test.dart` compiles the source itself, needs `gcc`, and runs on `windows-latest` on every run.
- [x] **Step 4:** the tests pass (6); record the file's run time. No test is skipped when `gcc` is missing: it fails.
- [x] **Step 5: Fault proofs**, each alone, observed, restored: one Moon `matchedDegrees` + 0.0006 → the 1″ gate (and the explanation test); one `defaultDegrees` + 0.00001 → the explanation test; one instant removed from the literal → the pinned-set test; `calc_grid.c` calling `swe_calc_ut` for `tt` → the 1″ gate. Production mutations, each alone, observed, restored with `git checkout`: `swissAdapterFlags` with `| 64` (no nutation) → the 1″ gate; the Neptune and Pluto ids swapped in `swissBodyIds` → the 1″ gate; the TT branch of `calculateSwissBody` using `julianDayUt(utc)` → the 1″ gate; the same branch adding one extra second → the time test; `!result.usedSwissEphemerisFiles` removed from `SwissEphemeris.position` → the empty-folder test. List the proofs in the commit message.
- [x] **Step 6:** package analyze and format exit 0; `fvm.bat dart run melos run lint` exit 0.
- [x] **Step 7: Commit** `test(ZOD-TST-006): compare the Swiss adapter with Astrolog on the host`.
- [x] **Step 8: Early CI check (D7).** Confirm the branch is not `main` and the tree is clean. Scan `git log -p origin/main..HEAD`, in a Git Bash call that first runs `export PATH="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/platform-tools:$PATH"`, with `grep -cF -e` (never `-i`) for: each serial listed by `adb devices -l` (a server query, as in Task 4 Step 7) or held in local uncommitted notes; and `Users/<name>`, `Users\<name>` and `Users\\<name>`, each in single quotes, `<name>` being the user-profile folder (these cover the `C:\`, JSON-escaped, `C:/`, `/c/` and `file:///C:/` forms; real values typed at run time, never committed). First check each path pattern: it counts 1 on a sample line holding that form, piped to the same `grep`. Report how many serials were searched; an `adb` that does not run, or no serial from either source, stops the step. Locate every hit with `grep -nF`; a hit on an added line or in a commit message stops the push. `git push -u origin task/ZOD-TST-006-astrolog-cross-check`, then `gh pr create --draft --base main` with a title naming ZOD-TST-006 and a body saying the work is partial: Tasks 1 to 3 of this plan, not for merge. Wait for the run (`gh pr checks --watch`; if it reports no checks yet, run it again, that is not a failing check). Take the run id from `gh run list --branch task/ZOD-TST-006-astrolog-cross-check --event pull_request --limit 1 --json databaseId,headSha` (`headSha` must equal `git rev-parse HEAD`), then read `gh run view <run id> --log`: `grep -F 'full-suite,'` prints `full-suite,<seconds>,0` with seconds at most 240, and `grep -F '[ephemeris_swiss]: '` shows the `(setUpAll)` output with the two compiler lines, the six test names of `astrolog_cross_check_test.dart` and their printed values. A passing check alone does not prove the time: the budget only warns. Expected: `Core`, `Lint` and `Full suite` pass; the `Full suite` log shows the two compiler lines, the six tests of `astrolog_cross_check_test.dart` and a `full-suite` timed step of at most 240 s. Report the compiler, the timed step and the test's printed worst values. Anything else stops the work for the owner: no skip, no moved test, no changed workflow. Record the PR link in `PROGRESS.md` → Git State and commit it locally (`docs(ZOD-TST-006): record PR link`); it is pushed with the final records.

---

### Task 4: The comparison on the phone

**Files:** create `tool/gen_astrolog_copy.dart` (in `packages/ephemeris_swiss`), `apps/astro_mobile/integration_test/astrolog_reference.dart` (generated), `apps/astro_mobile/integration_test/astrolog_cross_check_test.dart`, `apps/astro_mobile/test/astrolog_reference_match_test.dart`; add `String astrologCopySource(Map<String, Object?> reference)` to the tool library.

**Interfaces (the copy):** `const int astrologReferenceVersion`, `const double astrologToleranceArcseconds`, `typedef AstrologReference = ({String body, String utc, double longitudeDegrees});`, `const List<AstrologReference> astrologReference` (the matched longitudes, fixture order). Header: generated, by which tool, from which fixture, kept equal by which test.

- [x] **Step 1: Write the failing match test**, on the pattern of `horizons_reference_match_test.dart`: version and tolerance equal; 640 rows equal field by field.
- [x] **Step 2:** `(cd apps/astro_mobile && flutter test test/astrolog_reference_match_test.dart)`. Expected: compile failure.
- [x] **Step 3:** implement the builder and the generator; run `(cd packages/ephemeris_swiss && fvm.bat dart run tool/gen_astrolog_copy.dart)`, then `fvm.bat dart format apps/astro_mobile/integration_test/astrolog_reference.dart`. The match test passes.
- [x] **Step 4: Write the device test**, on the pattern of `swiss_ephemeris_accuracy_test.dart` (`installTestSwissData`, bare `SwissEphemeris(source: NativeSwissCalculationSource(binding))`): `the comparison itself` (1.01″ over, 0.99″ under, wrap at 0°); `ACC-3: the adapter on this device within 1 arcsecond of Astrolog at the same TT` (every result a success, 10 bodies, 640 rows, none over `astrologToleranceArcseconds` = 1; prints the worst per body).
- [x] **Step 5:** root lint exit 0. Then, from the repository root, in one Git Bash call: `export PATH="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/build-tools/36.0.0:$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/platform-tools:$PATH" && (cd apps/astro_mobile && fvm.bat flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/astrolog_cross_check_test.dart && aapt2 dump packagename build/app/outputs/flutter-apk/app-debug.apk)`. Expected: the build succeeds and `aapt2` prints `com.zodiann.app.devicetest`. If the generated files in `packages/shared_ui/lib/l10n/` show as deleted, restore them from the repository root with `git checkout -- packages/shared_ui/lib/l10n`.
- [x] **Step 6: Commit** `test(ZOD-TST-006): compare the device adapter with Astrolog`.
- [x] **Step 7: Phone run** on the Galaxy A51 only (D8), no emulator, following [the CRS-002 design](../superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md), "Phone testing: no data loss", steps 3 to 10, with this APK and the one D8 exception below; never `flutter test -d`. Every `adb` command carries `-s <device id>` of the A51 (never `-d`, never without `-s`; `adb devices -l` and the server queries are the only exceptions) and needs the same `PATH` export in the same shell call. **Identify first:** take the serial from the `adb devices -l` line showing `model:SM_A515F`; never query another serial to find it, and run no `flutter devices`, `flutter doctor` or IDE device service while the S22 Ultra is attached. Then `adb -s <device id> shell getprop ro.product.model` prints `SM-A515F`; record `ro.build.version.release`, `ro.build.version.sdk` and `ro.product.cpu.abi`. Any other model stops the run. Then the step 4 read-only checks. If `com.zodiann.app.devicetest` is present, remove it with the model check repeated in the same shell call (output piped through `tr -d '\r'` and compared exactly), and only when it matches: `adb -s <device id> uninstall com.zodiann.app.devicetest`. This removal is the only exception, to step 4 (a present test app does not stop this run) and to step 8 (`adb uninstall`); every other rule in those steps applies. No other package is uninstalled, `com.zodiann.app` is never touched, and no data is cleared. Confirm the test app is absent for every user before installing; if it is not, stop. Before `am start`, ask the owner to keep the A51 screen on (change no device setting). Expected: 2 of 2 pass. The test app stays installed afterwards. The D8 removal covers the build present before this run; a rerun that finds this run's own test app asks the owner before removing it (step 9). Keep the log in the scratchpad, never committed; record model, Android version, API level, ABI, code head and the worst values. If the A51 is not available, record the task as In Progress and report it; do not use another phone.

---

### Task 5: Record, verify, finish

- [x] **Step 1: Write** `docs/decisions/ZOD-TST-006-astrolog-cross-check.md` with: (1) what ran: version, URL, hashes, the three switch lists, how to regenerate; (2) results: measured worst per body on host and phone; (3) **explained gaps**: (a) default time convention: Astrolog reads civil time as UT and adds the library's delta T, the app uses published leap seconds from 1972; the 39 rows with their values, taken from a run of the Task 3 test; (b) node: nutation (true against mean equinox) plus the specification's formula against the library's mean node; range and count; (4) limits: same library and DE441 lineage, so not an independent check of the astronomy; different data-file builds; the silent Moshier fallback; the CI side is the host-built source, not the Android build; 64 instants only; the matched TT is the app's own conversion, and the 1″ gate alone resolves time only to about 2 s (Moon about 0.5″ per second); some rows lie close to 1″ (planning estimate: Sun 2099-12-31T23:59:59Z 1.019″ over, Sun 2100-07-01 0.963″ under, Venus 2090 1.026″ over; quote the measured values); (5) for the owner: astrology tools such as Astrolog show the mean node with nutation, the app shows the specification's mean-equinox formula, so they can differ by up to 26.3″ (daily sweep 1900 to 2100, ZOD-TST-001 design section 7; 25.2″ at the 64 shared instants) and near a degree boundary show a different degree. The mean equinox is the confirmed frame of the formula (ZOD-TST-001 D6). A known difference; nothing changed and no task is opened.
- [x] **Step 2:** in `docs/decisions/ZOD-EPH-002-time-scale.md`, below section 7's table, add a dated update: the ZOD-TST-006 row is checked (Astrolog treats civil time as UT; see the new record). In `docs/ci.md`: `Full suite` now needs `gcc` on `PATH` for one test, with the measured test time.
- [x] **Step 3: Verify**, one command at a time, each exit 0, counts recorded: `fvm.bat dart run melos run lint`; `fvm.bat dart test test/architecture`; `fvm.bat dart run melos exec --concurrency=1 --dir-exists=test --no-flutter -- dart test`; `fvm.bat dart run melos exec --concurrency=1 --dir-exists=test --flutter -- flutter test --concurrency=2`. After an interruption, run only the unrun packages. `git diff --stat main -- '*/lib/**' native` is empty.
- [x] **Step 4: Independent whole-branch code review** by a fresh reviewer (`superpowers:requesting-code-review`), implementation only; fix important findings test-first.
- [x] **Step 5:** task file (criteria ticked with evidence: criterion 1 = `Core` fixture and node checks plus the `Full suite` comparison; criterion 2 = the record and the three explanation tests), status in the task file and `TASKS.md`, a `PROGRESS.md` entry, a `PROGRESS.md` → Blockers device-apps update (which test build the A51 now holds, which one was removed under D8, and that the S22 Ultra was not touched), decisions D1 to D4 in the task file's Notes and under `PROGRESS.md` → Technical Decisions (the decisions only), the rerun convention ("regenerate the fixture (Windows, the pinned download) and the device copy after a change to `reference_dates.json`, the Horizons dataset's instants or `jdTt`, a leap-table change among them, or the pin; rerun the host suite and the phone test after a change to the adapter, its flags, the data files, the vendored library or the time conversion; a node formula change needs only `Core`; `Full suite` and a local `melos run test` need `gcc`"), and a note in ZOD-TST-017: the ten-body ACC-3 runs in `Full suite` (needs `gcc`), the node part also in `Core`, the Android library only on a phone.
- [ ] **Step 6:** commit, run the scan of Task 3 Step 8 (same `PATH` export, patterns, checks and stop rule; the A51 serial of Task 4 Step 7 among the serials), push to the draft PR of Task 3, replace its partial-work description with the final one (it stays a draft; no merge), and **wait on `gh pr checks --watch`** (rerun it if no checks are reported yet) and read the timed step from the log of the run for the pushed head, as in Task 3 Step 8 (`full-suite,<seconds>,0`, at most 240; a passing check alone does not prove it): `Full suite` must pass on `windows-latest` and its timed step stay within 240 s. If `gcc` is not found there or the budget is exceeded, stop and report; do not skip or move the test without the owner. Run on `52df4c8` (run 46655882383): checks passed, step 248.7 s, stopped. Superseded by Task 6 Steps 9 and 10; do not run again.

---

### Task 6: Compile the host library once (D9)

**Why.** The final CI run at `52df4c8` (run 46655882383) passed every check, but its `full-suite` step took 248.7 s of 240 s. `melos run test` runs the pure-Dart packages before the Flutter packages, and `ephemeris_swiss`, which compiled the library three times (adapter positions, delta T, empty folder), had become the last of the first group: it ended about 25 s (run 46650110192, 195.3 s) and about 35 s (the final run) after the next package. The same step ranged 135.6 to 234.7 s over 14 earlier runs.

**Files** (under `packages/ephemeris_swiss`): modify `tool/horizons/swiss_host.dart`, `tool/calc_grid.c`, `test/support/host_swiss_source.dart`, `test/accuracy/astrolog_cross_check_test.dart`, `test/horizons_fetch_test.dart` (new tests only). `hook/build.dart` is unchanged (its header stays true). No change under any `lib/` or `native/`, to a fixture, a tolerance, the pinned rows, the workflow, the budget or a device test.

**SDK.** In this task, including the commands it takes from Task 3 Step 8, a bare `dart` means `"$HOME/fvm/versions/3.50.0/bin/dart"` (the pinned SDK), replacing the Global Constraints definition: never `fvm.bat` (on this machine it has returned 0 for failed commands) and never the one on `PATH`.

**Interfaces:**

```dart
// tool/horizons/swiss_host.dart
/// A host tool compiled once.
final class SwissHostTool {
  /// The non-empty output lines, trimmed. Throws [StateError] on a non-zero exit.
  List<String> run(List<String> arguments);
  /// Removes the build folder.
  void delete();
}

/// Throws [StateError] if compiling exits non-zero; leaves no build folder then,
/// or when the process runner throws (for example `gcc` cannot start).
SwissHostTool compileSwissHostTool(Uri packageRoot, String cFileName, {ProcessRunner run = Process.runSync});
```

`runSwissHostTool` becomes compile, run, delete (in `finally`); its signature, compiler flags, source list, call order and errors are unchanged, so its existing tests are not edited. `libraryDeltaTSeconds` and `tt_grid.c` are unchanged (the Horizons tools use them).

- `calc_grid.c` accepts a third kind, `dt`: `dt <julian day UT> 0 <flags>` calls `swe_deltat_ex(julian day, flags, serr)` and prints `<delta T * 86400.0, %.17g> 0 <flags>|`; as in `tt_grid.c`, any warning text exits 1. The usage text and header name the kind.
- `test/support/host_swiss_source.dart`: the function `hostAdapterPositions` is replaced by

```dart
/// calc_grid compiled once, answering any number of runs.
final class HostSwissLibrary {
  HostSwissLibrary(Uri packageRoot, {ProcessRunner run = Process.runSync});
  HostAdapterRun adapterPositions(List<DateTime> instants, Iterable<Body> bodies, {String? dataDirectory});
  /// With the packaged files and SEFLG_SWIEPH, in seconds, one per instant read
  /// as UT. Throws [StateError] unless the tool prints one line per instant.
  List<double> deltaTSeconds(List<DateTime> instants);
  void delete();
}
```

`HostAdapterRun`, `HostRequest` and the `SE_EPHE_PATH` refusal are unchanged.

- The test creates one `HostSwissLibrary` in `setUpAll` (after printing the compiler lines), with a runner that counts the calls whose executable is `gcc` and passes every call to `Process.runSync`; holds it in a nullable variable and deletes it in `tearDownAll` with `library?.delete()`; takes the delta T from it; and the empty-folder test uses the same instance and then asserts that the count is 1. The six test names are unchanged; the import of `libraryDeltaTSeconds` is removed.

- [x] **Step 1: Write the failing tests.** In `horizons_fetch_test.dart`, group `the host helper`, with its fake `runner`: `a compiled tool is compiled once and run many times` (with a local runner whose output is its first argument: three calls in order, `gcc`, then the same executable with `['a']` and with `['b']`; the two runs return `['a']` and `['b']`; after `delete` the executable's folder does not exist), `a failed compile leaves no build folder` (`StateError`; one call; the folder of its `-o` argument does not exist), `a failed run still removes the build folder` (`runSwissHostTool` with `runExit: 1`: `StateError`, and the folder of the `-o` argument does not exist) and `a compiler that cannot start leaves no build folder` (`compileSwissHostTool` with a local runner that records the call and throws `ProcessException`: the exception propagates, and the folder of the `-o` argument does not exist). In the cross-check test, the changes above.
- [x] **Step 2:** `(cd packages/ephemeris_swiss && dart test test/horizons_fetch_test.dart test/accuracy/astrolog_cross_check_test.dart)`. Expected: both files fail to load (the new names do not exist).
- [x] **Step 3: Implement.**
- [x] **Step 4:** the same command passes; the cross-check file prints the same worst values as before (Moon 0.000025″, residual 0.000055″, the same rows above 0.9″), compared at the precision written here; later digits of the printed doubles may differ. The unchanged residual is the check that `dt` gives `tt_grid`'s delta T. Record the file's local run time (for reference only: about 26 s in CI run 46650110192, a different machine).
- [x] **Step 5: Fault proofs**, each alone, observed, restored: `calc_grid.c` printing delta T plus one second for `dt` → the request-time and explanation tests; `adapterPositions` compiling again on each call → the empty-folder test's count; `!result.usedSwissEphemerisFiles` removed from `SwissEphemeris.position` → the empty-folder test; `delete` doing nothing → `a compiled tool is compiled once and run many times`; `compileSwissHostTool` not deleting the folder when compiling exits non-zero → `a failed compile leaves no build folder`.
- [x] **Step 6:** `dart run melos run lint`, `dart test test/architecture` and the whole `ephemeris_swiss` suite exit 0 (213 tests); `git diff --stat 52df4c8 -- '*/lib/**' native apps packages/astro_core packages/ephemeris_swiss/test/fixtures packages/ephemeris_swiss/hook packages/ephemeris_swiss/tool/tt_grid.c .github tool/ci` is empty. The other packages' results at `fa51e7a` and the phone result at `a910a5e` stand: nothing they run changed.
- [x] **Step 7: Commit** `test(ZOD-TST-006): compile the host library once`, with the fault proofs.
- [x] **Step 8: Focused independent review** of the commits after `52df4c8` by a reviewer other than the implementing session; fix important findings test-first. If a fix changes any file, rerun Step 4 and Step 6 at the new head before Step 9.
- [x] **Step 9: Measure in CI.** Run the scan of Task 3 Step 8 (the A51 serial of Task 4 Step 7 among the serials), push once to the draft PR (no merge), wait on `gh pr checks --watch` and read the log of the run for the pushed head as in Task 3 Step 8. Pass: every check passes and `full-suite,<seconds>,0` is at most 240. Report the step time and, from the log, when `ephemeris_swiss` ended against the next-latest pure-Dart package. **Over 240 s, or a failing check, stops the work for the owner. The run is not repeated to get a better time.**
- [x] **Step 10: Correct the records** (only after Step 9 passed) with the measured figures: `docs/ci.md` (replace "three compiles" and "alongside the other packages"; state the step time on `main` before the test and in runs 46650110192, 46655882383 and Step 9's, and for the last three when `ephemeris_swiss` ended against the next-latest pure-Dart package, as measured, whether or not it is still last); `PROGRESS.md` (status row; Current Task, including "Tasks 1 to 6"; the Verification entry: the Task 6 code head, the Step 4 and Step 6 results and Step 9's run, replacing "code head `053e8d5` (later commits change documents only)"; Git State (the Task 6 commits); Last updated); the task file and `TASKS.md` (status Done); this plan; and the PR text. Commit, scan and push. Step 9's pass condition and stop rule apply to this run too, and it is not repeated. If it passes, report its step time and add it to the PR description only (no further commit). If it is over 240 s or a check fails, set the status back to In Progress with that figure in a local commit, do not push, state in the PR description that the limit was missed, and report to the owner.

## Risks

- `windows-latest` lists `gcc` 15.2.0 in its image notes, which do not say it is on `PATH`, and GCC 14 and later make some old warnings errors by default; only the CI run of Task 3 Step 8 proves that it is found and compiles the vendored source.
- CI time: the `Full suite` timed step on `main` was 195.6 s of 240 s (run 46630909233). Task 3 compiled the library three times (positions, delta T, empty folder); one compile took 7.3 s locally. Task 6 makes it once. The step also varies by tens of seconds between runs, so one compile does not guarantee the budget. Estimate from the two CI logs: about 17 to 25 s saved; the file is likely to remain at the end of the pure-Dart group. Measured in run 46662103436: it ended 9 s after the next package (25 and 35 s before), and the timed step was 178.9 s.
- The local compiler is older (TDM-GCC 5.1.0); it already compiled the vendored source for ZOD-TST-001 and for the planning trial.
- Regeneration needs Windows and the exact download; a new Astrolog release at the same URL means a deliberate repin.

## Plan review

### Round 1: needs user decision (no Critical)

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The repeat-generation check and the restore step could not work on an untracked fixture | Applied: stage first, `git diff --exit-code`, restore from the index |
| I2 | Important | No test would catch an unchecked `astrolog.as` or other pinned file | Applied: pins injectable, per-file test cases |
| I3 | Important | A one-second time error would pass the host suite; "time handling" was overclaimed | Applied: the adapter's requests are returned and tested; the claim and the record's limits narrowed |
| I4 | Important | Fault proofs altered no production code | Applied: production mutations in Tasks 2 and 3 |
| I5 | Important | Figures to be recorded were printed by no test; one headline figure was unmeasured | Applied: printing added; the unmeasured figure stated |
| I6 | Important | The sample listing's command was unstated and did not match the `matched` run | Applied: replaced by a capture of the exact `matched` switches. A run of the `userDefault` switches at 2451545.0 gave Moon 223.32375144635, as D2 predicts |
| M1 | Minor | The node difference figure was understated | Applied (26.3″) |
| M2 | Minor | `SE_EPHE_PATH` and unhashed library data files were unguarded | Applied |
| M3 | Minor | CI time headroom unstated; repeated compiles | Applied (Risks; `setUpAll`; run time recorded) |
| M4, M5 | Minor | Android `PATH` and a working directory | Applied |
| M6 | Minor | Rerun convention partly wrong; narrow margins unstated | Applied |
| M7 | Minor | A mis-assigned fixture field could pass | Applied (a different answer per run) |
| M8 | Minor | `fvm` spelling, `show` imports, stale hook comment | Applied; a bare `dart` or `flutter` is defined as the FVM one once, in Global Constraints |
| U1 | Needs user decision | How the node comparison is judged, and the visible difference | Decided: D4 as written; noted only, no task |

### Round 2: approve (no Critical or Important)

| ID | Severity | Finding | Done |
|---|---|---|---|
| M1 | Minor | Task 4 Step 5: command order, working directory, punctuation | Applied (one command; Step 7 notes the `PATH`) |
| M2 | Minor | Signed against absolute difference unstated | Applied (magnitude) |
| M3 | Minor | A figure to be quoted was printed by no test | Applied (rows above 0.9″ printed) |
| M4 | Minor | Pre-1972 requests were checked in UT only | Applied (their effective TT too) |
| M5 | Minor | The decisions were not listed for recording outside the plan | Applied (Task 5 Step 5) |

Open items: none. Still to be proved by implementation: `gcc` on `windows-latest`, and the `Full suite` time budget.

### Revision: the early draft pull request and the phone

Scope: D7, D8, Global Constraints, Task 3 (compiler lines, Step 8), Task 4 Step 7, Task 5 Step 6, Risks.

Round 1 of this revision: approve after corrections (no Critical, no user decision).

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The 240 s gate could not be read with the stated command | Applied (Task 3 Step 8 and Task 5 Step 6 read the run log) |
| M1, M2 | Minor | The phone rules and exceptions, finding the A51, the screen request | Applied |
| M3 | Minor | The compiler lines could be missing from a failed run | Applied (printed first) |
| M4 | Minor | The stop and reporting rule was not in the plan | Applied (Global Constraints) |
| M5 | Minor | The pre-push scan had no patterns | Applied |
| M6 | Minor | The phone's installed builds would go unrecorded | Applied (Task 5 Step 5) |
| M7 | Minor | Checks may not be registered at once | Applied |

Round 2 of this revision: approve after corrections (no Critical, no user decision). All applied: I1 and I2 (the pre-push scan: `PATH`, path forms, commit messages, checked patterns), M1 (the same scan before the final push), M2 (a rerun). Open items: none.

### Revision: one compile for the host library (D9, Task 6)

Round 1: approve after corrections (no Critical, no user decision).

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The records push had no status rule and no outcome rule for its own CI run | Applied (Step 10 rewritten) |
| M1 | Minor | Task 5 Step 6 looked pending; the scan's serials | Applied |
| M2 | Minor | Build-folder cleanup partly specified and tested | Applied (a third new test; 212 tests) |
| M3 | Minor | `tearDownAll` could hide a compile failure | Applied |
| M4 | Minor | The fake runner could not tell runs apart | Applied |
| M5 | Minor | Delta T units and the line-count error implicit | Applied |
| M6 | Minor | Loose unchanged-files check and hook condition | Applied |
| M7 | Minor | The "before" time is a CI figure | Applied |
| M8 | Minor | SDK invocation | Applied |
| M9 | Minor | Expected margin unstated | Applied (Risks) |

Round 2: approve after corrections (no Critical, no user decision). All applied: I1 (in Task 6 a bare `dart` is the pinned SDK called by path), M1 and M2 (a fourth new test and a fault proof; 213 tests), M3 (precision), M4 (pathspec), M5 (rerun after a review fix), M6 (Git State, Last updated, the failure wording), M7 (punctuation). Open items: none.

