# ZOD-XLS-008 Export file-naming convention: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential; see "Execution method") to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One pure function that names the exported file `gann-square-of-nine_<mode>_<size>x<size>.xlsx` for every mode and every valid size.

**Architecture:** In `packages/shared_export_xlsx`, a new `lib/src/export/export_file_name.dart` with `exportFileName(SquareMode mode, int size)`, exported from the package barrel. It is the single place that owns the name, so ZOD-XLS-010 and 011 (write to temporary storage, share) call it and never build a name themselves. Pure Dart, no I/O, no new dependency.

**Tech Stack:** Dart 3.14 / Flutter 3.50.0 (pinned via FVM); `gann_core` (`SquareMode`, `SquareConfig.minSize/maxSize`), already a dependency.

**Spec:** `assets/zodiann-specification.md` EX-4 ("The file name includes the mode and the size, for example `gann-square-of-nine_dates_43x43.xlsx`"). Task file: `docs/development/excel-export/ZOD-XLS-008-implement-the-export-file-naming-convention.md`.

## Global Constraints

- **EX-4:** the name carries the mode and the size; the spec's example `gann-square-of-nine_dates_43x43.xlsx` must be produced exactly.
- **Acceptance criterion (unchanged):** "File name matches the pattern for all three modes and a range of sizes, including custom sizes."
- The name is never translated and never depends on the locale or the date (like the formulas, L-16): the same square gives the same name in every language.
- `lib/` stays pure Dart; no URL literal outside `namespaces.dart`; no new dependency; `test/architecture` stays green.
- Runner (from `packages/shared_export_xlsx`): `../../.fvm/flutter_sdk/bin/flutter test <path>`, `../../.fvm/flutter_sdk/bin/flutter analyze`, `../../.fvm/flutter_sdk/bin/dart format --set-exit-code .` (call the pinned SDK by path, per the FVM exit-code note in memory). Run one package at a time.
- Excel and Google Sheets checks are not involved: the task writes no workbook content.

## Decisions made in this plan

1. **D1: the mode token is the `SquareMode` enum name:** `numbers`, `dates`, `datetime`. The spec fixes only `dates`; the other two follow the same rule (the name of the mode in code), so the token cannot drift from the enum. `datetime` has no underscore or hyphen, so the three underscore-separated parts stay unambiguous. **Needs the owner's confirmation** (alternatives: `date-time`, `hours`).
2. **D2: the size is written as `<n>x<n>`** (ASCII `x`, as in the spec's example), with `n` the plain decimal side length (`3` to `61`, odd), no padding.
3. **D3: signature `String exportFileName(SquareMode mode, int size)`**, not `SquareSheetInput`: the later tasks may hold a `SquareConfig` and not an input; the caller passes `input.mode` and `input.size` when it has one. A `size` that is even or outside `SquareConfig.minSize..maxSize` throws `ArgumentError.value` with the same message as `SquareSheetInput` (the file must never be named for a square the workbook cannot hold).
4. **D4: the name is only the file name.** The folder, the temporary-storage write and the share sheet are ZOD-XLS-011; the timing is ZOD-XLS-009. Two exports of the same square give the same name (EX-4 asks for no uniqueness suffix); making a collision-proof temp path is ZOD-XLS-011's concern.
5. **D5: no sanitising step.** The name is built only from a fixed prefix, an enum token and digits, so it contains no character that is unsafe on Android, iOS, Windows or in a mail attachment. A test pins this with a character allow-list rather than the code carrying escaping.

## Review Focus

1. Smallest and largest sizes (3 and 61): `3x3`, `61x61` (no padding, no truncation).
2. A size the app can hold but the file cannot (even, below 3, above 61, 0, negative): refused with `ArgumentError`, never a name.
3. Every valid size in every mode (90 combinations): none produce a name outside the pattern, and all names are distinct (no two squares share a file name).
4. The spec's own example, character for character.
5. Locale independence is guaranteed by the signature, which takes no locale and reads no global; the exact-match and allow-list tests pin the output. No locale test (it would need `intl`, a new dependency in this package).

## File Structure

- Create: `packages/shared_export_xlsx/lib/src/export/export_file_name.dart` (the function and its prefix/extension constants).
- Modify: `packages/shared_export_xlsx/lib/shared_export_xlsx.dart` (one `export` line, before `export_workbook.dart`).
- Create: `packages/shared_export_xlsx/test/export/export_file_name_test.dart`.
- Modify at the end: the task file status, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

### Task 1: `exportFileName`

**Files:** the three code files above.

**Interfaces:**
- Consumes: `SquareMode` and `SquareConfig.minSize` / `maxSize` from `package:gann_core/gann_core.dart`.
- Produces: `String exportFileName(SquareMode mode, int size)`; throws `ArgumentError` for an invalid size. ZOD-XLS-010 and 011 call it.

- [ ] **Step 1: Write the failing tests** in `test/export/export_file_name_test.dart`:
  - `the spec example`: `exportFileName(SquareMode.dates, 43) == 'gann-square-of-nine_dates_43x43.xlsx'`.
  - `all three modes`: `numbers` at 9 gives `gann-square-of-nine_numbers_9x9.xlsx`; `datetime` at 61 gives `gann-square-of-nine_datetime_61x61.xlsx`.
  - `the smallest and the largest size`: `…_3x3.xlsx` and `…_61x61.xlsx` in every mode.
  - `every valid size in every mode`: for each `SquareMode` and `for (var s = 3; s <= 61; s += 2)` (30 sizes), the name matches `^gann-square-of-nine_(numbers|dates|datetime)_(\d+)x\2\.xlsx$` with group 2 equal to the size, contains only `[a-z0-9_.-]`, and the 90 names are all distinct.
  - `refuses a size the file cannot hold`: sizes `-3, 0, 1, 2, 4, 60, 62, 63, 99` each throw `ArgumentError` (in every mode), asserted with `throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'size'))`.
- [ ] **Step 2: Run to verify it fails.** `../../.fvm/flutter_sdk/bin/flutter test test/export/export_file_name_test.dart`. Expected: FAIL, `exportFileName` is not defined (compile error).
- [ ] **Step 3: Implement `String exportFileName(SquareMode mode, int size)`** in `lib/src/export/export_file_name.dart`: validate the size as in D3, then `'$_prefix${mode.name}_${size}x$size$_extension'` with `_prefix = 'gann-square-of-nine_'` and `_extension = '.xlsx'`. Add a doc comment citing EX-4 and D1. Add the barrel line `export 'src/export/export_file_name.dart';` immediately before the `export_workbook.dart` line.
- [ ] **Step 4: Run to verify it passes.** Same command. Expected: all tests PASS.
- [ ] **Step 5: Regression and static checks.** `flutter test` for the whole package (expected: all pass), `flutter analyze` (expected: no issues), `dart format --set-exit-code .` (expected: exit 0).
- [ ] **Step 6: Commit.** `feat(ZOD-XLS-008): the export file-name convention`.

### Task 2: Documentation

- [ ] **Step 1:** Tick the acceptance criterion in the task file, set its status Done, and update `docs/development/TASKS.md` (Not Started to Done). Do not edit the requirements or criteria text.
- [ ] **Step 2:** Update `docs/PROGRESS.md`: Current Task, Completed Tasks (commands, results and the code head they cover), Technical Decisions (D1 and the single-owner rule: later tasks call `exportFileName`), Next Recommended Task, Git State (branch, PR).
- [ ] **Step 3:** Commit `docs(ZOD-XLS-008): status and verification record`; the push, the PR and the PR-link commit follow Section 8 of the workflow after the independent whole-branch review and verification.

## Execution method

Default: sequential and native. The work is one small pure function in one package; nothing is independent, so subagent-driven execution is not justified. The mandatory fresh whole-branch review still applies.

## Risks and open items

- **D1 needs the owner's confirmation** (the `datetime` token). Cheap to change before the task is merged: one enum-name use and the tests' expected strings.
- The task depends on ZOD-XLS-003 (done and merged); no unmerged dependency.

## Plan review

### Round 1 (comprehensive)

Verdict: needs user decision (D1 only). No Critical finding.

- **I1 (Important), the locale test needs `intl`, which this package lacks:** applied. The test is removed; Review Focus 5 now rests on the signature.
- **M1 (Minor), barrel placement:** applied (before `export_workbook.dart`).
- **M2 (Minor), explicit size loop and the `ArgumentError.name` assertion:** applied.
- **M3, M4:** no change needed / this record.
- **D1 (needs user decision), the token for `SquareMode.datetime`:** open. The reviewer recommends (a) `datetime`, as the plan proposes.

### Round 2 (focused)

Verdict: approve. I1, M1 and M2 confirmed resolved; no new finding; stale-wording sweep clean (the only locale mentions are the intended ones). D1 remains open for the owner (reviewer recommends `datetime`).

## Implementation notes

- **Ruling (arithmetic):** the plan and both review rounds said 29 odd sizes and 87 names. The odd sizes 3 to 61 are 30 (`(61 - 3) / 2 + 1`), so 90 names. The red run showed it (`hasLength(87)` failed on a correct set). The plan text and the test now say 30 and 90. No behaviour changed; the cost if wrong would have been a test asserting too few names.
- **Ruling (format command):** `dart format --set-exit-code` is not a flag in this SDK; the check is `dart format --set-exit-if-changed .`.
