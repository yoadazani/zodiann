# ZOD-NFR-007 - Verify drawer dialog-equivalent focus behavior (NFR-X3)

## Metadata

- **ID:** ZOD-NFR-007
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (2026-12-16, host)
- **Scope:** MVP

## Description

Confirm the drawer specifically behaves as a focus-trapping dialog for assistive tech, distinct from the general NFR-X2 sweep.

## Implementation Details

- Dedicated verification that the drawer opens as a modal dialog with focus retained inside, and returns focus to the hamburger on close (already built in [ZOD-NAV-004](../navigation/ZOD-NAV-004-implement-drawer-top-bar-accessibility-behavior.md); this task is the explicit NFR-X3 sign-off).

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [x] NFR-X3 explicitly signed off as passing, cross-referenced from ZOD-NAV-004's implementation.

## Dependencies

- [ZOD-NAV-004](../navigation/ZOD-NAV-004-implement-drawer-top-bar-accessibility-behavior.md) — Implement drawer/top-bar accessibility behavior

## Specification References

- NFR-X3

## Notes

- **NFR-X3 signed off as passing (2026-12-16, host).** Sign-off test: `apps/astro_mobile/test/navigation/drawer_dialog_focus_nfr_x3_test.dart` (16 tests, desktop 1440×900 and phone 390×844, real app shell with a focusable screen behind). It checks that the drawer opens named as a route and hides everything behind it from a screen reader; that focus enters on the active item; that Tab and Shift+Tab (12 keys each) stay inside and never reach the screen or the hamburger; that focus returns to the hamburger (keyboard, screen-reader focus event, spoken "collapsed") after Escape, the close button, Android back or a backdrop tap, **after focus had moved inside the drawer**; and that Tab then moves on to the screen. Builds on ZOD-NAV-004 (plan `docs/plans/ZOD-NAV-004-drawer-accessibility.md`), which built the behaviour.
- **Evidence:** code head `1521851` (tests run at `0cfb2c4`; the last commit changes a comment only). `dart run melos run lint` exit 0; `dart test test/architecture` 348 passed; `flutter test` `apps/astro_mobile` 481 passed; `shared_ui` drawer route and drawer tests 86 passed. One independent whole-branch review: no Critical or Important finding.
- **Mutation checks:** dropping `_menuFocus.requestFocus()` in `app_shell.dart` failed 8 tests (the four return tests at each size). Removing `traversalEdgeBehavior: closedLoop`, and setting it to `parentScope`, failed none: Flutter's default is `parentScope` and the framework already disables focus on routes below a modal route, so that line is not observable in a host test. The trap test guards the observable contract, not that line.
- **Device:** no new phone run. The device evidence is ZOD-NAV-004's TalkBack check on an Android phone (collapsed, lands on the active item, returns to the hamburger), with its limits. Focus return after moving inside the drawer is host-tested only.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
