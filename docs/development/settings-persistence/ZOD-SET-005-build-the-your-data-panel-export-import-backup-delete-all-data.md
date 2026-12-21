# ZOD-SET-005 - Build the "Your data" panel (export/import backup, delete all data)

## Metadata

- **ID:** ZOD-SET-005
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see Notes)
- **Scope:** MVP

## Description

Build the "Your data" panel: its layout, the Export and Import controls (shown but disabled until ZOD-DAT-008 provides the functionality) and the destructive delete-all-data action with its confirmation dialog.

## Implementation Details

- Export backup and Import backup rows (DATA-3, DATA-9) appear in the panel as in the reference but are **disabled** (not tappable, shown as unavailable to assistive technology) until [ZOD-DAT-008](ZOD-DAT-008-implement-backup-export-import-single-json-file.md) implements the export/import functionality. This task builds only the rows; the file format, export and import logic belong to ZOD-DAT-008, which connects and enables the controls. This removes the earlier circular dependency (decision 2026-12-20): ZOD-DAT-008 depends on this task, and this task does not depend on it.
- Delete all data: red label/button, opens the confirmation dialog ([ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md)) before executing (DATA-10).

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Your data" panel; `design-reference/zodiann/screens/04-settings_delete-dialog_desktop_en_dark.png` (the exact confirmation dialog to reuse via [ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md)).

## Acceptance Criteria

- [x] The Export and Import rows are present in the panel and are disabled until ZOD-DAT-008 connects them; tapping them does nothing and no export or import code is required for this task to be complete.
- [x] The export and import behaviour (a single versioned JSON file; import replaces settings and adds, not replaces, saved squares) is **not** a criterion of this task: it is verified in ZOD-DAT-008, which also enables the controls.
- [x] Delete-all-data requires confirmation via the dialog before any data is removed.

## Dependencies

- [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md) — Build the Settings screen panel layout
- [ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md) — Implement the dialog component

## Specification References

- DATA-3
- DATA-9
- DATA-10
- MASTER.md §9

## Notes

- Plan: [`docs/plans/ZOD-SET-005-your-data-panel.md`](../../plans/ZOD-SET-005-your-data-panel.md) (one plan-review round).
- **Built:** `YourDataPanel` (`apps/astro_mobile/lib/src/settings/your_data_panel.dart`). Export and Import are plain disabled buttons (`onPressed: null`); ZOD-DAT-008 enables them by passing callbacks there. Delete all data is a danger row; only an explicit confirm calls `deleteAllDataProvider` (`delete_all_data.dart`), whose default does nothing, so **nothing is removed yet**: ZOD-DAT-010 replaces that default with the wipe. The Delete button is disabled while the dialog and the action are pending.
- **Dialog copy differs from the mock in one string:** the message has no saved-squares count ("Your settings and all saved squares will be removed from this device. ..."), because no saved-squares store is connected to the app yet.
- **Not checked:** the panel on a physical phone.

- **From ZOD-UI-013 (2026-11-23):** open it with `showZodiannDialog<T>(context, builder: ...)` returning a `ZodiannDialog(title:, message:, actions:)`; the caller localizes every string and builds the `ZodiannButton`s. Escape, a scrim tap and the back button complete the future with `null` and run no callback, so treat only an explicit value (the confirm button pops `true`) as consent. Put `autofocus: true` on Cancel for a destructive confirmation. There is **no re-entry guard**: disable the trigger while the future is pending, or a second tap stacks a second dialog.
- **Button touch target (ZOD-UI-004, D3 / U2):** `ZodiannButton` takes max(drawn, 44) layout height and max(drawn width, 44) width. A container sized by its content grows by 6 (small) / 2 (regular) px per side compared with the mockup unless its padding absorbs the margin (e.g. the crossings panel head 56 → 68). Very short labels (small "OK", "1") get transparent side margins.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
