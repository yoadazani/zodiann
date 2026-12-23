# ZOD-DAT-007 - Implement last-screen-state persistence (resume on relaunch)

## Metadata

- **ID:** ZOD-DAT-007
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Completed (host and phone)
- **Scope:** MVP

## Description

Persist each screen's last state so relaunching the app returns the user to where they left off, per DATA-2 and NAV-5.

## Implementation Details

- Wheel screen: last-viewed time and drag mode.
- Square screen: last mode/anchor/size (independent of any named saved square).
- On relaunch, the last-active route (per NAV-5/T-UI-1) and that screen's last state both restore.

## Design Reference

No direct design reference applies — behavioral persistence layered on already-built screens.

## Acceptance Criteria

- [x] T-UI-1's "reopening the app returns to the last screen" portion passes.
- [x] The wheel/square's last-viewed state (not just the route) is restored, not reset to defaults.

## Dependencies

- [ZOD-WHL-025](../zodiac-wheel/ZOD-WHL-025-implement-responsive-wheel-screen-layout-desktop-tablet-phone.md) — Implement responsive wheel-screen layout (desktop/tablet/phone)
- [ZOD-SQR-020](../gann-square/ZOD-SQR-020-implement-responsive-square-screen-layout-desktop-tablet-portrait.md) — Implement responsive square-screen layout (desktop/tablet-portrait/tablet-landscape/phone)
- [ZOD-FND-006](../foundations-architecture/ZOD-FND-006-local-storage-infrastructure-shared-preferences-sqlite-drift-schema-v1.md) — Local storage infrastructure: `shared_preferences` + SQLite (drift) schema v1
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- DATA-2
- NAV-5
- T-UI-1

## Notes

- **From ZOD-NAV-003:** NAV-003 split the "relaunch returns to the last screen" clause of T-UI-1 out to this task (product-owner decision P3). Inject the saved screen with `buildAppRouter(initialLocation: …)` through the `appRouterProvider` override (pinned by `apps/astro_mobile/test/navigation/t_ui_1_test.dart`). A cold-start platform link (`defaultRouteName`) **overrides** an injected `initialLocation`, so a `zodiann://` link wins over the restored screen (tested). Read the current screen from `activeRouteProvider`; do not persist `router.state.uri` directly (it can still carry a query, while `activeRouteProvider` is always one of the five screens).

- **From ZOD-FND-014:**
  - **Restoring the route:** override `appRouterProvider` with `buildAppRouter(initialLocation: saved.path)`, disposing it in `ref.onDispose`.
  - **Storage format:** `AppRoute.name` is recommended, never a path or a translated title. The format is this task's decision.
  - **Stale values:** a stale or unknown value lands on the wheel (tested).
  - **Precedence:** a platform deep link (a `defaultRouteName` other than `/`) takes precedence over the restored `initialLocation` (go_router `_effectiveInitialLocation`).

- **From ZOD-DAT-010 (2026-12-21):** "Delete all data" returns the app to first launch in place. Store the saved screen through `SettingsStore` so `clear()` removes it, **and write it through `settingsWriteQueueProvider`, never directly**, so the wipe can hold the write, and reset any in-memory copy of it in `delete_all_data.dart`, as the retained `squareStateProvider` and `wheelStateProvider` are now invalidated there (they are the examples of in-memory state the wipe must reset).

- **Result (2026-12-23):** implemented and verified on the host and on a Galaxy A51 through `com.zodiann.app.devicetest`. Plan: `docs/plans/ZOD-DAT-007-last-screen-state-persistence.md`. The last screen is saved as `lastScreen` (an `AppRoute.name`), the wheel as `lastWheelState` (moment, drag mode, step) and the square as `lastSquareState` (mode, anchor with its offset, size, step hours, Custom flag), each a versioned JSON string, used whole or not at all. A cold-start deep link still wins. The wheel opens at its saved moment with the Sun at that moment under the pointer (WH-14 now applies to a first launch, to "Delete all data" and to an invalid record). The saved screen state is not in the DATA-3 backup, and "Delete all data" and an import reset the screens' saved state. `ZOD-SET-007` must not fold the three keys into `UserSettings`: they are view state.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
