# ZOD-WHL-017 - Build automatic playback (play/pause)

## Metadata

- **ID:** ZOD-WHL-017
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Build the play button that automatically steps time forward at a fixed interval until stopped.

## Implementation Details

- 48px `accent` disc play button; becomes an `accent` ring with a pause glyph while playing.
- Steps at one step-size unit every 110ms, with no easing between steps (MASTER.md §12 "Motion").
- Stops automatically when the user navigates to another screen (WH-12, implemented jointly with [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md)).
- Under reduced motion (NFR-X6), playback still steps at the same cadence — only the *animation* between states is removed, not the stepping itself (per MASTER.md §12's explicit callout).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (play button, idle state); `design-reference/zodiann/MASTER.md` §7.3 "Transport" and §12 "Motion" (110ms step cadence, reduced-motion behavior).

## Acceptance Criteria

- [x] Playback advances exactly one step every 110ms while active.
- [x] Navigating away from the wheel screen stops playback (verified jointly with ZOD-NAV-003/T-UI test).
- [x] With reduced motion enabled, playback still steps at 110ms but without inter-step animation.

## Dependencies

- [ZOD-WHL-015](../zodiac-wheel/ZOD-WHL-015-build-the-time-panel-step-size-segmented-control.md) — Build the Time panel: step-size segmented control
- [ZOD-WHL-016](../zodiac-wheel/ZOD-WHL-016-build-the-time-panel-back-forward-step-buttons.md) — Build the Time panel: back/forward step buttons
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- WH-11
- WH-12
- NFR-X6
- MASTER.md §7.3, §12

## Notes

- **State (2026-12-07):** Done on host evidence; nothing mounts the wheel screen before ZOD-WHL-025, and the leave-screen proof runs against the app's routes with stub screens. Plan: `docs/plans/ZOD-WHL-017-playback.md`. Playback also pauses when the app is hidden; Back, Forward, Now, a typed date and a step change do not stop it.
- **From ZOD-WHL-016 (2026-12-07):** playback calls `WheelController.stepBy(1)` and stops when `WheelState.canStepBy(1)` is false (`stepBy` refuses a step that would leave 1900 to 2100). The play button replaces the empty 48 px `SizedBox` in `WheelTransportRow`. Keep the `Focus` node on the gap after Back: a disabling button hands the keyboard focus to it.
- **From ZOD-NAV-003:** stop playback when the user leaves the wheel (WH-12) by listening in the **app layer**, not in `feature_wheel` (feature packages never import the app layer): `ref.listen(activeRouteProvider, (_, next) { if (next != AppRoute.wheel) <call the feature's stop method>; })`. The seam is proven with a fake 110 ms timer in `apps/astro_mobile/test/navigation/screen_switch_test.dart` (drawer, `router.go` and a warm deep link each stop it; a refresh or a `go` to the same screen does not). Closing this task's playback criterion means adding the real timer to that wiring and re-running that proof against it. A screen's own `State` is disposed on leave, so a timer owned by the screen needs no listener.

- **Icon buttons (ZOD-UI-004):** follow the button state model: `ZodiannStates` (hover brightness 1.12 over 150 ms, pressed 0.94 + 1 px down, disabled 0.42), the keyboard-only 2 px `focus` ring at offset 2 (`ZodiannFocusRingPainter` pattern) and a ≥ 44 × 44 hit target.
- **From ZOD-WHL-009 (2026-12-06):** this task closes the playback half of ZOD-WHL-009 criterion 2 with a host widget test: `UnderPointerReadout`'s text changing during playback. If ZOD-WHL-010's drag test already exists, tick that criterion and set ZOD-WHL-009 Done; otherwise leave it to ZOD-WHL-010.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
