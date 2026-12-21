# ZOD-SET-005 Your Data Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Fill the "Your data" panel of the Settings screen with three rows: Export backup and Import backup (shown, **disabled**), and Delete all data (red, opens a confirmation dialog). Confirming calls a hook that does nothing yet; ZOD-DAT-008 enables export and import, and ZOD-DAT-010 implements the wipe.

**Architecture:** One small widget, `YourDataPanel`, in `apps/astro_mobile/lib/src/settings/`, built from `SettingsPanel`, `SettingsRow`, `ZodiannButton` and `showZodiannDialog`. The confirmed action goes through a provider seam, `deleteAllDataProvider` (`Provider<Future<void> Function()>`, default a no-op), so ZOD-DAT-010 overrides or replaces one provider and touches no UI. No storage code, no new package dependency.

**Tech Stack:** Flutter / Dart, Riverpod, `shared_ui` (`ZodiannButton`, `ZodiannDialog`, `showZodiannDialog`, ARB localization).

**Task:** `docs/development/settings-persistence/ZOD-SET-005-build-the-your-data-panel-export-import-backup-delete-all-data.md`. **Spec:** DATA-3, DATA-9, DATA-10 (`assets/zodiann-specification.md`); `design-reference/zodiann/MASTER.md` §9. **Design:** `screens/04-settings_desktop_en_dark.png`, `screens/04-settings_delete-dialog_desktop_en_dark.png`; strings and markup from `_source/kit.js` (`data`, `backupExport`, `backupHint`, `backupImport`, `deleteAll`, `deleteAllHint`, `export`, `del`) and `_source/settings.html:61-64, 76-79`.

## Global Constraints

- No text literal in widgets, no colour or dimension literal (guards `no_text_literals_test.dart`, `color_literals_test.dart`, `dimension_literals_test.dart`); every string is an ARB key in both `app_en.arb` and `app_he.arb` (key-parity guard); the panel's keys are its own even where English text matches another key (ZOD-SET-003 note).
- Feature code never touches `shared_preferences` (DATA-1). This task touches no storage at all.
- Controls keep the 44 px touch target (`ZodiannButton` does); directional widgets only, so Hebrew mirrors by itself.
- Tests: low-memory machine, one package at a time; call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`); never overwrite or remove an installed app on a device.
- No public-repo device identifiers in any doc or commit.

## Facts established while planning (2026-12-21)

- **Dependencies are Done:** ZOD-SET-001 (`SettingsPanel`, `SettingsRow`, screen) and ZOD-UI-013 (dialog). SET-003 and SET-004 are merged; base `main` at `bcc2abe`.
- `settings_screen.dart` builds `yourData` as an empty `SettingsPanel(title: l.settingsPanelYourData, children: const [])`; the key `settingsPanelYourData` exists.
- `SettingsRow({label, hint, control, placement, danger})`; `danger: true` tints the label with `ZodiannSurfaces.danger` (kit `.set-row.danger b`).
- `ZodiannButton({label, onPressed, variant, size, icon, autofocus})`: `onPressed: null` is the disabled state (42 % opacity); variants include `danger` (outline, for the row button) and `dangerSolid` ("only inside a confirmation dialog", for the confirm button); size small gives the mock's `btn sm`. Icons `ZodiannIcons.download`, `.upload`, `.trash` exist.
- `showZodiannDialog<bool>(context, builder:)` returns the popped value, `null` for Escape, scrim tap and back; there is **no re-entry guard** (ZOD-UI-013 note), so the trigger must be disabled while the future is pending.
- The mock rows: Export (hint "One JSON file with your settings and saved squares", button "Export" with download icon), Import (hint "Replaces settings and adds the squares from the file", "Import" with upload icon), Delete all data (hint "Removes settings and all saved squares from this device", danger button "Delete" with trash icon). Dialog: title "Delete all data?", message, Cancel and a solid red "Delete all data".
- No saved-squares store is connected to the app (`SquareStore` has no provider in `apps/astro_mobile/lib`), so the mock's "7 saved squares" cannot be a real count.
- The wipe primitives exist for ZOD-DAT-010: `SettingsStore.clear()` and `SquareStore.deleteAll()`.

## Decisions

Owner decisions (2026-12-21, asked before this plan):

- **O1. Confirm calls a stub.** In this task, confirming closes the dialog and calls the `deleteAllDataProvider` hook, which does nothing by default. No data is removed here; ZOD-DAT-010 provides the wipe. The button therefore has no visible effect until DAT-010 (stated in the PR and the task notes).
- **O2. Count-free dialog text.** "Your settings and all saved squares will be removed from this device. This cannot be undone. Export a backup first if you may need them." Hebrew matches the mock's sentence with the count removed: "ההגדרות וכל הריבועים השמורים יימחקו מהמכשיר. אי אפשר לבטל את הפעולה. כדאי לייצא גיבוי קודם." This differs from the mock (which shows "7"), an approved-copy exception.

Plan defaults (the owner may change them):

- **D1. The hook is a provider.** `deleteAllDataProvider = Provider<Future<void> Function()>((ref) => () async {})`, in `apps/astro_mobile/lib/src/settings/delete_all_data.dart`. The panel calls `await ref.read(deleteAllDataProvider)()` after an explicit `true`. ZOD-DAT-010 replaces the default with the real wipe.
- **D2. Only an explicit `true` is consent.** `null` (Escape, scrim, back) and Cancel (`false`) run nothing. Cancel has `autofocus: true`.
- **D3. Re-entry guard.** The panel is a `ConsumerStatefulWidget` with a `_confirming` flag; the Delete button's `onPressed` is null from the tap until the dialog future and the hook complete. The flag is cleared in a `finally`, guarded by `mounted`.
- **D4. Export and Import are plain disabled buttons** (`onPressed: null`), reachable by assistive technology as unavailable (the disabled state of `ZodiannButton`), not hidden and not tappable. A later task passes a callback to enable them. To keep that a one-line change, the two rows are built by a private helper that takes a nullable `VoidCallback?`, and both pass `null` with a comment naming ZOD-DAT-008.
- **D5. Placement.** All three rows use the default `end` placement. At extreme width or text scale a button that cannot fit beside the label goes below it at full width; that is `SettingsRow`'s designed behaviour (`_RenderSettingsRow`). Do not use `endBelowOnPhone` (it stacks on every phone). If a full-width stacked button looks wrong on the device check, wrap the control in `Align(alignment: AlignmentDirectional.centerEnd, widthFactor: 1, heightFactor: 1)` as `square_defaults_panel.dart` does for the stepper.
- **D7. No `ref` after an await.** The panel reads the hook before opening the dialog (`final delete = ref.read(deleteAllDataProvider);`) and, after an explicit `true`, calls `await delete()`. Only `setState` is guarded by `mounted`. A confirm after the panel was unmounted therefore still runs the hook once and throws nothing.
- **D6. No change** to `SettingsRow`, `ZodiannButton` or the dialog component.

## Execution mode

Sequential, native (`executing-plans`). No subagents: the work is one panel, one provider and one string set, all in the same files. Plan review and the whole-branch code review apply in full.

## File Structure

| File | Change |
|---|---|
| `apps/astro_mobile/lib/src/settings/delete_all_data.dart` | **new**: `deleteAllDataProvider` (no-op default) |
| `apps/astro_mobile/lib/src/settings/your_data_panel.dart` | **new**: `YourDataPanel` |
| `apps/astro_mobile/lib/src/settings/settings_screen.dart` | use `const YourDataPanel()` |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated) | new `settingsData*` keys (Task 1) |
| `apps/astro_mobile/test/settings/your_data_panel_test.dart` | **new** |
| `apps/astro_mobile/test/settings/settings_screen_test.dart` | only if an existing test asserts the empty Your data panel |
| `docs/development/settings-persistence/ZOD-SET-005-*.md`, `ZOD-DAT-008-*.md`, `ZOD-DAT-010-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | Task 4 |

## Task 1: Strings

New keys (English; Hebrew from `kit.js` `he`, except where marked):

| Key | English | Hebrew |
|---|---|---|
| `settingsDataExportLabel` | Export backup | ייצוא גיבוי |
| `settingsDataExportHint` | One JSON file with your settings and saved squares | קובץ JSON אחד עם ההגדרות והריבועים השמורים |
| `settingsDataExportButton` | Export | ייצוא |
| `settingsDataImportLabel` | Import backup | ייבוא גיבוי |
| `settingsDataImportHint` | Replaces settings and adds the squares from the file | מחליף את ההגדרות ומוסיף את הריבועים מהקובץ |
| `settingsDataImportButton` | Import | ייבוא |
| `settingsDataDeleteLabel` | Delete all data | מחיקת כל הנתונים |
| `settingsDataDeleteHint` | Removes settings and all saved squares from this device | מוחק מהמכשיר את ההגדרות ואת כל הריבועים השמורים |
| `settingsDataDeleteButton` | Delete | מחיקה |
| `settingsDataDeleteDialogTitle` | Delete all data? | למחוק את כל הנתונים? |
| `settingsDataDeleteDialogMessage` | (O2, English) | (O2, Hebrew) |
| `settingsDataDeleteCancel` | Cancel | ביטול |
| `settingsDataDeleteConfirm` | Delete all data | מחיקת כל הנתונים |

Provenance: the Export and Delete rows, `data` and the Export/Delete buttons come from `kit.js` (`data`, `backupExport`, `backupHint`, `deleteAll`, `deleteAllHint`, `export`, `del`). The Import label, hint and button, and the dialog title, are inline in `_source/settings.html:61-64, 76-79` (not in `kit.js`). The dialog message is O2 (differs from the mock by the removed count); Cancel is from the mock's dialog.

Each key has a `description` in the English ARB (existing convention).

- [ ] Write `packages/shared_ui/test/l10n/settings_your_data_test.dart` first (the pattern of `settings_square_defaults_test.dart`): it pins the `kit.js` strings verbatim in en and he, the `settings.html` strings, and the O2 message literally. Run `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter test test/l10n/settings_your_data_test.dart`: FAIL (the getters do not exist).
- [ ] Add the keys to both ARB files and regenerate: `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter gen-l10n`. Re-run the test: PASS.
- [ ] From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture/l10n_key_parity_test.dart test/architecture/arb_keys_test.dart`: PASS.
- [ ] Commit: `feat(ZOD-SET-005): strings for the Your data panel` (with the attribution trailers). Never stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.

## Task 2: Red tests, then the panel (TDD)

Tests in `apps/astro_mobile/test/settings/your_data_panel_test.dart`, pumping the panel with `pumpAt` (`settings_harness.dart`) and, where noted, `deleteAllDataProvider` overridden by a counting fake:

1. **Rows present**: three labels and three hints appear in English and in Hebrew.
2. **Export and Import disabled**: the two buttons have `onPressed == null`; tapping them does nothing (no dialog, no call); their semantics match `isSemantics(isButton: true, hasEnabledState: true, isEnabled: false)`.
3. **Delete is a danger row**: the Delete label uses `ZodiannSurfaces.danger`; the button is the `danger` variant, enabled.
4. **Cancel keeps everything**: tap Delete, the dialog shows title and message; tap Cancel, the dialog closes, the hook ran **0** times.
5. **Dismissal is not consent**: Escape (`sendKeyEvent(LogicalKeyboardKey.escape)`), a scrim tap (`tester.tapAt` outside the box) and the back button (`tester.binding.handlePopRoute()`) each close the dialog; the hook ran 0 times.
6. **Confirm runs the hook once**: tap Delete, tap the confirm button; the dialog closes; the hook ran exactly once. The hook is not called before the confirm tap (assert 0 while the dialog is open).
7. **No second dialog**: while the dialog is open the Delete button is disabled; after it closes it is enabled again. A hook that throws still clears the pending flag; its error surfaces through `tester.takeException()`, which the test calls and asserts on. A hook that never completes keeps the button disabled until it does (stated behaviour).
7b. **Unmounted before confirm**: replace the screen while the dialog is open, then confirm: the hook ran once, no `StateError`.
8. **Cancel has focus** when the dialog opens.
9. **Default hook is a no-op**: with no override, confirming completes with no error.
10. **Layout**: the panel does not overflow and every target is at least 44 px with 8 px between targets at widths 360, 600 and 1200, in English and Hebrew, at text scale 1 and 2. At width 360 and scale 1 each button sits beside its label (same row, not stacked), so a full-width stretch there is caught.

- [ ] Write the tests; run `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter test test/settings/your_data_panel_test.dart`: they FAIL with compile errors (`YourDataPanel` and `deleteAllDataProvider` are undefined).
- [ ] Add `delete_all_data.dart` and `your_data_panel.dart` per D1 to D7. Rows: Export (`download`), Import (`upload`), Delete (`trash`, `danger: true` row, `ZodiannButtonVariant.danger`, small). Dialog: `ZodiannDialog(title:, message:, actions: [Cancel (autofocus), Confirm (dangerSolid)])`; Cancel pops `false`, Confirm pops `true`.
- [ ] Re-run the file: PASS.
- [ ] Commit: `feat(ZOD-SET-005): Your data panel with a delete confirmation hook`.

## Task 3: Connect to the screen

- [ ] In `settings_screen.dart` use `const yourData = YourDataPanel();` (like `squareDefaults`), and update the class doc comment that says the rows "arrive with ZOD-SET-002 to 006".
- [ ] Add a test in `settings_screen_test.dart` (or the new file) that the real `/settings` route shows the three rows in the Your data panel, one column and two column.
- [ ] `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter test test/settings`: all PASS (fix any test that assumed an empty panel).
- [ ] `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter analyze`: no issues; `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed lib test`: exit 0.
- [ ] From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture` (includes `no_text_literals_test`, `color_literals_test`, `dimension_literals_test`): all PASS. `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter test test/l10n`: PASS.
- [ ] Commit: `feat(ZOD-SET-005): connect the panel to the Settings screen`.
- [ ] Device check on the physical phone only (never replacing or removing the installed app): the three rows, the disabled buttons, the dialog, Cancel, and a confirm that closes the dialog and changes nothing.

## Task 4: Documentation

- [ ] `ZOD-SET-005` task file: Status Done, tick the three criteria, add a note: confirm calls `deleteAllDataProvider` (a no-op); the dialog text is count-free (O2).
- [ ] `ZOD-DAT-010` task file: **replace** the Notes sentence "the confirmation and the flow are this task's" (and align "gated by the shared confirmation dialog") with: the dialog, its trigger and the re-entry guard exist (ZOD-SET-005, `YourDataPanel`); this task replaces `deleteAllDataProvider`'s default with the wipe (`SettingsStore.clear()`, `SquareStore.deleteAll()`, first-launch reset); criterion 2 (cancel leaves data untouched) is already tested in SET-005, so it needs only an integration check; the dialog text is count-free unless this task connects a count. `ZOD-DAT-008`: note that it enables the two disabled buttons by passing callbacks in `YourDataPanel`.
- [ ] `docs/development/TASKS.md` status; `docs/PROGRESS.md` (current task, plan path, decisions O1, O2, D1, verification with commands, branch head, git state; name the one string that differs from the mock, the dialog message). No approval history in the docs (keep decisions, not the discussion).
- [ ] Commit: `docs(ZOD-SET-005): record the task`.

## Acceptance mapping

| Criterion | Where verified |
|---|---|
| Export and Import present, disabled, tap does nothing | Tests 1, 2 |
| Export/import behaviour not part of this task | Out of scope; DAT-008 |
| Delete requires the dialog before any data is removed | Tests 4, 5, 6 (the hook, and in this task no data is removed at all) |

## Risks

- **The button does nothing yet** (O1). A user on this branch sees a working dialog and no deletion; ZOD-DAT-010 must follow before release. Recorded in the task notes and the PR.
- **Copy outside the mock:** the count-free message (O2).
- **Long Hebrew label on a narrow phone:** covered by test 10 and D5.

## Plan review

### Round 1 (`plan-reviewer`, comprehensive)

Verdict: approve after corrections. No Critical findings; no user decision needed.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | D5 wrong: `end` placement stacks, never overflows; `endBelowOnPhone` would stack on every phone; "step 5" missing | Applied (D5, test 10) |
| I2 | Important | No copy-pinning test for the new strings; provenance not marked | Applied (Task 1) |
| I3 | Important | No commit steps | Applied (every task) |
| I4 | Important | Verification commands not executable | Applied (Tasks 1, 2, 3) |
| I5 | Important | DAT-010 left self-contradictory | Applied (Task 4: replace, not append) |
| I6 | Important | `ref` used after the dialog await | Applied (D7, test 7b) |
| M1 to M5 | Minor | Semantics matcher, throw mechanism, dismissal mechanics, screen doc comment, differing string noted in PROGRESS | Applied (tests 2, 5, 7; Tasks 3, 4) |

Open items: none. A round 2 was not run: no correction changed scope, interfaces or behaviour; they tightened tests, commands and wording (the one design change, D7, is covered by test 7b).
