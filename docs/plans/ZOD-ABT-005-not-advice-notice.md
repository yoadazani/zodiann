# ZOD-ABT-005 Build the "Not advice" notice: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the fixed "Not advice" notice to the About screen: an alert (warning-triangle) icon, the title "Not advice" and the kit's sentence, in English and Hebrew, matching the kit; and close the export half of R-5 by filing the missing disclaimer against the Excel Details sheet tasks.

**Architecture:** App layer only (`apps/astro_mobile`, `packages/shared_ui` ARBs). It reuses `AboutNote` (built in ZOD-ABT-006, the same kit `.panel.note`) with `ZodiannIcons.alert`. `AboutScreen` gains the block between the hero and the Privacy block. No new widget, token or dependency.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos.

**Spec / sources:** R-5 (specification line 732); MASTER §9 (line 286: "the Not advice notice (R-5), Privacy, and licenses"); `design-reference/zodiann/_source/about.html` lines 14-17 and 76, `kit.js` lines 78-79 and 142-143 (copy), line 231 (`alert` icon); screenshots `screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`; EX-3 (specification line 206).

## Decisions

- **D1: structure is the kit's `.panel.note`, via `AboutNote`.** Icon `ZodiannIcons.alert`, accent-strong, decorative; bold title; `text-2` small text at 1.55. Nothing new is drawn; every measurement was settled and verified in ZOD-ABT-006. The task says "warning-icon treatment"; the kit's warning icon is `alert` (a triangle with an exclamation mark), the one used by the kit for this block.
- **D2: placement.** The kit order is Not advice, then Privacy (`about.html` 76-77), and MASTER §9 lists it before Privacy. The screen is one column today, so the notice goes between the hero and the Privacy block, separated by `ZodiannSpace.s5` as the other blocks. The two-column desktop grid is not built here (same boundary as ZOD-ABT-006 D3).
- **D3: copy and l10n.** Two keys in both ARBs: `aboutNotAdviceTitle` ("Not advice" / "לא ייעוץ", kit.js `disclaimer`) and `aboutNotAdviceText`, the exact kit strings. English: "Zodiann computes positions and geometry. It does not interpret them, and nothing in the app or its exports is a recommendation to buy or sell." Hebrew: "Zodiann מחשבת מיקומים וגאומטריה. היא לא מפרשת אותם, ושום דבר באפליקציה או בקבצים המיוצאים אינו המלצה לקנות או למכור." Each with an `@` description naming R-5 and the kit key. No literals in the widget. The English text equals the task's quoted sentence, so criterion 1 is checked against both the task and the kit.
- **D4: the export half of R-5 (criterion 2) cannot be verified yet, and is handled as a filed gap.**
  - Finding: EX-3's field list for the Details sheet (mode, size, anchor, today's cell and position, spiral direction, angle measurement, creation date) has no disclaimer, and `ZOD-XLS-006` and `ZOD-XLS-017` (limits on the Details sheet) mention none. So the answer to "does the export already include equivalent wording?" is **no**.
  - The Details sheet does not exist: `ZOD-XLS-006` is Not Started and so are its dependencies (`ZOD-XLS-003`). So the criterion's "confirmed present in the export" cannot be satisfied by this task.
  - Action (the task's own instruction): file the gap. Add to `ZOD-XLS-006` an Implementation Details bullet and an acceptance criterion: the Details sheet carries the same disclaimer sentence (the `aboutNotAdviceText` wording, in the export's language, via ZOD-XLS-016), with a pointer to R-5. Add a one-line Notes cross-reference in `ZOD-XLS-017`. Adding a criterion is the filing the task asks for; no existing criterion is changed or removed.
  - ZOD-ABT-005 status: **In progress (About page done; criterion 2 pending ZOD-XLS-006)**, not Done, recorded in the task's Notes, `TASKS.md` and PROGRESS, the same way earlier tasks kept a criterion open. The task's own checkbox for criterion 2 stays unchecked.
  - **Needs the product owner's decision** (open items: Q1, proceed despite the unmet dependency with this partial status, hold ABT-005, or split; Q2, the disclaimer belongs on the Details sheet, same sentence localized via ZOD-XLS-016). The recommendation is to proceed: the About notice is independent and High priority, and the gap is now tracked where the work will happen.
- **D5: accessibility.** The icon is decorative; the title and text are two text nodes read in order, as the Privacy block. Contrast was covered in ZOD-ABT-006 (same colours, same panel).

## Scope

In: the two strings, the notice on `AboutScreen`, tests, the XLS-006 and XLS-017 task-file additions (D4), ABT-005 task status and Notes, `TASKS.md`, PROGRESS.
Out: the Excel Details sheet itself, the two-column grid, other About blocks, any change to `AboutNote`'s look.

## Execution

Sequential, native (`executing-plans`). No independent work: one ARB pair and the same `about` files.

## Tasks

### Task 1: Copy (l10n)

- [ ] Test first in `test/about/about_not_advice_copy_test.dart` (the ABT-006 copy test as the pattern): through `lookupZodiannLocalizations` for `en` and `he`, the title and text equal the kit strings exactly (D3). Run: fail.
- [ ] Add the keys to `packages/shared_ui/lib/l10n/app_en.arb` (with `@` entries; append after the Privacy keys at line 1439, adding the comma) and `app_he.arb` (no `@` entries; after line 670); regenerate with `flutter gen-l10n` in `packages/shared_ui`, commit the regenerated `zodiann_localizations*.dart`. Run: pass; also `melos run l10n:check` and `dart test test/architecture/arb_keys_test.dart`.

### Task 2: The notice on the screen (TDD)

- [ ] `about_screen_test.dart`, tests first: at 1440 en the screen shows the hero, then the Not advice block, then the Privacy block, in that order, gaps of `ZodiannSpace.s5`, with the exact English sentence; the block uses the alert icon (`AboutNote.icon == ZodiannIcons.alert`); Hebrew shows the Hebrew kit text, rtl; phone (390) full width, no overflow; text scale 2.0 no overflow; content still capped at 1180 and centred. The existing Privacy tests (`about_screen_test.dart`, about lines 58-100) locate the block with `find.byType(AboutNote)` and `find.text('Privacy')`; with two notes `getRect` would throw, so they must pick each block by its title: `find.ancestor(of: find.text('Privacy'), matching: find.byType(AboutNote))`. Edit them in this RED step. Assertions by name: the Not advice note (found via its title) has `.icon == ZodiannIcons.alert`; the Privacy note has `.icon == ZodiannIcons.shield`; the Hebrew pump asserts both the title `לא ייעוץ` and the Hebrew sentence, under `TextDirection.rtl`. Run: fail.
- [ ] Implement: add `AboutNote(icon: ZodiannIcons.alert, title: l.aboutNotAdviceTitle, text: l.aboutNotAdviceText)` and a `SizedBox(height: ZodiannSpace.s5)` before the Privacy block; update the class doc. Run: pass.
- [ ] `screen_switch_test.dart` and `app_router_test.dart` still pass.

### Task 3: Visual and device verification

- [ ] Throwaway preview under `tool/` only if needed; do not commit it. Leave the untracked `ui016/ui017` previews alone.
- [ ] Compare the host render with the desktop en dark, he dark and he light screenshots (icon, title weight, text, padding, order) and the phone mockups under `responsive/mobile/`. Record deviations.
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace the installed app): scroll About in Hebrew dark and read the notice. If unavailable, record the criterion as host-verified.

### Task 4: File the export gap (D4)

- [ ] Edit `docs/development/excel-export/ZOD-XLS-006-implement-the-details-sheet.md` (Implementation Details bullet, new acceptance criterion, Notes pointer to ZOD-ABT-005) and `docs/development/excel-export/ZOD-XLS-017-document-the-excel-exports-known-limits.md` (Notes line). The new criterion is worded as an R-5 addition, "(R-5; not an EX-3 field)". Check `docs/development/TASKS.md` and the XLS-006 spec references stay consistent (R-5, EX-3).

### Task 5: Verification and documentation

- [ ] Run one package at a time (low memory; the pinned SDK by path, the FVM launcher swallows exit codes): `flutter test` in `apps/astro_mobile` (about, l10n, router, then the whole package), `dart test test/architecture` at the repo root, `flutter analyze`, `dart format --set-exit-if-changed`. Record command, exit code, counts, and the commit covered.
- [ ] Update the ABT-005 task status and Notes (criterion 2 open, where the gap is filed), `TASKS.md`, and PROGRESS (plan path, decisions, verification, git state, next recommended). Do not alter existing acceptance criteria. Keep approval history out of the docs.
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- Criterion 2 stays open until the Details sheet exists (D4); a later session must not mark ABT-005 fully done from the About page alone.
- Two blocks now share `AboutNote`; if the two-column grid task later changes its sizing, both change together (intended).
- iOS is not verified (no Mac); the notice is plain Flutter text and icon.

## Plan review

### Round 1

- Verdict: needs user decision; no Critical finding.
- I1 applied: Task 2 names the existing tests that break with two `AboutNote`s and selects by title. I2 applied: the assertions are named (icons, Hebrew title and text). I3 applied: status is "In progress", not Done, and the dependency question goes to the user (Q1).
- M1 applied: the XLS-006 criterion is worded as an R-5 addition. M2 applied: real paths and ARB insertion points.
- Open items: Q1 (proceed with the unmet XLS-006 dependency, status, or split), Q2 (disclaimer on the Details sheet, wording).

### Round 2

- Verdict: no Critical, Important or Minor findings; I1, I2, I3, M1 and M2 verified resolved; no stale wording.
- Open items: Q1 and Q2 (user decisions, above).
