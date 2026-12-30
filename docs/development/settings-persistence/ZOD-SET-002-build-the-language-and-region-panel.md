# ZOD-SET-002 - Build the Language and region panel

## Metadata

- **ID:** ZOD-SET-002
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Critical
- **Status:** Not Started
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

- [ ] Changing language takes effect immediately across the whole app, no restart (T-UI/L-18 scenario).
- [ ] The date-order control stores the English date order (`dmy` or `mdy`, default `dmy`) and exposes it to the app, and the panel states that Hebrew is always day.month.year. *(Reworded by owner decision, 2026-12-30: the half about the dates the app displays moved to [ZOD-L10-010](../localization/ZOD-L10-010-implement-the-english-date-order-setting-and-hebrews-fixed-format.md), which applies the setting.)*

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

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
