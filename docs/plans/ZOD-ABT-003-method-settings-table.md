# ZOD-ABT-003 Build the Method settings table: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the "Method settings" panel to the About screen, under the Computation sources panel: a panel head and a two-column table (Parameter, Value) with the kit's seven rows of the specification's "Computation settings that must be fixed and documented", in English and Hebrew.

**Architecture:** App layer only. The ZOD-ABT-002 panel's table plumbing (panel head, density, top-aligned cells, first-column weight, muted other columns) moves into one small shared widget, `AboutTablePanel`; `AboutSourcesPanel` becomes a thin caller of it (its existing tests are the regression net) and the new `AboutMethodPanel` is the second caller. No change to `shared_ui` components.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos, gen-l10n.

**Spec / sources:** Specification "Computation settings that must be fixed and documented" (line 359); `design-reference/zodiann/_source/about.html` line 63 (the panel) and the `meth` array (lines 45 to 53, the exact English and Hebrew rows); `kit.js` lines 77 and 141 (`method`, `param`, `value`); `screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`; `DESIGN_DECISIONS.md` D22; the ZOD-ABT-002 plan (D3, D4, D5, D7 apply unchanged).

## Decisions

- **D1: static values now; the live binding waits for ZOD-SET-006 (owner choice).** ZOD-SET-006 (the lunar-node and ephemeris-source controls) is Not Started, and the app has no node-type or source setting yet: the mean node is the only node it computes, geocentric the only viewpoint. The table shows those values as the kit does ("Mean", "Geocentric"). Acceptance criterion 1's second clause (the table reflects the live node type and source) stays open until ZOD-SET-006 exists, exactly as ABT-002 left its Hebrew criterion open. The task is recorded In Progress, not Done. No provider, interface or placeholder seam is added for it (YAGNI); the hand-off is written into the ZOD-SET-006 task Notes (Task 5).
- **D2: rows and copy are the kit's `meth` array**, which follows the task file and the specification's table with shorter wording and without the Note column:

  | Parameter | Value (en) |
  |---|---|
  | Viewpoint | Geocentric |
  | Position type | Apparent: light time, aberration, light deflection and nutation |
  | Reference frame | Ecliptic and equinox of date (tropical), no extra precession correction |
  | Lunar node | Mean |
  | Time | Local time converted to UTC, then to terrestrial time (ΔT) |
  | Date range | The coverage of the packaged data files. Outside it, a message replaces the result |
  | Retrograde | By the sign of the speed from the ephemeris |

  Hebrew (kit): title הגדרות השיטה; headers פרמטר, ערך; rows נקודת מבט / גאוצנטרית; סוג מיקום / מיקום נראה: זמן אור, אברציה, הסטת אור ונוטציה; מערכת ייחוס / אקליפטיקה ושוויון של התאריך (טרופי), ללא תיקון פרצסיה נוסף; ראש הדרקון / ממוצע; זמן / זמן מקומי מומר ל-UTC ומשם לזמן ארצי (ΔT); טווח תאריכים / לפי כיסוי קובצי הנתונים הארוזים. מחוץ לטווח מוצגת הודעה במקום תוצאה; נסיגה / לפי סימן המהירות מהאפמריס. The English and Hebrew strings are copied from `about.html` lines 45 to 53, not retyped from this plan.
  Criterion 1 is read as ABT-002 read its own: the same seven rows and meaning as the specification's table, with the mockup's wording; the specification's Note column and the topocentric-option sentence are not shown (the mockup has no such column; the topocentric option is a ZOD-SET-006 control). The task file's "Lunar node" label is used (the specification says "Ascending node"). The kit's wording also shortens "Geocentric (from the center of the Earth)" to "Geocentric", "Mean by default, true as a setting option" to "Mean" and "delta T" to "ΔT". This reading is the same one ABT-002 took; the product owner confirms it at plan approval. It is recorded in the task Notes as a reading, not as a change to the criterion.
- **D3: the Date range row keeps the specification's phrasing (owner choice, D22).** The row says "The coverage of the packaged data files…" and shows no year, although ZOD-FND-011 fixed 1900-01-01 to 2100-12-31. The range then lives in one place (`SupportedDateRange`) and cannot drift from the row. A test pins that no Method value contains any ASCII digit (the kit's strings have none), which also catches an invented number or a year written with separators.
- **D4: one shared table panel.** `AboutTablePanel` (`apps/astro_mobile/lib/src/about/about_table_panel.dart`) takes a title, header labels, desktop and phone flex lists and rows of strings; first column weight 500 in the text colour, the others `text-2`; compact density on a phone, regular otherwise; `ZodiannTableCellAlign.top`; `ZodiannPanel(bodyPadding: zero, clipBehavior: antiAlias)`. This is a behaviour-preserving move of ABT-002 code, so ABT-002's tests must pass unchanged.
- **D5: column proportions.** The screenshot's Parameter column is about 148 of 594 px and Value about 445 (the Parameter text "Reference frame" wraps to two lines): desktop flex 1 : 3. The phone proportion started at 2 : 3 and settled at 1 : 3 against `responsive/mobile/about-sources_mobile_*` (its Parameter names wrap), in Task 4.
- **D6: bidi isolation is not built here.** As ABT-002 D1: ZOD-L10-006 isolates the Latin runs (UTC, ΔT, the Latin tokens) at render time in the Hebrew build; this task ships plain text, and the Hebrew render is recorded as hand-off evidence. The Latin runs in this table are "UTC" and "ΔT" (inside the Time row only).
- **D7: placement.** The About column stays a single column: hero, `s5`, Computation sources, `s5`, Method settings, `s5`, Not advice, `s5`, Privacy. The mockup's two-column desktop grid (Gann method and the cards on the right) belongs to ZOD-ABT-004 and the layout task that builds it; not here.
- **D8: accessibility and language.** The table inherits its table, cell and column-header semantics; the panel title is a semantics header; nothing is tappable; logical alignment only, so the columns mirror in Hebrew by direction.

## Scope

In: `about_table_panel.dart`, `about_method_panel.dart`, the `AboutSourcesPanel` refactor, the panel on `AboutScreen`, the strings (both ARBs and regenerated l10n), tests, the ABT-003 task Notes and status, the ZOD-SET-006 hand-off note, `TASKS.md`, PROGRESS.
Out: the live node and source binding (D1), the bidi isolation (D6), the two-column grid (D7), the Gann, licenses and other blocks, any change to `shared_ui`.

## Execution

Sequential, native (`executing-plans`). No independent work: the shared panel, the new panel and the screen all edit the same ARB pair and the same About files.

## Tasks

### Task 1: Copy (l10n)

- [ ] Test first in `apps/astro_mobile/test/about/about_method_copy_test.dart`: via `lookupZodiannLocalizations` for `Locale('en')` and `Locale('he')`, the title, the two headers and the fourteen cells equal the kit's `meth` strings exactly (D2), in order. Add a test that no English or Hebrew Method value contains any ASCII digit (`RegExp(r'[0-9]')`, D3). Run: fail (keys missing).
- [ ] Add keys `aboutMethodTitle`, `aboutMethodColParameter`, `aboutMethodColValue` and `aboutMethod{Viewpoint,PositionType,ReferenceFrame,LunarNode,Time,DateRange,Retrograde}{Name,Value}` with `@` descriptions to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`, next to the `aboutSources*` keys; regenerate with `flutter gen-l10n` in `packages/shared_ui` and commit the regenerated `zodiann_localizations*.dart`. Run: pass; also `melos run l10n:check` and `dart test test/architecture/arb_keys_test.dart` (repo root).

### Task 2: Extract the shared table panel (refactor; the existing tests are the net)

- [ ] Run `test/about/about_sources_panel_test.dart` and `about_screen_test.dart` first and record the green baseline.
- [ ] Create `AboutTablePanel({required String title, required List<String> headers, required List<double> flex, required List<double> phoneFlex, required List<List<String>> rows})` by moving the build logic of `AboutSourcesPanel` (D4); rewrite `AboutSourcesPanel` keeping its `const AboutSourcesPanel({super.key})` constructor, with `build` reading the strings and passing its four rows, its headers and its `[4, 5, 3]` / `[4, 4, 3]` flex. Keep `AboutSourcesPanel` and its public name. Run: the same two test files pass unchanged.

### Task 3: The method panel (TDD)

Tests first in `test/about/about_method_panel_test.dart`, same shape as `about_sources_panel_test.dart` (`pumpAt` from `test/support/page_harness.dart`, `loadPlexFonts`).

- [ ] Title and the two headers; seven rows in the order of D2 (`find.byType(ZodiannTableRow)` finds 7, tops ascend); first column weight 500 in `text`, the value column `text-2`, not weight 500; at 1440 the columns share the width 1 : 3 (x offsets, as the sources test); at 390 compact inline padding 10, no overflow, the long Value cells wrap, panel inset 16; at text scale 2.0 at 390 and 1440 no overflow and the last row stays inside the panel; Hebrew mirrors (Parameter at the right edge, Value left of it); light and dark pump with no overflow in both languages; the title is a semantics header (same assertion as `about_sources_panel_test.dart:185`); the phone column-share test is named "phone: columns share 1 : 3 (the mockup, D5)" (first 2 : 3, settled in Task 4). Run: fail.
- [ ] Implement `class AboutMethodPanel extends StatelessWidget` (`const AboutMethodPanel({super.key})`) in `about_method_panel.dart` as a caller of `AboutTablePanel` with D2 rows and D5 flex `[1, 3]` / `[2, 3]`. Run: pass.

### Task 4: The screen, then visual and device verification

- [ ] Tests first in `test/about/about_screen_test.dart`: the blocks run hero, sources, Method settings, Not advice, Privacy, each 20 apart, equal widths; the Method panel keeps the 1180 cap and the phone gutter 16; the Hebrew screen shows the Hebrew Method rows; `AboutNote` count stays 2. Update the existing "blocks run" test accordingly. Run: fail.
- [ ] Add `const SizedBox(height: ZodiannSpace.s5), const AboutMethodPanel()` after `AboutSourcesPanel` in `AboutScreen` (keep the `about-page` key and frame). Run the about tests, then `screen_switch_test.dart` and `app_router_test.dart`.
- [ ] Throwaway render under `test/` (deleted, never committed; leave the two untracked `ui016/ui017` previews alone). Compare with the desktop en dark, he dark and he light mockups: head, header labels, weights and colours, row padding, the Parameter wrapping at "Reference frame", column proportions (settle D5's phone flex), divider and last-row rule. Record each deviation and why. Render Hebrew and record how "UTC" and "ΔT" sit unisolated (hand-off evidence for ZOD-L10-006, D6).
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace the installed app): scroll About in Hebrew dark and confirm wrapping and no clipping (English cannot be switched on the device until ZOD-L10-003; record English as host-verified). If the phone is unavailable, record host-verified only.

### Task 5: Verification and documentation

- [ ] Run, one package at a time (low memory; the pinned SDK called by path, since the FVM launcher swallows exit codes): `flutter test` in `apps/astro_mobile` (about, l10n and router tests, then the whole package), `flutter test` in `packages/shared_ui` (the l10n change), `dart test test/architecture` at the repo root, `flutter analyze`, `dart format --set-exit-if-changed`. Record command, exit code, counts and the commit they cover. After an interruption, rerun only what is left.
- [ ] Documentation, only after verification: ABT-003 task file Status "In Progress (criterion 1's live node/source part open until ZOD-SET-006)" and Notes (the D1 deferral, D2 reading of criterion 1, D3, D6 hand-off); the same Status in `TASKS.md`; a Notes line in the ZOD-SET-006 task file (when the node and source controls exist, `AboutMethodPanel`'s Lunar node value and the ephemeris source shown must read the live setting, and the export Details shows the same; the node type and source shown are read from the setting SET-006 adds, never kept in a local copy, and the new key still has to be added to `BackupFile` and `_showSettings` as its Notes already require; the Lunar node row's string then becomes a parameter); a Notes line in ZOD-L10-006 (the Method panel's "UTC" and "ΔT" runs are an optional second consumer; isolate at render time, not in the ARB strings; ABT-003 does not wait for it and no dependency edge is added); `docs/PROGRESS.md` (plan path, decisions, verification, git state). Do not change any acceptance criterion. Keep approval history out of the docs.
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- The Task 2 refactor touches working ABT-002 code: mitigated by running its tests before and after, unchanged.
- The ABT-003 task could be mistaken for Done: it ships In Progress with the open clause recorded in three places (task file, `TASKS.md`, PROGRESS).
- Hebrew renders unisolated until ZOD-L10-006 (D6); "ΔT" and "UTC" inside a Hebrew sentence may look scrambled in the interim. Accepted and recorded.
- The phone column proportion is a guess until rendered (D5); settled in Task 4.
- An iOS render is not verified (no macOS access).

## Plan review

### Round 1

- Verdict: approve after corrections. No Critical finding; no needs-user-decision item.
- I1 applied: the device step covers Hebrew dark only; English is host-verified until ZOD-L10-003 (Task 4).
- I2 applied: D2 states the shortened wording against the specification and that the owner confirms this reading at plan approval; recorded in the task Notes as a reading.
- I3 applied: the no-invented-value test checks for any ASCII digit, not a four-digit year (D3, Task 1).
- M1 applied (the constructor stays const; `build` reads the strings), M2 applied (same assertion as the sources test), M3 applied (phone share test named provisional), M4 applied (L10-006 note says optional second consumer, no dependency edge), M5 applied (SET-006 note: read the live setting, no local copy, `BackupFile` and `_showSettings`).
- Open items: none. Round 2 not needed: no Critical or Important finding changed an interface or behaviour beyond a stricter test and a corrected device step.

### Independent whole-branch review (after implementation)

- Verdict: approve. No Critical or Important finding. Minor: the PROGRESS test count (81, fixed) and the plan's phone-share wording (fixed) applied; deferred: length asserts in `AboutTablePanel` (a `const` constructor cannot assert list lengths), a weak last-row-inside-panel assertion in the text-scale test (the exception check is the guard, as in ABT-002), and the mixed package/relative import style in `lib/src/about`.
