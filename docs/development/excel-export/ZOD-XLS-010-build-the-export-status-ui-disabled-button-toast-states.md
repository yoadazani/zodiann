# ZOD-XLS-010 - Build the export status UI (disabled button + toast states)

## Metadata

- **ID:** ZOD-XLS-010
- **Category:** [Excel Export](../README.md#excel-export) (`excel-export/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done, closed by owner decision 2026-12-30 with a known limitation: implemented, verified on the host and on a physical Android phone; the file the phone saved opens in Excel desktop with three sheets and recalculates cleanly. Not shown: the phone-delivered file open inside a phone spreadsheet app (T-UI-5 criterion 1 is not ticked); ZOD-XLS-011 supplies the real delivery
- **Scope:** MVP

## Description

Wire the Export button's disabled-during-export state and the four toast states to the real export pipeline.

## Implementation Details

- Button disables for the export's duration; toast cycles through preparing (progress bar) → saved (with Share action) / canceled / error (cause + remedy), per EX-6.
- Reuses [ZOD-UI-011](../shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md)'s toast component.

## Design Reference

`design-reference/zodiann/components/components_dark.png` "Feedback" section (the exact four export-toast strings/layouts to reuse).

## Acceptance Criteria

- [ ] T-UI-5 passes: tapping Export offers saving a file, and the saved file opens in Excel with the three sheets.
- [x] Button is non-interactive while export is in progress. (Widget tests and the on-phone run: `onPressed` is null from the tap until the toast is saved, canceled or an error.)
- [x] All four toast states are reachable (success, cancel, error at minimum via simulated failure). (Unit, widget and on-phone tests: preparing with an indeterminate bar, saved with Share, canceled when the save step reports the user closed it (a state the app's own delivery never returns, ZOD-XLS-011), error for a storage, unsupported and unexpected failure. The save step is the `ExportDelivery` seam, faked in the tests.)

## Dependencies

- [ZOD-XLS-009](../excel-export/ZOD-XLS-009-meet-the-export-performance-budget-3s-at-61-61-non-blocking.md) — Meet the export performance budget (≤3s at 61×61, non-blocking)
- [ZOD-UI-011](../shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md) — Implement the toast/feedback component (export status, progress with Stop)

## Specification References

- EX-6
- T-UI-5

## Notes

- **From ZOD-UI-011 (2026-12-17):** use `toastControllerProvider` (injected into feature-package code from the app) with the four export states: `preparing` (progress bar), `computing` (progress and Stop), `saved` (a Share action), `canceled` and `error` (cause and remedy). Add the message, Share, Stop and **dismiss** strings to the ARB files; `dismissLabel` is required on saved, canceled and error. A saved, canceled or error toast stays until the user dismisses it: there is no auto-dismiss, so the export must not rely on one. End the handle on every path, including exceptions (`try`/`finally`), because a preparing or computing toast has no timeout and the user cannot dismiss it. The determinate progress bar needs a fraction; the case where the fraction is unknown is open under the plan's D6.
- **Share and re-arming (ZOD-UI-011, 2026-12-17):** a Share tap marks the action used and it is drawn disabled; if the system share sheet is cancelled, call `handle.rearmAction()` so the user can share again, since the toast stays until dismissed.
- **From ZOD-XLS-009 (2026-12-28):** call `buildExportBytes` (it runs the build on a background isolate; never run the builders on the UI isolate). It cannot report a fraction and cannot be stopped, so the "preparing" toast needs the **indeterminate bar** that ZOD-UI-011 (D6) left open: build it here. Move `shared_export_xlsx` from `dev_dependencies` to `dependencies` in `apps/astro_mobile` and **repeat the runtime-closure audit** (`docs/privacy/dependency-audit.md`, `docs/licensing/third-party-inventory.md`, the build of the release APK for `archive` and `posix`).
- **ZOD-XLS-010 (2026-12-28), plan `docs/plans/ZOD-XLS-010-export-status-ui.md`:** delivered the Export button (enabled on the Square route, non-interactive while an export runs), `ExportController` (`apps/astro_mobile/lib/src/export/`), the `ExportDelivery` seam, the indeterminate bar in `shared_ui`, the toast strings (English and Hebrew), `shared_export_xlsx` moved to `dependencies` and the closure audit repeated (`archive` 4.7.1 is in the release build, `posix` 6.5.4 is in the closure but not linked; the About licence list gained an `archive` tag). **Criterion 1 is open:** it needs the saved file opened in Microsoft Excel. ZOD-XLS-011 now supplies the real file and the share sheet (the placeholder `PendingExportDelivery` is replaced in `appOverrides`), but no app on the test phone renders a spreadsheet, so the Excel check remains. **Cancellation:** the build runs on an isolate that cannot be stopped and the "preparing" toast has no Stop (the design); the canceled toast is the user closing the save step (`ExportDelivery.save` returning `canceled`). ZOD-XLS-011's delivery has no save dialog and never returns `canceled`, so that state has no production path; it stays in the seam and the toast. **Indeterminate bar:** the ZOD-UI-011 D6 decision (determinate only) was amended as ZOD-XLS-009 D2 handed over; see the amendment in `docs/plans/ZOD-UI-011-toast-feedback-component.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Excel Export" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
