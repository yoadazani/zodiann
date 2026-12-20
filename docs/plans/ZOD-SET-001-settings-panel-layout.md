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
/// Bottom rule `line-soft`, none on the last row (the panel decides via `isLast`).
SettingsRow({required String label, String? hint, required Widget control,
  SettingsControlPlacement placement = end, bool danger = false})

/// A full-width block inside a panel (Visible bodies, Aspect orbs, Ephemeris source):
/// a title (+ optional hint) above [child], padded like a row.
SettingsBlock({required String title, String? hint, required Widget child})

/// A panel (head + the rows with their rules between).
SettingsPanel({required String title, required List<Widget> children})

SettingsScreen()   // the five panels in the breakpoint's grid
```

- **Rules between rows:** `SettingsPanel` places a `line-soft` hairline between its children (not after the last), so a row never needs to know its position. The panel body padding is zero; rows carry their own padding (20 / 16 on phone, vertical 16 / 12).
- **Row layout:** a `Row` (label `Expanded`, 16 gap, control at the end), directional. For `endBelowOnPhone`, a phone-width `Column` (label, 12 gap, control stretched). A phone row whose control is `end` stays a `Row` and its label wraps in the remaining width (reference: Time zone).
- **Screen layout:** desktop (≥1100): a `Row` of two `Expanded` columns with a 20 gap, `crossAxisAlignment.start`; start column = Language and region, Appearance, Square defaults, Your data (gap 20); end column = Wheel and computation. Tablet and phone: one column, the same order, gap `layout.panelGap`. Page padding as the square screen, but `maxWidth` 1180 (new `ZodiannBreakpoints.settingsMaxWidth`? see D2).
- **Panel bodies in this task:** each panel gets its real head (the five titles, new ARB keys, EN and HE) and an empty body. A panel with no children renders the head only, so the grid is faithful in grouping and column placement; SET-002 to 006 pass their rows.
- **Wiring:** `appScreenFor` maps `AppRoute.settings` to `SettingsScreen`; the doc comment lists it.

## Steps

- [ ] **1. ARB keys (test first).** `l10n_test.dart` already checks EN/HE key parity; add the five keys (`settingsPanelLanguageRegion`, `settingsPanelAppearance`, `settingsPanelSquareDefaults`, `settingsPanelYourData`, `settingsPanelWheelComputation`) with descriptions, EN from the screenshot, HE from `04-settings_desktop_he_dark.png`; regenerate. Run `l10n_test` (red before the keys, green after).
- [ ] **2. `SettingsRow` / `SettingsBlock` / `SettingsPanel`.** Tests (`apps/astro_mobile/test/settings/settings_layout_test.dart`) measure with `tester.getRect`, at 390, 834 and 1440 wide: label at the start edge and control at the end edge (EN and HE, mirrored); padding 16/20 (12/16 phone); a hairline between rows and none after the last; a `endBelowOnPhone` control is below the label and as wide as the row's content on a phone and beside it on tablet; an `end` control stays beside the label on a phone and the label wraps; the long-control block (a stand-in `Wrap` of 11 chips and a 5-row stepper grid) wraps inside the panel and never overflows (no `RenderFlex` overflow, no exception) at 320 and at 2.0 text scale; danger tints the label with the `danger` token.
- [ ] **3. `SettingsScreen` grid.** Tests: at 1440 the Wheel panel is beside the other four (its left edge is at or beyond half the content width), the four are in the stated order with 20 gaps and equal column widths; at 1099 and 834 and 390 it is one column in the stated order; content is capped at 1180 and centred at 1440 and 2000; Hebrew puts the start column on the right; the page scrolls when taller than the viewport; side and bottom insets are kept clear. Compare the measured column rectangles with the reference screenshot's (left 155 to 710, right 731 to 1286 at 1440; the tolerance is 1 px).
- [ ] **4. Wire the route.** Update `appScreenFor` and its comment; `settings_route_test.dart` (modelled on `wheel_route_test.dart`) pushes `/settings`, expects `SettingsScreen` and the five titles, and that the drawer's Settings item is still selected. Update the `ScreenStub` comment if it lists Settings.
- [ ] **5. Look check.** Run the screen on the physical phone (device id never written to the repo or PROGRESS; see memory) in dark and light, EN and HE, and screenshot it next to `settings_mobile_*` for the head, the gutter and the order. Record the result in Verification. No data on the device is touched.
- [ ] **6. Docs and verification.** Run `fvm dart run melos run lint`, the `astro_mobile` tests one package at a time, and `dart test test/architecture`. Update the task file status, TASKS.md, PROGRESS (plan path, decisions, evidence).

## Test requirements

Geometry assertions, not goldens: the golden harness (ZOD-UI-015) belongs to public `shared_ui` widgets, and these widgets live in the app. The reference comparison is the measured rectangles above plus the step 5 look check. `flutter test` for the new files only first; the full app suite once at the end, then the architecture tests with `dart test`, one process at a time.

## Acceptance mapping

1. *Panel grouping and column count match the breakpoint screenshots:* step 3 (order, column count, rectangles) and step 5.
2. *Long controls stack below their label and never overflow:* step 2 (placement, wrapping blocks, 320 px, 2.0 text scale).

## Execution mode

Sequential, native. Steps 2 and 3 share the layout widgets, so nothing here is independent enough for subagents.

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

_Pending (to be run before the plan is presented)._
