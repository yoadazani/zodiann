# ZOD-SET-003 - Build the Appearance panel

## Metadata

- **ID:** ZOD-SET-003
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build theme selection and the reduced-motion status row.

## Implementation Details

- Theme: System / Dark / Light segmented control.
- Reduced motion: read-only row stating "Follows the system setting" (the app does not override the OS-level accessibility preference, per NFR-X6).

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Appearance" panel.

## Acceptance Criteria

- [x] Switching theme updates the whole app immediately, no restart.
- [x] Theme choice persists across app restarts (ZOD-FND-006).

## Dependencies

- [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md) — Build the Settings screen panel layout
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-UI-016](../shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md) — Make the segmented control adaptive at large text and narrow widths
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1

## Specification References

- NFR-X6
- MASTER.md §9

## Notes

- **Decided here (2026-12-21):** `themeModeProvider` (`apps/astro_mobile/lib/src/theme/theme_mode_provider.dart`) stays an app-level provider: only the app and the Settings screen (also in the app) read the theme, so no feature-accessible contract is needed. The choice is **persisted by this task** (acceptance criterion 2), not by ZOD-SET-007: `themeKey = SettingsKey<String>('theme')` with the value `system`, `dark` or `light`, read in `bootstrapOverrides` before the first frame and written on every change through the new app-level `settingsStoreProvider`. ZOD-SET-007 must include or migrate that key (see its Notes).
- **Verified by tests, and by eye once:** the live switch, the saved choice and the restart (one store across two real startups) are proved by tests; the layout by geometry at 1100, 834, 390 and 320 px, English and Hebrew, text scale 1.0 and 2.0. The Appearance panel was rendered once on the host with the real fonts and compared by eye against the three reference screenshots (no pixel comparison). It was then verified on a physical phone (2026-12-21; see PROGRESS Verification).
- The Reduced motion row states the task's text and adds no setting. The app follows the system preference where it animates (the wheel table and crossings panel, the square board and scroller, the drawer route, the body chip); verifying NFR-X6 across all motion belongs to the NFR tasks.
- Plan: `docs/plans/ZOD-SET-003-appearance-panel.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
