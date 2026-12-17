# ZOD-UI-011 - Implement the toast/feedback component (export status, progress with Stop)

## Metadata

- **ID:** ZOD-UI-011
- **Category:** [Shared UI & Design System](../README.md#shared-ui-design-system) (`shared-ui-design-system/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Build the toast system used for Excel export status and long-running crossing-table computation progress.

## Implementation Details

- Export toast states: preparing (with a progress bar), saved (with a Share action), canceled, error (with a cause and a remedy) — matches EX-6 exactly.
- Long-computation progress toast includes a Stop action (NFR-P3).

## Design Reference

`design-reference/zodiann/MASTER.md` §10 "Feedback"; `design-reference/zodiann/components/components_dark.png` "Feedback" section (shows all five toast states listed verbatim: preparing, saved with Share, canceled, failed with remedy, computing with Stop).

## Acceptance Criteria

- [x] All toast states in the component sheet are implemented with matching copy structure (status + optional action).
- [x] The "computing" toast's Stop action actually cancels the underlying isolate computation (ties to ZOD-NFR-001/003). _Component half done here (the Stop action and `onStop`); cancelling the isolate is ZOD-NFR-001's criterion 2 — see Notes._
- [x] Dismissing/closing a toast without action is never treated as an error (EX-7 "closing the share sheet without choosing is not an error" — equivalent principle).

## Dependencies

- [ZOD-UI-001](../shared-ui-design-system/ZOD-UI-001-implement-the-color-token-values-dark-light.md) — Implement the color token values (dark + light)
- [ZOD-UI-002](../shared-ui-design-system/ZOD-UI-002-implement-the-typography-scale.md) — Implement the typography scale
- [ZOD-UI-003](../shared-ui-design-system/ZOD-UI-003-implement-spacing-radius-elevation-and-sizing-tokens.md) — Implement spacing, radius, elevation, and sizing tokens

## Specification References

- EX-6
- EX-7
- NFR-P3
- MASTER.md §10 "Feedback"

## Notes

- **Floating layer (ZOD-UI-003):** use `ZodiannElevation.floating` (the theme extension) for the shadow, plus `floatingOutline` (1 px `line`) painted *outside* the box, e.g. as `BoxShadow(color: side.color, spreadRadius: side.width)` after `floating`. The outline applies in both themes (product-owner decision, 2026-11-13).

- **Scope split of criterion 2 (2026-12-17):** the criterion has two halves. This task delivers the **Stop action and its `onStop` callback** (the component half: the action is drawn, fires once, is drawn disabled once spent, and re-arms only when the caller replaces it; tested in `toast_controller_test.dart`, `toast_host_test.dart` and `toast_test.dart`). Stopping the underlying isolate computation is **owned by ZOD-NFR-001**, which depends on this task and has the isolate (`Isolate.run` has no cancellation handle); it is ZOD-NFR-001's own criterion 2. The checkbox above is ticked for the component half only.
- **Reference corrected (2026-12-17):** the criterion's "(ties to ZOD-NFR-001/003)" should read ZOD-NFR-001 only. ZOD-NFR-003 is the square-latency measurement and is unrelated to cancellation. The criterion text is left as written.
- **Behaviour delivered (plan `docs/plans/ZOD-UI-011-toast-feedback-component.md`):** `ZodiannToast`, `ZodiannToastController` (per-operation `ZodiannToastHandle`), `ZodiannToastHost` in `shared_ui`; `toastControllerProvider` and `ToastLayer` in the app shell. Five states: preparing and computing (progress bar, no dismiss while active), saved (Share), canceled, error (the three dismissible by a tap). No toast is ever evicted, capped or timed out; independent operations coexist. All strings are supplied pre-localized by the caller, and `dismissLabel` is required on the three dismissible kinds.
- **Swipe to dismiss (owner request, 2026-12-17):** a result toast (saved, canceled, error) also dismisses by a swipe toward the physical left in left-to-right and the physical right in right-to-left; a progress toast ignores swipes. It follows the same path as a tap (`dismissByUser`: `onDismissed`, never the action, never an error) and adds no animation, timer or cap.
- **Obligation on every caller:** an active toast has no timeout and the user cannot dismiss it, so the owner must end its handle (update to a terminal toast, or `dismiss`) on every path, including exceptions (`try`/`finally`); otherwise it stays on every screen for the session.

- **Mutation checks (2026-12-17):** each break below made the named tests fail, and the restored code passed: `dismissByUser` allowed on a progress toast; the oldest toast evicted when a fourth is shown; a 5 s `Timer` dismissing terminal toasts; `update` replacing entry 0; the action re-armed on every update; the host as a `Column` sibling (8 host tests fail); `StackFit.expand`; no `shrinkWrap`; no scroll to the newest; the host not passing the drawn kind and label (the stale Stop tap test).
- **Review (2026-12-17):** one independent whole-branch review. Fixed test-first: a Stop tap landing after the operation turned the toast into a saved one fired Share; a used Share could not be re-armed (`ZodiannToastHandle.rearmAction()` added); the progress fraction is clamped. **Keyboard overlap (review finding 2), owner decision 2026-12-17 (option 2):** while the keyboard is open the whole stack moves to the top, below the top bar and within the safe area, and returns to the bottom-centre when it closes; implemented and tested (host and shell tests, including a focused field under a Scaffold).
- **Swipe check on the phone (2026-12-17, same side-by-side build, Hebrew right-to-left):** a swipe to the left on a saved toast did nothing; swipes to the right on the preparing and computing toasts did nothing (the computing one kept counting and its Stop stayed armed); a swipe to the right dismissed saved, error, canceled and a computing toast that had finished and become a result, and the stack closed up with no animation. English left-to-right was not run on the device (it needs a language change on the phone); the widget tests cover it.
- **TalkBack device check: Passed (reported by the product owner, 2026-12-17).** The owner completed the TalkBack checks on the physical phone, including the progress toast turning into a terminal result (the go/no-go item in the plan's Risks). The go/no-go item is closed as go; no implementation change was needed. The light theme and English (left-to-right) were not covered by the checks I ran on the device.
- **Device check (2026-12-17, owner-approved, physical phone, side-by-side debug build `com.zodiann.app.devicetest` of `tool/toast_preview.dart`; the production app was not touched):** dark theme and Hebrew RTL: dot at the start edge, action at the end edge, bar fills from the start, five toasts stacked above the navigation bar. Stop turned the computing toast into the canceled one in place; a tap dismissed each result; the preparing toast could not be dismissed; the computing toast turned into saved in place when it finished. Keyboard: opening it on the time field moved the stack to the top below the app bar with the field uncovered, and closing it restored the bottom position. TalkBack (temporarily enabled, then restored): the accessibility tree has one node per toast with the message (and "Dismiss" for results), Share as its own node, and no dismiss on the progress toast. What TalkBack speaks is not observable over adb, so that part was left to a person listening (see the next entry); the light theme and English were not run on the device by me.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Shared UI & Design System" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
