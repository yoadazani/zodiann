# ZOD-SET-002 - Build the Language and region panel

## Metadata

- **ID:** ZOD-SET-002
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Critical
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the language selector, English date-order toggle, read-only time-format note, and read-only time-zone display.

## Implementation Details

- Language: System / עברית / English segmented control ([ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md)), changes applied immediately with no restart (L-3).
- Date order in English: Day/month/year vs. Month/day/year (Hebrew always uses day.month.year, shown as a note, not a control — L-12).
- Time format: read-only "24-hour, in both languages" (L-13).
- Time zone: read-only, shows the device zone (e.g., "Device, Asia/Jerusalem (UTC+2)"), with the note that 4-hour steps are measured in absolute time.

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Language and region" panel (exact rows, copy, and control types).

## Acceptance Criteria

- [x] Changing language takes effect immediately across the whole app, no restart (T-UI/L-18 scenario).
- [x] The date-order control stores the English date order (`dmy` or `mdy`, default `dmy`) and exposes it to the app, and the panel states that Hebrew is always day.month.year. *(Reworded by owner decision, 2026-12-30: the half about the dates the app displays moved to [ZOD-L10-010](../localization/ZOD-L10-010-implement-the-english-date-order-setting-and-hebrews-fixed-format.md), which applies the setting.)*

## Dependencies

- [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md) — Build the Settings screen panel layout
- ZOD-L10-003 (language override), delivered together with this task: the two list each other as dependencies, a cycle the owner resolved on 2026-12-30 by planning and implementing them as one group (plan `docs/plans/ZOD-SET-002-language-and-region-panel.md`). The language setter and its persistence are ZOD-L10-003's scope; the panel is this task's.
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-UI-016](../shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md) — Make the segmented control adaptive at large text and narrow widths

## Specification References

- L-3
- L-12
- L-13
- MASTER.md §9

## Notes

- **From ZOD-DAT-008 (2026-12-22):** a backup carries the settings as a key-value snapshot, and `BackupFile` (`apps/astro_mobile/lib/src/backup/backup_file.dart`) type-checks the keys the app owns (`theme`, `language`, `squareDefaultMode`, `squareDefaultSize`, `squareDefaultStepHours`). A key added here must be added to that map and its restore applied in `importBackupProvider` (`_showSettings`), or an import will not show it until the next launch.
- 2026-11-12 (per the [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) time-zone decision): the read-only time-zone row is NFR-A3's "shown to the user" part of the decided rule — date-and-time cells are shown in this device zone.
- **From ZOD-L10-002 (2026-11-23):** the language is saved from the first launch (`he` or `en`, key `language`, see ZOD-L10-003's notes); what the "System" segment stores or means is decided with ZOD-L10-003.

- **Completion notes (2026-12-30; delivered together with [ZOD-L10-003](../localization/ZOD-L10-003-implement-the-in-app-language-override.md)):** plan [`docs/plans/ZOD-SET-002-language-and-region-panel.md`](../../plans/ZOD-SET-002-language-and-region-panel.md) (two plan-review rounds). `LanguageRegionPanel` (`apps/astro_mobile/lib/src/settings/language_region_panel.dart`) fills the Settings panel in the mock's row order: Language (System / עברית / English, no icons), Date order in English (with the hint "Hebrew always uses day.month.year"), the read-only Time format row, and the read-only Time zone row ("Device, {zone} ({offset})", or "Device ({offset})" when the platform gives no name). The offset is calculated at the device clock's current time through `wheelTimeZoneProvider`, so it follows daylight saving and is never a fixed UTC+2; it is read when the panel builds and does not refresh at a daylight-saving boundary while the screen stays open.
- **The date order** is `DateOrder { dayMonthYear, monthDayYear }`, a pure enum in `shared_ui`; `dateOrderProvider` (`apps/astro_mobile/lib/src/settings/date_order_store.dart`) saves it under `dateOrder` as `dmy` or `mdy`, default `dmy`, through the settings write queue; it is a backup key, restored by an import (a key the file lacks returns to the default) and reset by "Delete all data". The control stays enabled in a Hebrew interface and only stores the English preference. ZOD-L10-010 applies it to every displayed date.
- **Copy:** the labels and values are the kit's strings, verbatim (a test reads `kit.js`); the two hints exist in the mock only for English. The Hebrew of the hints and of the no-name zone value is the product owner's text: "בעברית, סדר התאריך הוא תמיד יום.חודש.שנה", "מרווחים של 4 שעות מחושבים לפי זמן מוחלט", "המכשיר (UTC+2)".
- **Existing tests changed:** `appearance_panel_test` (its "System" finder is scoped to the Appearance panel, since the Language panel also has a "System" segment), `settings_screen_test` (the scroll test drags from the page margin so it never starts on a control), `square_defaults_restart_test` (a taller view, since the Settings page is taller) and `app_shell_test` (two more startup overrides).
- **Verified:** host and a physical Android phone (see `docs/PROGRESS.md`). Not verified: iOS; the panel on a tablet or desktop by eye against the mock (layout tests only); the Language panel with the device language changed while the app runs.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
