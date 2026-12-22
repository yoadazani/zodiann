# ZOD-DAT-001 Saved Squares List Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the blank `/saved` stub with the Saved squares screen: head (title, "N of 100 saved", primary "Save current square"), one hairline panel with a row per saved square (52 px thumbnail of the real highlight pattern, name, mode tag, size, anchor, "Updated <date>", Open, rename and delete buttons), the phone overflow (⋮) layout, the empty state, and the "All data stays on this device" footer. The row actions and the Save button are **shown but disabled**; ZOD-DAT-002, 003, 004 and 005 enable them.

**Architecture:** App layer only (`apps/astro_mobile/lib/src/saved/`), like `settings/`. A `savedSquaresProvider` (autoDispose `FutureProvider<List<SquareConfig>>`) reads `squareStoreProvider`; no store bound (`null`, the case until ZOD-DAT-002) means an empty list. The screen is built from `ZodiannPanel`, `ZodiannTag`, `ZodiannButton`, `ZodiannIconButton` and a new `SavedSquareThumbnail` (a `CustomPainter` that reuses `spiralCell`, `classifyHighlight`, `highlightRuleFor` and `SquareColors`). Row text comes from pure functions so it is unit-testable.

**Tech Stack:** Flutter / Dart, Riverpod, `go_router`, `shared_ui` (ARB localization, tokens, widgets), `gann_core`, `feature_square` (anchor text formatters).

**Task:** `docs/development/settings-persistence/ZOD-DAT-001-build-the-saved-squares-list-screen.md`. **Spec:** DATA-2, UC10 (`assets/zodiann-specification.md`); `design-reference/zodiann/MASTER.md` §9. **Design:** `screens/03-saved-squares_desktop_en_dark.png`, `he_dark`, `he_light` (there is no English light screenshot), `components/components_dark.png` ("Dialogs, drawer items and empty state"), `_source/saved.html` and `_source/kit.css` (`.mini`, `.empty`).

## Global Constraints

- No text literal in widgets, no colour or dimension literal (guards `no_text_literals_test.dart`, `color_literals_test.dart`, `dimension_literals_test.dart`); every string is an ARB key in both `app_en.arb` and `app_he.arb` (key-parity guard), each with a `description` in the English file.
- Feature code never touches `shared_preferences` or drift (DATA-1): the screen reads only `SquareStore` through `squareStoreProvider`.
- Controls keep the 44 px touch target and 8 px between targets (`ZodiannButton`/`ZodiannIconButton` do). Directional widgets only, so Hebrew mirrors by itself; **the thumbnail is always left to right** (kit `.mini { direction: ltr }`, SQ-8).
- A new widget in `shared_ui` needs a golden spec; this plan adds none there (all new widgets are app-level).
- Tests: low-memory machine, one package at a time; call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`); never overwrite or remove an installed app on a device.
- No public-repo device identifiers in any doc or commit. Never stage `apps/astro_mobile/tool/ui016_preview.dart` or `ui017_preview.dart`.

## Facts established while planning (2026-12-22)

- **Dependencies are Done:** ZOD-UI-014 (`ZodiannPanel`), ZOD-UI-009 (`ZodiannTag`), ZOD-NAV-003 (routes). Base `main` at `f9e466d`.
- `appScreenFor` maps `AppRoute.saved` to `ScreenStub`; `screenSavedTitle` / `screenSavedSubtitle` (top bar) already exist in the ARB files. The top bar already draws "Saved squares / Stored on this device"; the mock also draws the page heading (`h2.section-title`, 26/600) under it, so this screen does too.
- `SquareStore.list()` returns every readable square, newest `updatedAt` first, then by id; it throws `StorageException` on failure. `squareStoreProvider` is `Provider<SquareStore?>`, `null` by default; **ZOD-DAT-002 binds it** (its Notes). This task does not.
- `SquareConfig` carries `name`, `mode` (`SquareMode.numbers|dates|dateTime`), `anchor` (`OffsetDateTime?`, with its saved offset; `wallClock` is the anchor's own wall time), `size`, `highlights`, `updatedAt` (UTC).
- The size control's presets are 9, 13, 17 and 21 (`SquareSizeMode`), anything else is Custom (`squareSizeCustom` key exists).
- `formatAnchorDate` / `formatAnchorDateTime` (`feature_square`, `square_anchor_text.dart`, exported; interim until ZOD-L10-010) give `dd/mm/yyyy` in English and `d.m.yyyy` in Hebrew, `HH:mm` for date and time: exactly the mock's anchor text. `formatCellDate` (`gann_core`) gives the mock's `9.11.26` for "Updated".
- Icons exist: `pencil`, `trash`, `more`, `save` (the bookmark in the mock's Save button), `shield`, `grid`, `check`.
- The mock's `miniSquare(side, 52)` draws `min(side, 13)` cells per side; `.mini i` uses `cell-fill`, `axis`, `diag`, `eighth-fill`, `center` (and `today`) from `SquareColors` (`cellFill`, `cellLine`, `axis`, `diag`, `eighthFill`, `center`, `today`).
- The mock's own rows are inconsistent: the 43×43 row has no "(Custom)" and the 25×25 row has it (see D3).

## Decisions

Plan defaults (the owner may change them; none changes a task file):

- **D1. Row actions and Save are disabled placeholders.** Open, rename, delete and "Save current square" render with `onPressed: null` (the disabled state, as SET-005 did for Export and Import). Row and screen widgets take nullable callbacks (`onOpen`, `onRename`, `onDelete`, `onSave`), so each later task passes one and nothing here is rewritten.
- **D2. No store is bound here.** The list is empty on a device until ZOD-DAT-002 binds `squareStoreProvider`. Rows are verified with a fake `SquareStore` in tests and a preview (Task 5); the phone check shows the empty state.
- **D3. Size label.** `NxN`, plus ` (Custom)` when the size is not 9, 13, 17 or 21. The 43×43 mock row is treated as a mock slip (the rule is the one the Size control uses).
- **D4. Thumbnail.** Draws `min(size, 13)` cells per side, as the mock does (a 43-cell pattern is 1 px cells at 52 px); the pattern is the real one, from `classifyHighlight(spiralCell(n))` restricted by the square's own `highlights`: a category with no rule in `highlights` is not coloured, as on the canvas. **Colour is fixed per category** (`axis`, `diag`, `eighthFill`; the canvas does not read `rule.colorToken` either: it only gates colouring through `highlightRuleFor`); the center is `center` (amber). **No today cell**: it is live state, not part of a saved square. Decorative: excluded from semantics.
- **D5. Anchor and Updated.** Anchor text uses the anchor's own wall clock (`anchor.wallClock`, DATA-4), date only in Dates mode, date and time in Date-and-time mode, absent in Numbers mode. Updated is `updatedAt` shifted to the device zone, formatted by `formatCellDate`. The zone is read from `squareTimeZoneProvider` (`feature_square`, exported; the project's injectable zone) by the row's parent and passed to `savedUpdatedText`; every row and screen test overrides it with `FixedOffsetTimeZone(0)`, never the machine's zone.
- **D6. Read failure.** A `StorageException` from `list()` shows an inline message and a "Try again" button (invalidates the provider) in place of the list; the store's reporter has already raised the storage banner (ZOD-NFR-014). It never shows the empty state, which would read as "nothing saved". While loading, the head shows and the body is blank (no spinner; a local read is instant); the counter reads `0 of 100 saved` until the read completes.
- **D7. Phone.** Breakpoint `phone` (the app's own, not the mock's 700 px): the head stacks with a full-width Save button, the row becomes thumbnail 44 px, text, then one ⋮ button that opens a menu of Open, Rename, Delete (all disabled for now); the "Updated" column is hidden, as in the mock. Compact typography (`saved.html` phone rules): row padding `s3 s4`, gap `s3`, name `fs-md`, meta `fs-xs` with gap `4px s3`. Tablet and desktop use the four-column row. Max content width 1080 (`saved.html` `.content`).
- **D8. Hook seams.** `onSave` is `null` until DAT-002; the row's callbacks are `null` until DAT-003/004/005. The "Open the Square of Nine" empty-state button is live: `context.go(AppRoute.square.path)`.
- **D9. Counter.** `N of 100 saved` with `N = list.length`, the cap constant `savedSquaresCap = 100` in this feature's file (DATA-2). ZOD-DAT-006 owns the storage-layer cap and live updates; this task only displays the count of what was read.
- **D10. Refresh.** `autoDispose`, so each visit to `/saved` re-reads the store (so "Delete all data" and later save/delete need no extra wiring here).

## Execution mode

Sequential, native (`executing-plans`). No subagents: the thumbnail, row, screen and strings are small and share the same files and ARB keys. Plan review and the whole-branch code review apply in full.

## File Structure

| File | Change |
|---|---|
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (+ generated) | new `saved*` keys (Task 1) |
| `apps/astro_mobile/lib/src/saved/saved_squares_provider.dart` | **new**: `savedSquaresCap`, `savedSquaresProvider` |
| `apps/astro_mobile/lib/src/saved/saved_square_text.dart` | **new**: pure row text (size, anchor, updated) |
| `apps/astro_mobile/lib/src/saved/saved_square_thumbnail.dart` | **new**: `SavedSquareThumbnail` |
| `apps/astro_mobile/lib/src/saved/saved_square_row.dart` | **new**: `SavedSquareRow` |
| `apps/astro_mobile/lib/src/saved/saved_squares_screen.dart` | **new**: `SavedSquaresScreen` (head, list, empty, error, footer) |
| `apps/astro_mobile/lib/src/navigation/app_router.dart` | `AppRoute.saved => const SavedSquaresScreen()`; fix the doc comment |
| `apps/astro_mobile/test/saved/*.dart` | **new** tests per task; `test/navigation/*` only where one asserts the saved stub |
| `docs/development/settings-persistence/ZOD-DAT-001-*.md`, `-002-`, `-003-`, `-004-`, `-005-`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | Task 6 |

## Task 1: Strings

New keys (English; Hebrew from `kit.js` `he` where marked K, else drafted here for the owner to confirm):

| Key | English | Hebrew |
|---|---|---|
| `savedCount` (`{count}`, `{max}`) | {count} of {max} saved | {count} מתוך {max} שמורים (K) |
| `savedSave` | Save current square | שמירת הריבוע הנוכחי (K) |
| `savedOpen` | Open | פתיחה (K) |
| `savedUpdated` | Updated | עודכן (K) |
| `savedRename` (`{name}`) | Rename {name} | שינוי שם: {name} |
| `savedDelete` (`{name}`) | Delete {name} | מחיקה: {name} |
| `savedMore` (`{name}`) | More actions for {name} | פעולות נוספות עבור {name} |
| `savedMenuRename` | Rename | שינוי שם (K) |
| `savedMenuDelete` | Delete | מחיקה (K) |
| `savedSizeMeta` (`{side}`) | {side}×{side} | {side}×{side} |
| `savedSizeMetaCustom` (`{side}`) | {side}×{side} (Custom) | {side}×{side} (מותאם) (K) |
| `savedAnchorMeta` (`{anchor}`) | Anchor {anchor} | עוגן {anchor} (K) |
| `savedEmptyTitle` | No saved squares yet | אין עדיין ריבועים שמורים |
| `savedEmptyBody` | Build a square, then use Save to keep its mode, anchor and size here. | בנו ריבוע ואז שמרו אותו כדי לשמור כאן את המצב, העוגן והגודל שלו. |
| `savedEmptyAction` | Open the Square of Nine | פתיחת ריבוע התשע |
| `savedLoadError` | Saved squares could not be read. | לא ניתן היה לקרוא את הריבועים השמורים. |
| `savedLoadRetry` | Try again | נסו שוב |

Mode names reuse `squareModeNumbers`, `squareModeDates`, `squareModeDateTime`; the footer reuses the existing `drawerOffline` ("All data stays on this device" / "כל הנתונים נשארים במכשיר"), so no footer key is added. Provenance: the English empty-state copy is the component sheet's (`components.html:204`); the Hebrew rows marked K come from `kit.js` (`savedCount`, `saveCurrent`, `open`, `updated`, `rename`, `del`, `offline`, `custom`, `anchor`); the error copy and the Hebrew empty-state copy are drafted here (open item for the owner).

- [ ] Write `packages/shared_ui/test/l10n/saved_squares_test.dart` first (pattern of `settings_your_data_test.dart`): pins every row above verbatim in en and he, including the placeholder output (`savedCount(7, 100)` is "7 of 100 saved"). Run `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter test test/l10n/saved_squares_test.dart`: FAIL (getters missing).
- [ ] Add the keys to both ARB files with English `description`s and regenerate: `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter gen-l10n`. Re-run the test: PASS.
- [ ] From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture/l10n_key_parity_test.dart test/architecture/arb_keys_test.dart`: PASS.
- [ ] Commit: `feat(ZOD-DAT-001): strings for the Saved squares screen`.

## Task 2: Row text (pure)

**Files:** create `apps/astro_mobile/lib/src/saved/saved_square_text.dart`; test `apps/astro_mobile/test/saved/saved_square_text_test.dart`.

**Interfaces:** Produces
- `bool isPresetSize(int size)` (9, 13, 17, 21).
- `String? savedAnchorText(SquareConfig c, {required bool hebrew})`: `null` in Numbers mode; `formatAnchorDate(c.anchor!.wallClock, …)` in Dates; `formatAnchorDateTime` in Date and time.
- `String savedUpdatedText(DateTime updatedAtUtc, LocalTimeZone zone)`: `formatCellDate(localWallClock(updatedAtUtc, zone))`. Callers pass `ref.watch(squareTimeZoneProvider)`.

- [ ] Tests (red first): `isPresetSize` true for 9, 13, 17, 21 and false for 3, 11, 25, 43, 61; Numbers config gives `null`; a Dates config anchored `2022-01-04` gives `04/01/2022` (en) and `4.1.2022` (he); a Date-and-time config gives `01/11/2026 00:00` (en) and `1.11.2026 00:00` (he); the anchor shows its **own** wall clock: an anchor `2026-03-20T00:00+05:00` shows `20/03/2026` whatever the device zone (DATA-4); `savedUpdatedText(DateTime.utc(2026, 11, 9, 23, 30), FixedOffsetTimeZone(120))` is `10.11.26` (the zone shift crosses midnight) and with `FixedOffsetTimeZone(0)` is `9.11.26`. Run `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter test test/saved/saved_square_text_test.dart`: FAIL.
- [ ] Implement the three functions; re-run: PASS.
- [ ] Commit: `feat(ZOD-DAT-001): row text for saved squares`.

## Task 3: The thumbnail

**Files:** create `saved_square_thumbnail.dart`; test `test/saved/saved_square_thumbnail_test.dart`.

**Interfaces:** Produces `SavedSquareThumbnail({Key? key, required int size, required List<HighlightRule> highlights, double extent = 52})` and a pure `List<ThumbnailCell> thumbnailCells(int size, List<HighlightRule> highlights)` (row-major, `side = min(size, 13)`; `enum ThumbnailCell { plain, axis, diagonal, eighth, center }`).

- [ ] Tests (red first), `thumbnailCells`: side is `min(size, 13)` (size 9 gives 81 cells, 43 gives 169); the middle cell is `center`; **literal pins that do not call `classifyHighlight`, all using `defaultHighlightRules`** (so a wrong order, offset or center cannot pass by repeating the implementation): size 3 is `[diagonal, axis, diagonal, axis, center, axis, diagonal, axis, diagonal]` row-major; size 5 has exactly 8 `axis` cells (the row and column through the center, minus the center) and 8 `diagonal` cells (the two diagonals, minus the center); the size 43 list has 169 cells and equals the size 13 list; the number of `axis` cells in size 9 is the count derived once by hand from the spiral (the four axes, four rings: 16) and pinned as a literal; plus one cross-check that every cell equals `classifyHighlight(spiralCell(spiralNumberAt(x, y)))`; with `highlights` missing the `eighths` rule (use `defaultHighlightRules` minus that id) no cell is `eighth`, and with an empty list no cell but the center is coloured. Widget test: it is `52 × 52` under both `TextDirection.ltr` and `rtl`, and its painter is given the same cell list in both (the painter exposes its `cells` for the assertion), so the pattern never mirrors; it adds no semantics node (`ExcludeSemantics`). Run `flutter test test/saved/saved_square_thumbnail_test.dart`: FAIL.
- [ ] Implement: a `CustomPaint` painter reading `Theme.of(context).extension<SquareColors>()` (cell fill `cellFill`, gap `cellLine` 1 px, border radius 3, 1 px border, `axis`, `diag`, `eighthFill`, `center`), size `extent` square, `Directionality(textDirection: TextDirection.ltr)` inside so cell order never mirrors, wrapped in `ExcludeSemantics`. Dimension constants (1 px gap, radius 3) come from existing tokens where one exists; if none fits, add them as named private constants (the dimension-literal guard lists the accepted places).
- [ ] Re-run: PASS. Commit: `feat(ZOD-DAT-001): saved square thumbnail`.

## Task 4: The row

**Files:** create `saved_square_row.dart`; test `test/saved/saved_square_row_test.dart`.

**Interfaces:** Consumes Tasks 2 and 3. Produces `SavedSquareRow({Key? key, required SquareConfig square, required bool compact, VoidCallback? onOpen, VoidCallback? onRename, VoidCallback? onDelete})`. `compact` is the phone layout (D7); the screen passes it.

- [ ] Tests (red first), pumped with `pumpAt` (`test/settings/settings_harness.dart`; import it or copy the helper into `test/saved/saved_harness.dart` if cross-folder imports are not used by other suites): (1) wide row shows the name, a `ZodiannTag` with the mode name (`ZodiannTagVariant.neutral`), `9×9`, `Anchor 01/11/2026 00:00` for a Date-and-time square, `Updated` over `9.11.26`, and an Open button plus two icon buttons whose semantics labels are `Rename <name>` and `Delete <name>`; (2) Numbers mode shows no anchor and no stray separator; (3) a size of 25 shows `25×25 (Custom)`, 21 shows `21×21`; (4) with all callbacks `null` the three actions are disabled (`onPressed == null`, semantics `isEnabled: false`); with callbacks given, tapping calls each once; (5) compact: no Open button, no Updated, one `more` icon button labelled `More actions for <name>`, and tapping it opens a menu listing Open, Rename and Delete, each disabled when its callback is `null`; (6) Hebrew renders `עוגן …`, `עודכן`, mirrors the order of thumbnail, text and actions, and the thumbnail keeps its left-to-right cell order; (6b) the "Updated" test overrides `squareTimeZoneProvider` with `FixedOffsetTimeZone(0)` (gives `9.11.26`) and a second test with `FixedOffsetTimeZone(120)` pumping `2026-11-09T23:30Z` expects `10.11.26`, so the wiring is covered, not only the pure function; (6c) Hebrew `9×9 (מותאם)`: the semantics label and the text read the size first, then the parenthesis, and the preview comparison checks the visual order (LTR digits inside RTL text); (7) layout: no overflow and every target at least 44 px with 8 px between targets at widths 360 (compact), 600 and 1200, English and Hebrew, text scale 1 and 2, with a 60-character name (the name wraps to two lines then ellipsizes; the full name stays in the Rename/Delete semantics labels). Run `flutter test test/saved/saved_square_row_test.dart`: FAIL.
- [ ] Implement the row to D7 and `_source/saved.html` (`.item`: grid `56px | 1fr | 150px | auto` desktop, padding `s4 s5`, name 16/500, meta 14 secondary with `s2 s4` wrap gap, "Updated" 14 secondary over a 500-weight value, actions `s1` apart, bottom hairline `line-soft` drawn by the screen's list, not the row). Buttons: `ZodiannButton(variant: secondary-default, size: small, label: l.savedOpen)`, `ZodiannIconButton(icon: ZodiannIcon(ZodiannIcons.pencil|trash|more), semanticLabel: …)`. For the compact menu use the menu primitive the app already uses; if `material_ui` exposes none, use `showMenu` with `ZodiannSurfaces`-coloured items, and record the choice in the plan's Facts.
- [ ] Re-run: PASS. Commit: `feat(ZOD-DAT-001): saved square row`.

## Task 5: The provider, the screen and the route

**Files:** create `saved_squares_provider.dart`, `saved_squares_screen.dart`; modify `app_router.dart`; tests `test/saved/saved_squares_provider_test.dart`, `saved_squares_screen_test.dart`, update `test/navigation/*`.

**Interfaces:** Produces `const int savedSquaresCap = 100`; `final savedSquaresProvider = FutureProvider.autoDispose<List<SquareConfig>>` (`[]` when `squareStoreProvider` is `null`, else `store.list()`); `SavedSquaresScreen({Key? key, VoidCallback? onSave})`.

- [ ] Provider tests (red first), with `ProviderContainer` and a fake `SquareStore`: `null` store gives `[]`; a store with three squares returns them in the store's order; a `StorageException` surfaces as an `AsyncError`; after disposal and re-listening, `list()` is called again (D10).
- [ ] Screen tests (red first): (1) three fake squares: head shows `Saved squares`, `3 of 100 saved`, a primary Save button (disabled, `onSave` null) and three rows in store order, hairline between rows and none after the last, the footer with the `shield` icon and `drawerOffline` (asserted through `ZodiannLocalizations`); (2) no store bound: the empty state shows the 64 px thumbnail of a 5×5 square, the title, the body, and the `Open the Square of Nine` button, which navigates to `/square` in a router test (`test/support/stub_router.dart`); the counter reads `0 of 100 saved`; (3) a failing store shows the error message and `Try again`, never the empty state; tapping it reads the store again and shows the rows when the second read succeeds; (4) phone width (360) stacks the head, Save is full width, rows are compact; (5) Hebrew mirrors the head (title at the right, Save at the left) and the counter reads `7 מתוך 100 שמורים` for 7 squares; (6) 100 squares render without overflow and the counter reads `100 of 100 saved`; (7) with `onSave` given, tapping Save calls it once; (8) layout at widths 360, 600, 1200, text scale 1 and 2, English and Hebrew: no overflow, targets at least 44 px with 8 px between them; (9) the real `/saved` route (`appScreenFor`) builds `SavedSquaresScreen`, not `ScreenStub`. Run `flutter test test/saved test/navigation`: FAIL.
- [ ] Implement the provider and screen to `_source/saved.html` (`.head`: title block growing, Save at the end, `s4` gap, margin `s4` above and `s5` below; the title is the 26/600 section-title token, the counter the muted 14; list is one `ZodiannPanel(clipBehavior: Clip.antiAlias)`; footer a muted 12 hint row, `s4` above). Page scaffolding copies `SettingsScreen` (scroll view, side and bottom insets kept outside the content box, top inset inside, `Center` + `ConstrainedBox(maxWidth: 1080)`, `layout.gutter`). The error state replaces the list panel; the empty state is the `ZodiannPanel` with `.empty` spacing (`s10` / `s6` padding, `s3` gap, body max 40 characters wide).
- [ ] In `app_router.dart` map `AppRoute.saved` to `const SavedSquaresScreen()`, leave `AppRoute.about` on the stub, and update the doc comments that list the built screens and the stub routes. Fix the navigation tests that assumed a blank saved screen: `test/navigation/app_router_test.dart` (`_stubRoute`, about line 45) and `active_route_test.dart` (cold start at `/saved`); the real screen needs a `ProviderScope` (null store) and settles with `pumpAndSettle`. Screen tests pass `scroll: false` to `pumpAt` (the screen has its own scroll view) and override `squareTimeZoneProvider`.
- [ ] `cd apps/astro_mobile && ../../.fvm/flutter_sdk/bin/flutter test test/saved test/navigation test/settings`: all PASS. `../../.fvm/flutter_sdk/bin/flutter analyze`: no issues; `../../.fvm/flutter_sdk/bin/dart format --set-exit-if-changed lib test`: exit 0.
- [ ] From the repo root: `.fvm/flutter_sdk/bin/dart test test/architecture`: all PASS (text, colour and dimension literal guards, key parity, no `shared_preferences` or drift outside storage).
- [ ] Commit: `feat(ZOD-DAT-001): Saved squares screen and route`.
- [ ] Visual check against `screens/03-*` in a throwaway, **uncommitted** `apps/astro_mobile/tool/dat001_preview.dart` (the pattern of `ui016_preview.dart`): seven rows copied from `_source/saved.html`, dark and light, English and Hebrew, desktop and phone width. Compare to the three existing screenshots (English light has none, so check it against the Hebrew light one); list differences (the 43×43 "(Custom)" and the missing today cell are known, D3 and D4) in the task notes. Delete the preview file afterwards.
- [ ] Device check on the physical phone only (never replacing or removing the installed app): open Saved squares from the drawer; the empty state, the head, the footer; "Open the Square of Nine" goes to the Square; Hebrew; dark and light. Rows cannot be checked on a device until ZOD-DAT-002.

## Task 6: Documentation

- [ ] `ZOD-DAT-001` task file: Status Done (host; phone check for the empty state), tick the three criteria with the evidence limits stated (criterion 1 verified with a fake store and the preview, not on a device), add notes: the disabled actions (D1), no store bound (D2), the thumbnail rules (D4), the size and today differences from the mock (D3, D4), the menu primitive used for the overflow.
- [ ] `ZOD-DAT-002` task file: add a Note: the screen's `onSave` seam, `SavedSquaresScreen(onSave:)` and `savedSquaresProvider` (invalidate it after a save); binding `squareStoreProvider` makes rows appear. `ZOD-DAT-003`, `-004`, `-005`: a one-line Note each naming the row callback to wire (`onRename`, `onDelete`, `onOpen`). Do not change any acceptance criterion.
- [ ] `docs/development/TASKS.md` status; `docs/PROGRESS.md` (current task, plan path, decisions D1 to D10, verification with commands and results, branch head, git state, Next Recommended Task: ZOD-DAT-002; no approval history).
- [ ] Commit: `docs(ZOD-DAT-001): record the task`.

## Acceptance mapping

| Criterion | Where verified |
|---|---|
| List matches the reference row layout, thumbnail style and meta tags | Row tests 1 to 3, 6, 7; screen test 1; the preview comparison |
| Empty state matches the component sheet | Screen test 2; preview; phone check |
| Phone collapses actions into an overflow button | Row test 5; screen test 4; preview at 360 |

## Risks

- **Nothing to see on a device** until ZOD-DAT-002 binds the store (D2); the rows are verified by tests and a preview only. Stated in the PR.
- **Disabled actions** (D1) look inert next to the mock; they are enabled one by one by DAT-002 to 005.
- **Copy outside the mock:** the error message, "Try again", the Hebrew empty-state text and the row semantics labels (owner to confirm).
- **Thumbnail fidelity:** the 13-cell cap and no today cell (D4) differ from "real pattern for that size" taken literally; the pattern is real, the resolution is capped.
- **Overflow menu primitive** (Task 4) depends on what `material_ui` offers; the implementer records the choice.
- **`formatAnchorDate` is interim** (ZOD-L10-010 replaces it); this screen will pick up the replacement when that task changes the formatter's home.

## Plan review

### Round 1 (`plan-reviewer`, comprehensive)

Verdict: needs one product decision, then approve after corrections. No Critical findings.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | "Updated" zone not injectable; tests would depend on the machine zone | Applied (D5 reads `squareTimeZoneProvider`; row tests 6b with zones 0 and 120) |
| I2 | Important | Footer key left undecided; `drawerOffline` already holds the text | Applied (no `savedFooter` key; screen test asserts `drawerOffline`) |
| I3 | Important | Thumbnail test repeated the implementation's own rule | Applied (literal pins for sizes 3, 5, 9, 43; one cross-check kept) |
| I4 | Important | Thumbnail colour source unspecified | Applied (D4: fixed per category; the rule only gates colouring, as on the canvas) |
| M1 | Minor | Only three `03-*` screenshots exist | Applied (Design line, Task 5 preview step) |
| M2 | Minor | `pumpAt` adds a scroll view | Applied (Task 5 step: `scroll: false`) |
| M3 | Minor | Compact typography unstated | Applied (D7) |
| M4 | Minor | Hebrew mixed-direction size label | Applied (row test 6c, preview check) |
| M5 | Minor | Two navigation tests assume a blank `/saved` | Applied (Task 5 names `app_router_test.dart` and `active_route_test.dart`) |
| N1 | Needs user decision | Thumbnail has no "today" cell, unlike the mock | Decided: omit it (D4 stands; recorded in the task notes as a known difference from the mock) |

Open items: none. D3 (size label rule over the mock's 43×43 row) is unchanged and flagged for the PR.

### Round 2 (`plan-reviewer`, focused on the revision)

Verdict: approve. No Critical or Important findings; I1 to I4, M1 to M5 and N1 confirmed resolved, thumbnail pins re-derived by hand from `spiralCell` and `classifyHighlight`, no stale wording.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M6 | Minor | Literal thumbnail pins hold only with `defaultHighlightRules`; the bullet did not say so | Applied (Task 3) |

Open items: none.

## Implementation record

Differences from the plan, found while implementing or in the whole-branch review:

- **Overflow menu primitive:** `MenuAnchor` with `MenuItemButton`s (the primitive `ZodiannSelectField` uses), styled with the surface and hairline tokens. At text scale 2 the menu sits flush against the screen edge.
- **Provider does not retry:** `savedSquaresProvider` passes `retry: (_, _) => null`. Riverpod 3 retries a failing provider by default, which kept the screen in loading and made D6 (the error state and "Try again") unreachable.
- **Row actions are 8 px apart, not 4** (the review's I1: MASTER §14, measured between the 44 px boxes). Below 900 px the Updated column is not fixed at 150 px (a Hebrew row at 600 px and text scale 2 overflowed by 2 px). It first became `Flexible`, which left the name half the free space and an empty gap after the actions on tablet widths (final review); it now takes `Expanded(flex: 2)` beside the name's `flex: 3`, so the actions end at the row edge.
- **No count beside a read error** (the review's I2): the counter is hidden while the read has failed, so "0 of 100 saved" never sits above "could not be read". While loading it still reads `0 of 100 saved` (D6).
- **Thumbnail:** no `Directionality(ltr)` wrapper; the painter uses absolute coordinates and a test pins identical cells under LTR and RTL.
- **Navigation tests changed:** `wheel_route_test.dart` and `settings_route_test.dart` (they asserted a stub on `/saved`); `app_router_test.dart` and `active_route_test.dart` use the stub router and needed no change.

## Deferred minors and dropped assertions

Found by the whole-branch review and deliberately left out of ZOD-DAT-001 (no scope expansion):

- **Loading state:** no test pins it, and while the list loads the counter reads "0 of 100 saved" (D6). Owner: ZOD-DAT-002 (the first task that can make loading visible with a real store).
- **Dropped test assertions** (the planned tests exist, these three checks do not): the hairline divider between rows; `isEnabled: false` in the semantics of a disabled action; the semantics order of the Hebrew size label.
- **Whitespace-only names:** `SquareConfig` accepts them. Owners: ZOD-DAT-002 (save) and ZOD-DAT-003 (rename) must trim and reject a blank name; both task files carry the note.
- **Thumbnail direction:** no `Directionality(ltr)` wrapper; the painter uses absolute coordinates and a test pins identical cells under LTR and RTL.
- **Small inefficiencies:** compact rows watch `squareTimeZoneProvider` without using it; `ThumbnailPainter` allocates a `Paint` per cell; all rows (at most 100) are built eagerly rather than lazily.

## Known differences from the design reference

- No "today" cell in the thumbnail (a saved square has no live state).
- The thumbnail draws at most 13 cells a side, as the mock does.
- "(Custom)" follows the Size control's rule (any size except 9, 13, 17, 21), so the mock's 43×43 row, which shows no tag, is treated as a mock slip.
- Row actions are 8 px apart (MASTER §14) where the mock has 4.
- Error and Hebrew empty-state copy, and the row accessibility labels, are not in the mock and need owner confirmation.
- Desktop and tablet row layouts have layout tests only, not a by-eye comparison with the screenshots.

## Follow-ups for neighbouring tasks

- **ZOD-DAT-002:** enable `SavedSquaresScreen(onSave:)`, bind `squareStoreProvider`, `ref.invalidate(savedSquaresProvider)` after a save, trim and reject a blank name.
- **ZOD-DAT-003:** pass `onRename` to `SavedSquareRow`; trim and reject a blank name.
- **ZOD-DAT-004:** pass `onDelete`; invalidate `savedSquaresProvider` afterwards.
- **ZOD-DAT-005:** pass `onOpen`.
