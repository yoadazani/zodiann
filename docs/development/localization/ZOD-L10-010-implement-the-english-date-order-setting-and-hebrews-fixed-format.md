# ZOD-L10-010 - Implement the English date-order setting and Hebrew's fixed format

## Metadata

- **ID:** ZOD-L10-010
- **Category:** [Localization](../README.md#localization) (`localization/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (see Notes)
- **Scope:** MVP

## Description

Apply the date-format rule across every date display in the app: Hebrew always `d.m.yyyy` (fields) / `d.m.yy` (cells); English follows the user's day/month/year vs. month/day/year setting.

## Implementation Details

- Centralize date formatting through one utility that reads the current language + (for English) the date-order setting from [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md), used by every screen that shows a date (wheel's time field, square's anchor/cells, saved-squares meta, About's build date).

## Design Reference

`design-reference/zodiann/MASTER.md` §13 "Date formats" row.

## Acceptance Criteria

- [x] Every date shown in the app (not just the square) respects this one centralized formatting rule.
- [x] T-FMT-1 continues to pass for the square's `d.m.yy` cell format specifically.
- [x] The English date-order setting changes only English dates: with the setting at month/day/year every English date shows month before day, and Hebrew stays day.month.year whichever order is saved. *(Moved here from ZOD-SET-002's second criterion by owner decision, 2026-12-30: ZOD-SET-002 stores and exposes the setting; this task applies it.)*


Verified 2026-12-30/31 on branch code head `b599fe02` (host tests, architecture guard and a Galaxy A51 through the side-by-side test app; PROGRESS.md "Verification"). Criterion 1 holds with the machine-format exceptions below.

## Dependencies

- [ZOD-SET-002](../settings-persistence/ZOD-SET-002-build-the-language-and-region-panel.md) — Build the Language and region panel
- [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) — Implement Gann date/number mapping per mode

## Specification References

- L-12
- MASTER.md §13

## Notes

- **From ZOD-SET-002 (2026-12-30):** the setting exists: `DateOrder { dayMonthYear, monthDayYear }` is a pure enum in `shared_ui` (`packages/shared_ui/lib/src/l10n/date_order.dart`), and the app holds the user's choice in `dateOrderProvider` (`apps/astro_mobile/lib/src/settings/date_order_store.dart`, key `dateOrder`, saved as `dmy` or `mdy`, default `dmy`; backed up, restored by an import and reset by "Delete all data"). The provider is app-level, and feature packages never import the app layer, so this task decides how the order reaches `feature_wheel` and `feature_square` (an input from the app, with the enum as its type). The panel's control stays enabled in a Hebrew interface and only stores the English preference.
- **From ZOD-WHL-020 (2026-12-07):** `parseWallDate` in `feature_wheel`'s `wheel_time_format.dart` parses the degree-crossings dates and must follow the date-order setting together with `formatWallDate`.
- **From ZOD-WHL-021 (2026-12-07):** the degree-crossings rows format through `formatWallDate` and `formatWallTime`.
- **From ZOD-SQR-013 (2026-12-12):** the cell details' long date ("Monday, 31 August 2026") is `ZodiannLocalizations.longDate`, an interim formatter with its pattern in ARB (`longDatePattern`). Route it through the central utility and decide whether the English month-first order applies to this long form. **Resolved 2026-12-31:** it is `DateFormatRule.longDate`, and the order applies (English month-first reads "Monday, August 31, 2026"; Hebrew and English day-first are unchanged).

- **Done (2026-12-31):** one rule, `DateFormatRule` in `shared_ui` (`packages/shared_ui/lib/src/l10n/date_format_rule.dart`), reads the language and the order through `DateOrderScope`, which the app places inside the `Theme` from `dateOrderProvider`; feature packages take no app dependency. It formats and parses the wheel field, the anchor field, the crossings From and To, the crossings table, list and export text, cells and their screen-reader labels, the details long date, the saved row and the default name, and the PNG and PDF export (which draws in its own tree and carries the scope itself). `parseWallDate` and `formatWallDate` are gone.
- **Owner decisions (2026-12-30):** month-first cells are `m.d.yy` (`1.4.24`); the long date is `Monday, August 31, 2026` month-first and unchanged otherwise (Hebrew keeps day-first); About's build date stays `YYYY.MM.DD`; the crossings export text follows the setting and Excel number formats do not change; a saved square's default name keeps the order in force when it was saved.
- **Not a displayed date, so not routed (all machine formats):** About's build date, file names (crossings, image, backup), backup ISO values, Excel serials and number formats. A test (`test/architecture/date_format_single_source_test.dart`) fails when production code builds a date by hand.
- **Intentional distinction (owner instruction, 2026-12-31):** Flutter's Material date picker (the calendar button on the three date fields) keeps Flutter's native, locale-based ordering and is not driven by the saved English date order. No acceptance criterion requires it: they cover the app's own date displays and the saved order. The text field next to it follows the saved order, so with month/day/year saved the field and the picker's own typed-entry mode can differ in an English interface.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Localization" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
