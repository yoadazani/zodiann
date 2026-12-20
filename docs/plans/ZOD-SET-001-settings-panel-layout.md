# ZOD-SET-001 Settings Screen Panel Layout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Replace the blank Settings stub with the real screen frame: five hairline panels with their heads, the two-column desktop grid and one-column tablet/phone stack, and the row convention (label + hint at the start, control at the end, long controls stacked below). The panels' contents arrive in ZOD-SET-002 to 006.

**Architecture:** A `SettingsScreen` and two small layout widgets (`SettingsRow`, `SettingsBlock`) in `apps/astro_mobile/lib/src/settings/`, built on `ZodiannPanel` / `ZodiannPanelHead` (ZOD-UI-014). `appScreenFor` returns `SettingsScreen` for `AppRoute.settings`. Panel titles are new ARB keys in `shared_ui/lib/l10n`.

**Tech Stack:** Flutter 3.50 / Dart 3.14, `shared_ui` tokens (`ZodiannBreakpoint`, `ZodiannLayout`, `ZodiannSpace`), `flutter_test` geometry measurement.

**Task:** `docs/development/settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md`. **Design:** `design-reference/zodiann/MASTER.md` §9 "Settings"; `screens/04-settings_desktop_{en_dark,he_dark,he_light}.png`; `responsive/tablet/settings_tablet_*`; `responsive/mobile/settings_mobile_*`; `_source/settings.html` (the CSS, which is the measurable source).

## Facts established while planning (2026-12-20)

- **Dependencies are Done:** ZOD-UI-014 (panel, PR #56) and ZOD-NAV-003 (routes, PR #32). The route `AppRoute.settings` exists and `appScreenFor` returns `ScreenStub` for it (`app_router.dart:66`). The top bar title and subtitle already exist (`screenSettingsTitle`, `screenSettingsSubtitle`), so the screen draws no title.
- **`settings.html` geometry:** `.content` max-width 1180; `.cols` two equal columns (`1fr 1fr`), gap `--s5` (20), `align-items: start` (panels keep their own height); `.col` gap 20. `.set-row`: flex, gap 16, padding 16 20 (12 16 at ≤700), a 1 px `line-soft` bottom rule except the last row; `.lbl` is `flex: 1; min-width: 0`, its label weight 500 and hint `fs-xs` / `text-2`. `.set-row.stack` is a column with gap 12. At ≤700 the row wraps and a segmented control takes the full width (so it drops below the label).
- **Reference at each width** (screenshots): desktop has two columns with Wheel and computation alone in the end column; tablet (834) and phone are one column in the order Language and region, Appearance, Square defaults, Your data, Wheel and computation. On tablet the segmented controls and buttons sit at the end of the row; on phone the segmented controls (Language, Date order, Theme, Default mode, Default size, Lunar node, Zodiac, Viewpoint) are full width below the label, while read-only values (Time format, Time zone, Reduced motion, Step) and buttons (Export, Import, Delete) stay at the end of the row with the label wrapping beside them. The Visible bodies, Aspect orbs and Ephemeris source sections are stacked blocks at every width.
- **Breakpoints:** MASTER §6 and `ZodiannBreakpoint` (desktop from 1100, phone below 700) rule, not the kit's 1000 px column switch (the same call as ZOD-WHL-025 decision b). Between 1000 and 1100 the screen is therefore one column, unlike the kit.
- **Content width:** the kit's `.content` is 1180 including the gutters (the desktop screenshot's columns span 1131 px at 1440), narrower than the 1440 `ZodiannBreakpoints.contentMaxWidth` the wheel and square use. No token holds 1180 today.
- **Page scaffolding to copy:** `SquareScreen._page` (`feature_square/lib/src/square_screen.dart`): `SingleChildScrollView` → side and bottom insets → centred `ConstrainedBox` → padding (gutter, top `padding.top + (phone ? s3 : s6)`, bottom `s6`). The top inset is the top bar's height, kept inside the content box.
- **Known reference mismatch:** `settings_mobile_he_dark.png` shows a panel gap of 20 and a head of 56 on a phone because `settings.html` never applies the phone values; MASTER §4's 16 and 52 win (ZOD-UI-003 and ZOD-UI-014 notes). Exactly 700 px is tablet here, where the kit treats 700 and below as phone.
- **Hebrew:** layout uses directional widgets only, so the start column becomes the right one in Hebrew (`04-settings_desktop_he_*`); nothing is mirrored by hand.
- **Existing controls** (UI-004 to UI-008: segmented control, switch, orb stepper, body chip, radio list, buttons) are all in `shared_ui`. This task does not place them; SET-002 to 006 do.

## Product-owner decisions

None taken yet. Defaults below are what the plan implements unless the owner says otherwise (see "Open decisions").

## Design

Files, all under `apps/astro_mobile/lib/src/settings/`:

```dart
/// Where a row's control goes.
enum SettingsControlPlacement {
  end,          // beside the label at every width (values, buttons)
  endBelowOnPhone, // beside the label, full width below it on a phone (segmented controls)
}

/// One row: label (500) + optional hint (xs, text-2) at the start, control at the end.
/// No rule of its own: `SettingsPanel` draws the hairlines between children.
SettingsRow({required String label, String? hint, required Widget control,
  SettingsControlPlacement placement = end, bool danger = false})

/// A full-width block inside a panel (Visible bodies, Aspect orbs, Ephemeris source):
/// a title (+ optional hint) above [child], padded like a row; the gap under the title is 12 at every width (the kit's `.stack`).
SettingsBlock({required String title, String? hint, required Widget child})

/// A panel (head + the rows with their rules between).
SettingsPanel({required String title, required List<Widget> children})

SettingsScreen()   // the five panels in the breakpoint's grid
```

- **Rules between rows:** `SettingsPanel` places a `line-soft` hairline between its children (not after the last), so a row never needs to know its position. The panel body padding is zero; rows carry their own padding (20 / 16 on phone, vertical 16 / 12).
- **Row layout (a private `CustomMultiChildLayout`, as `ZodiannPanelHead` does; a `Row` of `Expanded` and `Flexible` would split the space equally, and a `LayoutBuilder` cannot know the control's width):** the delegate measures the control at its maximum intrinsic width, capped at the row's content width. If `contentWidth - 16 - controlWidth >= 120`, the control sits at the end and the label takes exactly the remainder (the kit's `.lbl { flex: 1 }`); a control wider than that is not shrunk. Otherwise, for `endBelowOnPhone` the label is laid out first, then a **16** gap (the kit's row-gap), then the control stretched to the content width. A phone `end` control is never moved below the label: it is constrained to `contentWidth - 16 - 120` and its text wraps, end-aligned (Time zone, Reduced motion). A phone `endBelowOnPhone` control always goes below. The row's minimum height is the control's (a 44 px button is never clipped).
- **Screen layout:** desktop (≥1100): a `Row` of two `Expanded` columns with a 20 gap, `crossAxisAlignment.start`; start column = Language and region, Appearance, Square defaults, Your data (gap 20); end column = Wheel and computation. Tablet and phone: one column, the same order, gap `layout.panelGap`. Page padding as the square screen, but `maxWidth` 1180 (new `ZodiannBreakpoints.settingsMaxWidth`? see D2).
- **Panel bodies in this task:** each panel gets its real head (the five titles, new ARB keys, EN and HE) and an empty body. A panel with no children renders the head only, so the grid is faithful in grouping and column placement; SET-002 to 006 pass their rows.
- **Wiring:** `appScreenFor` maps `AppRoute.settings` to `SettingsScreen`; the doc comment lists it.

## Steps

Commands run from the repo root unless stated; `F` is the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, `.fvm/flutter_sdk/bin/dart`), because the FVM launcher swallows exit codes. Each step ends with a commit `<type>(ZOD-SET-001): ...` carrying the attribution trailer; tests are committed with the code they prove.

- [ ] **1. Panel-title ARB keys (test first).**
  1. Add `packages/shared_ui/test/l10n/settings_panel_titles_test.dart` (model: `drawer_copy_test.dart`), asserting the EN and HE strings of the five keys through `lookupZodiannLocalizations`. Run `F test test/l10n/settings_panel_titles_test.dart` in `packages/shared_ui`. **RED:** compile error, the getters do not exist.
  2. Add `settingsPanelLanguageRegion`, `settingsPanelAppearance`, `settingsPanelSquareDefaults`, `settingsPanelYourData`, `settingsPanelWheelComputation` with `@key` descriptions to `app_en.arb` (EN from the screenshot) and `app_he.arb` (HE from `04-settings_desktop_he_dark.png`); run `F gen-l10n` in `packages/shared_ui`.
  3. **GREEN:** the new test; the key-parity and no-literal guards (`l10n_key_parity_test.dart`, `no_text_literals_test.dart`) through `.fvm/flutter_sdk/bin/dart test test/architecture`; `fvm dart run melos run l10n:check` (generated files match). Commit the ARB and generated files together.
- [ ] **2. `SettingsRow` (one test-first cycle).** `apps/astro_mobile/test/settings/settings_row_test.dart`, run `F test test/settings/settings_row_test.dart` in `apps/astro_mobile`. **RED:** the library does not exist. Cases, at 390, 834 and 1440 wide, EN and HE (mirrored):
  - label at the start edge, control at the end edge; padding 16 / 20 (12 / 16 on a phone);
  - an `end` control stays beside the label on a phone and the label wraps in the remaining width (Time zone);
  - an `endBelowOnPhone` control is below the label on a phone with a **16** gap, and as wide as the row minus its horizontal padding; on tablet and desktop it is beside the label;
  - **narrow fallback (I3):** an `endBelowOnPhone` control on tablet or desktop that cannot leave the label 120 px drops below the label (a `LayoutBuilder` decides); an `end` control sits in a loose `Flexible`, so read-only text wraps and stays end-aligned;
  - no overflow exception for every row shape (segmented, read-only value, button, danger) at 320 px and 2.0 text scale and at 834 px and 2.0 text scale, EN and HE;
  - **label width (round 2):** with a long label and a short control at 834 px, the label's width equals the row's content width minus 16 minus the control's width (±1 px); a segmented control wider than half the row stays beside the label while the label keeps at least 120 px;
  - a long `end` read-only value ("Follows the system setting") at 390 px and 2.0 text scale wraps and stays end-aligned; a `ZodiannButton` in an `end` row keeps its size and the row is at least 44 high;
  - danger tints the label with the `danger` token.
- [ ] **3. `SettingsBlock` and `SettingsPanel`.** `settings_block_test.dart`, `settings_panel_test.dart`. **RED:** library missing. Cases: a block's title-to-child gap is **12 at every width** (the kit's `.stack`, differently from a phone row's 16); a stand-in `Wrap` of 11 chips and a five-row stepper grid wrap inside the panel and never overflow at 320 px and 2.0 text scale; a `line-soft` hairline sits between children and none after the last; an empty panel (head only) builds without an exception (its head rule against the border is the temporary look until SET-002 to 006).
- [ ] **4. `SettingsScreen` grid.** `settings_screen_test.dart`. **RED:** missing. Cases: at 1440 the Wheel panel is alone in the end column, the other four are in the stated order with 20 gaps and equal column widths; at 1099, 834 and 390 it is one column in the stated order; at 390 the panel gap is **16** and the head **52** (MASTER §4; the screenshot `settings_mobile_he_dark.png` shows 20 and 56, a known difference recorded in the ZOD-UI-003 and ZOD-UI-014 notes, not a bug); content is capped at 1180 and centred at 1440 and 2000; in Hebrew the start column is on the right; the page scrolls when taller than the viewport; side and bottom insets stay clear. Reference rectangles are derived from the CSS, not read from pixels: a 1180 content box less 24 gutters is 1132, so 556-wide columns at x 154 to 710 and 730 to 1286 at 1440, compared at ±1 px (the screenshot's edges at 155 to 710 and 731 to 1286 are one pixel off).
- [ ] **5. Wire the route.** `settings_route_test.dart` (model: `wheel_route_test.dart`): `/settings` builds `SettingsScreen`, shows the five titles, and the drawer's Settings item stays selected. Update `appScreenFor` and its doc comment.
- [ ] **6. Look check** on the physical phone (device id never written to the repo or PROGRESS), dark and light, EN and HE, next to `settings_mobile_*`, for the head, gutter and order. A visual check only, not a test. Record the result. Not verified: iOS, a physical tablet, desktop (checked by the geometry tests only). No data on the device is touched.
- [ ] **7. Docs and verification.** `F analyze` and `fvm dart run melos run lint` (exit 0); `apps/astro_mobile` tests and `shared_ui` tests, one package at a time; `.fvm/flutter_sdk/bin/dart test test/architecture`. Update the task file status, TASKS.md and PROGRESS (plan path, decisions, evidence naming the commands and the code head), then commit, push and open the PR (the PR step of the `zodiann-development` workflow).

## Test requirements

Geometry assertions, not goldens: the golden harness (ZOD-UI-015) is for public `shared_ui` widgets, and these widgets live in the app. Run new test files first, the full app suite once at the end, one process at a time.

## Acceptance mapping

1. *Panel grouping and column count match the breakpoint screenshots:* step 4 (order, column count, rectangles) and step 6.
2. *Long controls stack below their label and never overflow:* steps 2 and 3 prove the layout rules with stand-in children (placement, wrapping, 320 px, 2.0 text scale). The real chips, steppers and radios are placed by SET-006, which owns the evidence that they match the reference; this task does not claim it.

## Execution mode

Sequential, native. Steps 2 to 4 build on the same layout widgets, so nothing here is independent enough for subagents.

## Risks

- **Rows built before their content exist:** SET-002 to 006 may need a row shape this task did not foresee (for example the aspect orb row's glyph + line + stepper grid is a block child, not a row). Mitigation: `SettingsBlock` takes any child; `SettingsRow` is the simple label/control case only.
- **Empty panels look unfinished** until SET-002 to 006 land. Intended; the screen is not user-visible as a finished page yet (the drawer item already opens it).
- **1000 to 1100 px:** one column where the kit shows two (D1).

## Open decisions (defaults in bold)

- **D1.** Two columns from 1100 (MASTER §6, `ZodiannBreakpoint`) **or** from 1000 as in the kit CSS. Default: **1100**.
- **D2.** Content width 1180 as in the kit: add `ZodiannBreakpoints.settingsMaxWidth` to `shared_ui` **or** keep it a private constant in the screen. Default: **a private constant** (one use; a token change would touch the token tests).
- **D3.** Where the screen lives: **`apps/astro_mobile/lib/src/settings/`** (SET-002 to 006 read app-level providers: locale, theme, the settings store, the ephemeris source; a `feature_settings` package could not depend on them without inverting the dependency) **or** a new `feature_settings` package.
- **D4.** Empty panel bodies until SET-002 to 006 **or** neutral placeholder rows. Default: **empty**, to avoid shipping fake controls.

## Plan review

### Round 1 (2026-12-20): approve after corrections; 0 Critical, 6 Important, 5 Minor, 0 needing a user decision

- **I1** (step 1 named the wrong test; parity is in `l10n_key_parity_test` and `no_text_literals_test`, not `l10n_test`): applied; step 1 is a test-first cycle with the real guards and `l10n:check`.
- **I2** (a phone row's gap is 16, the 12 belongs to `.stack`): applied; Design and the step 2 and 3 tests.
- **I3** (a `Row` overflows at large text scale or narrow widths): applied; a `LayoutBuilder` fallback and overflow tests for every row shape.
- **I4** (no runnable commands or test names): applied; commands, RED reasons and named tests per step; steps split per widget.
- **I5** (no commit steps): applied; each step commits, with the trailer.
- **I6** (known phone-reference mismatch unrecorded): applied; a Facts entry and the step 4 note.
- **M1** (head-only panel's double hairline), **M2** (stand-in evidence), **M3** (tolerance), **M4** (wording), **M5** (unverified list): applied.
- Open items: none. D1 to D4 stand as defaults; the reviewer asks the owner to confirm D3.

### Round 2

- **I1** (the `Expanded`/`Flexible` row cannot be built as written and the control width is unmeasurable): applied; the row is a `CustomMultiChildLayout` that measures the control's intrinsic width and decides the placement; step 2 gained the label-width cases. **I2** (clash with the end-controls on a phone, 44 px buttons): applied; the phone `end` control is capped and wraps, with assertions. **M1** to **M5**: applied (the `isLast` wording, the garbled bullet, execution-mode wording, the PR step name, this record).
- Open items: none. At most two rounds were run for this cycle; the revision was not reviewed again, so the owner should read the Row layout bullet and step 2 as the final spec.

