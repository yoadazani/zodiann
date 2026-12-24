# ZOD-ABT-002 Build the Computation sources table: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the "Computation sources" panel to the About screen: a panel head and a three-column table (Source, Role, Accuracy) with the four rows of the kit and of the specification's "Data sources, in order of priority" table, in English and Hebrew.

**Architecture:** App layer plus one small, backward-compatible addition to the shared table row (top-aligned, wrapping cells, D3). A new `AboutSourcesPanel` widget in `apps/astro_mobile/lib/src/about/about_sources_panel.dart` composes `ZodiannPanel` + `ZodiannPanelHead` + `ZodiannTable`. `AboutScreen` inserts it after the hero. Strings go in both ARBs (L-8: no literals). No new dependency.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos.

**Spec / sources:** "Data sources, in order of priority" (specification, ~line 350) and Appendix F; MASTER §9 and §10 "Tables"; `design-reference/zodiann/_source/about.html` lines 8-30 (`.tbl td`, `.grid2`) and 31-62 (rows, `tbl`, the panel); `kit.js` lines 76 and 140 (`sources`, `role`, `accuracy`), 149 (`bidi`); screenshots `screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`.

## Decisions

- **D1: the bidi isolation is not built here.** ZOD-ABT-002 and ZOD-L10-006 list each other as a dependency, and L10-006 also needs ZOD-L10-004 (Not Started). This task ships the table with plain text in both languages. Acceptance criterion 2 (Latin names isolated in the Hebrew build) stays open and is closed by ZOD-L10-006, which owns the isolation helper and its app-wide audit (its own criterion 1 names "About sources"). The task stays In Progress until then, as ZOD-ABT-005 did for XLS-006. No isolate code is added here. A Notes line on both task files records the hand-off. Task 4 records, from a Hebrew render, what the unisolated text looks like (evidence for L10-006), without altering the rows.
- **D2: rows and copy are the kit's, which follow the task file; they shorten the specification's wording (see below).** The four rows, in the kit's wording (the design reference names the exact rows and columns):

  | | Source | Role | Accuracy |
  |---|---|---|---|
  | en | Swiss Ephemeris, JPL data files | Primary source | Sub-arcsecond |
  | en | Swiss Ephemeris, Moshier | When the files are missing, with a message | Lower than the files |
  | en | astronomy-engine | Backup and test comparison | An arcminute or better |
  | en | JPL Horizons | Reference data for tests only | The reference |
  | he | Swiss Ephemeris, קובצי JPL | מקור ראשי | מתחת לשנייה קשת |
  | he | Swiss Ephemeris, Moshier | כשהקבצים חסרים, עם הודעה | נמוך יותר מהקבצים |
  | he | astronomy-engine | גיבוי ובדיקות השוואה | דקת קשת או טוב יותר |
  | he | JPL Horizons | נתוני ייחוס לבדיקות בלבד | מקור הייחוס |

  The specification table's Limitation column is not shown and its wording is longer ("Intermediate mode when the files are missing", "Expected accuracy", "astronomy-engine (C version, via FFI)"). Criterion 1 is read as "the same four rows and meaning as the spec, wording per the mockup and the task file"; this is the reading recorded in the task Notes; the criterion text is unchanged. Panel title "Computation sources" / "מקורות החישוב"; headers "Source / Role / Accuracy" and "מקור / תפקיד / דיוק". Keys: `aboutSourcesTitle`, `aboutSourcesColSource`, `aboutSourcesColRole`, `aboutSourcesColAccuracy`, and twelve cell keys `aboutSource{Swiss,Moshier,Engine,Horizons}{Name,Role,Accuracy}` (names are product names; the keys exist so the Hebrew "קובצי JPL" can differ). Each has an `@` description citing the kit key and Appendix F.
- **D3: the shared table row needs top-aligned, wrapping cells.** The kit's `.tbl td` here is `white-space: normal; padding-block: 10px; vertical-align: top` (about.html line 12) and the screenshot shows wrapped two-line cells aligned to the top. `ZodiannTableRow` today centres every slot vertically (`Align(centerStart)`), is nowrap and ellipsized, and is 44 high. Two cells wrapping to different line counts would therefore look different from the reference. Add one opt-in parameter to `ZodiannTable` and `ZodiannTableRow`: `ZodiannTableCellAlign { center (default), top }` (name settled at implementation), which for `top` aligns slots to the start-top, adds the block padding inside the slot (new token `ZodiannSize.tableCellBlockPadding = 10.0`, doc comment citing about.html line 12 `.tbl td padding-block: 10px`; do not reuse `tableHeaderPadding`; update any token test that pins the token list), and lets the cell wrap (the caller passes a wrapping `Text`; `softWrap: true`, `maxLines: null` set by the row's `DefaultTextStyle` in that mode). The 44 px minimum height stays in the new mode, a deliberate deviation from the kit's `height: auto` (a one-line row is about 41 to 42 there), so the rows match the other tables; Task 4 records it. The default keeps every existing table byte-identical (the wheel positions and crossings tables, the goldens). ZOD-ABT-003 (Method settings) will reuse it. This is a shared component change: add a case (four goldens: dark and light, en and he) to the existing table spec in `specs/display_specs.dart`; the guard (`golden_coverage_guard_test`) already covers `ZodiannTableRow` by name and then requires exactly those four images and doc-comment updates. If the executor finds the change larger than this (for example the row height cannot grow cleanly), stop and bring it back as a plan change rather than building a private table in the app.
- **D4: cell styling.** First column: `text` colour, weight 500 (kit `td:first-child`; IBM Plex is bundled at 500). Columns two and three: `text-2` (the kit's `.muted`). Cell size is the body role (14). Use `ZodiannTableDensity.compact` (padding 10, text 13) when `ZodiannLayout.of(context) == ZodiannLayout.phone`, otherwise `regular`. The kit's rule is 12 px padding at `max-width: 700px` (about.html line 27); the token's 10 and the layout's phone breakpoint differ, and this is accepted and recorded in Task 4. No new density is added; exactly 12 would be a shared-table scope change, to be raised as a plan change. Header labels are the table's own.
- **D5: panel structure and placement.** `ZodiannPanel(clipBehavior: Clip.antiAlias)` with `ZodiannPanelHead(title: …)` above the table, as the table's doc comment prescribes. Column widths: the screenshot's proportions are about 1.4 : 1.3 : 1 (Source about 197, Role about 245, Accuracy about 136 of 594); settled in Task 4 against the mockup renders as flex 4 : 5 : 3 on desktop (Role the widest; Source 197, Role 244, Accuracy 152 of 594) and 4 : 4 : 3 on a phone (the kit's auto layout gives Source more there, so a source name wraps to two lines). The 7 : 6 : 5 first guess was wrong. Placement follows ABT-006's D3: the screen is one column today, so the panel goes directly under the hero with `ZodiannSpace.s5` between blocks (the sources panel is first in the kit's left column, so it precedes Not advice and Privacy). The two-column desktop grid (kit `grid2`, `1.15fr 1fr`) is not built here; it belongs to the task that completes the second column, as ABT-006 stated. No new layout code.
- **D6: accessibility.** The table inherits its `table`, `cell` and `columnHeader` semantics. The panel title is a semantics header (the head's contract). Nothing is tappable. Text scale 2.0 wraps; nothing clips (the rows grow).
- **D7: language.** No hard-coded direction: logical alignment only; the column order mirrors in Hebrew by direction alone.

## Scope

In: `about_sources_panel.dart`, the panel on `AboutScreen`, the strings (both ARBs and regenerated l10n), the shared table's top-align mode with its tests and golden spec, tests, the task-file Notes, PROGRESS and TASKS.
Out: bidi isolation (D1, ZOD-L10-006), the Method, Gann, licenses blocks, the two-column grid, any link or interaction on a row.

## Execution

Sequential, native (`executing-plans`). No independent work: the table change feeds the panel and both edit the same ARB pair and `AboutScreen`.

## Tasks

### Task 1: Copy (l10n)

- [ ] Test first in `apps/astro_mobile/test/about/about_sources_copy_test.dart`: via `lookupZodiannLocalizations` for `Locale('en')` and `Locale('he')`, every string of D2 equals the kit's exactly (title, three headers, twelve cells). Run: fail.
- [ ] Add the keys and `@` entries to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`; regenerate with `flutter gen-l10n` in `packages/shared_ui`, commit the regenerated `zodiann_localizations*.dart`. Run: pass; also `melos run l10n:check` and `dart test test/architecture/arb_keys_test.dart` (repo root).

### Task 2: Shared table, top-aligned wrapping cells (TDD)

- [ ] Read `zodiann_table.dart` and `zodiann_table_column.dart` and the existing table tests and goldens first; list every consumer (`wheel_positions_table.dart`, `wheel_crossing_results.dart`).
- [ ] Token test first: in `packages/shared_ui/test/theme/dimensions_test.dart` add a case asserting `ZodiannSize.tableCellBlockPadding == 10` and that `about.html` has `.tbl td { … padding-block: 10px …}`; run: fail; then add the token with its doc comment.
- [ ] Tests first in `packages/shared_ui/test/widgets/` (beside the existing table tests): in the new mode a cell of two lines and a cell of one line both start at the row's top plus 10; the row height is the tallest cell plus 20 and never below the existing minimum; a wrapped cell is not ellipsized; the divider and last-row rule are unchanged; in RTL the start edge mirrors. In the default mode a regression test pins the existing geometry (row 44, centred cells). Run: fail.
- [ ] Implement the opt-in (D3), doc comments included. Run: pass. Add a case (four images) to the existing `tableSpec` in `specs/display_specs.dart`; regenerate only those four, update `MANIFEST.sha256` and `UPDATES.md` per the harness rules, and confirm the existing `ZodiannTable/states.*` images are unchanged. Run `packages/shared_ui` tests, then the `feature_wheel` tests (consumers), one package at a time.

### Task 3: The panel and the screen (TDD)

Tests first in `test/about/about_sources_panel_test.dart` and `about_screen_test.dart`, with `pumpAt` from `test/support/page_harness.dart`.

- [ ] Panel: the title and three headers; four rows in the order of D2; first column weight 500 and `text`, others `text-2`; at 1440 the three columns keep the D5 proportions; at 390 (compact) no overflow and the long Role cells wrap to two lines; at text scale 2.0 at 390 and 1440 no overflow and nothing clipped; Hebrew (rtl) mirrors the column order (Source at the right edge); light and dark pump with no overflow. Run: fail.
- [ ] Implement `AboutSourcesPanel` from D2, D4 and D5. Run: pass.
- [ ] `AboutScreen` (keep the `about-page` key and frame): hero, `s5`, the sources panel, `s5`, Not advice, `s5`, Privacy. Update `about_screen_test.dart`: the order, the 1180 cap and the phone gutter for the panel, and the existing assertion that counts `AboutNote` widgets (it stays 2). Run the about tests, then `screen_switch_test.dart` and `app_router_test.dart` (About is pumped through the real router there).

### Task 4: Visual and device verification

- [x] Throwaway render under `test/` (deleted, not committed); do not commit it. Leave the two untracked `ui016/ui017` previews alone.
- [ ] Compare the host render with desktop en dark, he dark, he light and the phone mockups under `responsive/mobile/`: panel head, header labels, cell weights and colours, vertical padding, column proportions (settle D5's flex), the compact inline padding (D4), the divider and the last-row rule. Record each deviation and why, including the 44 px minimum row height (D3) and the compact padding (D4).
- [ ] Render Hebrew and record how the Latin names sit unisolated (hand-off evidence for L10-006, D1). Do not change the rows.
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace the installed app): scroll About in English and Hebrew dark, confirm wrapping and no clipping. If the phone is unavailable, record host-verified only.

### Task 5: Verification and documentation

- [ ] Run, one package at a time (low memory; the pinned SDK by path, since the FVM launcher swallows exit codes): `flutter test` in `packages/shared_ui`, in `packages/feature_wheel`, then in `apps/astro_mobile` (the about, l10n and router tests, then the whole package); `dart test test/architecture` at the repo root; `flutter analyze`; `dart format --set-exit-if-changed`. Record command, exit code, counts and the commit they cover. Rerun only what an interruption left unrun.
- [ ] Update the ZOD-ABT-002 task file Status ("In Progress (criterion 2 open until ZOD-L10-006)", also in `TASKS.md`) and Notes (D1 hand-off; the criterion 1 evidence; D3 shared change), the ZOD-L10-006 task Notes (the About sources table exists; isolate its four Latin names at render time (a widget or helper), not by changing the ARB strings, so the kit-exact copy test stays valid; this is its dependency on ABT-002 resolved from the other side), `TASKS.md` (In progress) and `docs/PROGRESS.md` (plan path, decisions, verification, git state). Do not alter any acceptance criterion. Keep approval history out of the docs.
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- D3 touches a shared component: mitigated by an opt-in default that leaves existing tables and goldens unchanged, and by running the consumer packages.
- Hebrew renders unisolated until ZOD-L10-006 (D1); a mixed-direction row may look scrambled in the interim. This is accepted and recorded, not hidden.
- Column proportions and the compact padding are read from a screenshot, not tokens; settled in Task 4.
- An iOS render is not verified (no macOS access).
- ZOD-ABT-003 reuses D3's mode; its task must not redefine it.

## Plan review

### Round 1

- Verdict: needs user decision, then approve after corrections. No Critical finding.
- I1 applied: the 10 px cell block padding is a new `ZodiannSize.tableCellBlockPadding` token (the no-magic-dimensions guard forbids a literal), not a reuse of `tableHeaderPadding` (D3, Task 2).
- I2 applied: compact density is `ZodiannTableDensity.compact` on `ZodiannLayout.phone`, otherwise regular; the kit's 12 px at 700 px differs and is accepted and recorded; no new density (D4).
- M1 applied: the golden case is four images added to the existing table spec in `display_specs.dart`. M2 applied: the 44 px minimum height is a stated, recorded deviation (D3, Task 4). M3 applied: ZOD-L10-006 isolates at render time, not in the ARB strings. M4 applied: Status "In Progress (criterion 2 open until ZOD-L10-006)" in the task file and `TASKS.md`.
- N1 (needs user decision) resolved: mockup wording, three columns, no Limitation column; criterion 1 is read as "the same four rows and meaning as the spec, wording per the mockup and the task file" (D2).

### Round 2

- Verdict: approve. No Critical or Important findings; I1, I2, M1 to M4 and N1 verified resolved against the code; no stale wording.
- M5 applied: Task 2 starts with the token test in `test/theme/dimensions_test.dart`, then the token. M6 applied: Task 2's golden step names the existing `tableSpec` and its four images.
- Open items: none.
