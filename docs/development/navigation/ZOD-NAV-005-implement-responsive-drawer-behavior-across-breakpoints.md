# ZOD-NAV-005 - Implement responsive drawer behavior across breakpoints

## Metadata

- **ID:** ZOD-NAV-005
- **Category:** [Navigation & App Shell](../README.md#navigation) (`navigation/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (2026-12-14; host and an Android phone)
- **Scope:** MVP

## Description

Verify and implement the drawer's identical-pattern behavior across phone, tablet, and desktop widths (NAV-7), since large screens must not silently become a permanent sidebar.

## Implementation Details

- Apply the three breakpoints from MASTER.md §6 (phone <700, tablet 700–1099, desktop/tablet-landscape ≥1100) to the drawer's width calculation (`min(320, 86%)`) and overlay behavior.
- Confirm no breakpoint renders the drawer as permanently docked content (a common anti-pattern this task exists to explicitly prevent).

## Design Reference

`design-reference/zodiann/MASTER.md` §6 "Breakpoints"; `design-reference/zodiann/responsive/tablet/*` and `responsive/mobile/*` drawer captures if present, else infer identical behavior from the desktop capture at narrower widths.

## Acceptance Criteria

- [x] Drawer width is `min(320, 86%)` at every tested breakpoint.
- [x] No breakpoint shows the drawer as permanently visible/docked.

## Dependencies

- [ZOD-NAV-002](../navigation/ZOD-NAV-002-implement-the-side-navigation-drawer.md) — Implement the side navigation drawer

## Specification References

- NAV-7
- MASTER.md §6

## Notes

- **Evidence (commit `a10f412`):** `apps/astro_mobile/test/navigation/drawer_shell_test.dart`, groups `never docked (NAV-7)` (320 to 1440, en and he) and `resized while open (NAV-7)`. No production code changed; ZOD-NAV-002 built the behaviour.
- The drawer is deliberately not breakpoint-aware (NAV-7, MASTER §5: the same at every size). "Apply the three breakpoints" above means they are applied as test widths.
- There is no tablet drawer capture under `design-reference/zodiann/responsive/tablet/`; tablet behaviour is inferred from the desktop and mobile captures.
- **Phone check (2026-12-14, Galaxy A51, Android 13, debug devicetest build), driven over `adb` with screenshots and the accessibility tree, in English and in Hebrew (per-app language):**
  - portrait and landscape: the panel is 840 px (320 logical at 420 dpi) on the start side, with the dimmed strip beside it;
  - landscape with the drawer open: the list scrolls to "About and sources" / "אודות ומקורות"; rotating back keeps the drawer open;
  - a swipe toward the start edge closes it in both orientations; a short swipe toward the open side does not (portrait); a tap on the strip closes it (portrait).
  - **Not covered:** the 86 % rule (this phone is 411 logical wide, so the 320 cap applies; host tests cover 320 and 360), tablet hardware and desktop widths (landscape on this phone is in the 700–1099 band, so that band was seen on a phone), TalkBack, and how the motion feels to a finger (swipes were injected).
- **Found on the way, not fixed (outside this task):** `android/app/build.gradle.kts` applies the `.devicetest` suffix to debug builds only, but its comment's example `flutter build apk -PzodiannDeviceTest=true` is a release build, which keeps `com.zodiann.app`. Use `--debug`.
- **Deferred review minors (test coverage):** after a resize, neither a scrim tap nor a completed swipe-to-close is asserted; at 844 × 390 the last item is not asserted reachable by scrolling.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Navigation & App Shell" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
