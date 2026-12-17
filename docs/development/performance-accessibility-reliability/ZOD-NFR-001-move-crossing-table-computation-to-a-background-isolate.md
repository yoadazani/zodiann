# ZOD-NFR-001 - Move crossing-table computation to a background isolate

## Metadata

- **ID:** ZOD-NFR-001
- **Category:** [Performance, Accessibility & Reliability](../README.md#performance-accessibility-reliability) (`performance-accessibility-reliability/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done, with **criterion 1 (NFR-P3 smoothness) not met**, recorded as an accepted exception (see the criteria and the closing note). Criterion 2 (Stop) passed.
- **Scope:** MVP

## Description

Run [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md)'s query inside an `Isolate.run`, so dragging/playback never stalls while a long-range crossing table computes (ARCH-1). _As built it uses `Isolate.spawn` with a kill handle instead, because `Isolate.run` returns no handle and so cannot be stopped (plan D1; see the closing note)._

## Implementation Details

- Wrap the isolate-safe query API from [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) in `Isolate.run`, passing only sendable data in/out.
- Surface progress to the UI (consumed by [ZOD-UI-011](../shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md)'s progress toast) and support cancellation via the toast's Stop action.

## Design Reference

No direct design reference applies to the mechanism; the resulting UI is [ZOD-UI-011](../shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md) (progress toast with Stop).

## Acceptance Criteria

- [ ] NFR-P3 passes: computing the maximum-range crossing table does not block the interface; a drag gesture performed in parallel stays smooth. _**Not met; accepted exception, not a pass** (owner, 2026-12-17). The interface kept drawing and the drag kept moving during the 2 s search, but on the Galaxy A51 the ZOD-NFR-002 rule (build p99 ≤ 16 ms, no frame over 32 ms) was missed: build p99 while computing 19.2, 19.1 and 21.5 ms; worst frame 37.2, 32.5 and 32.6 ms. Cause, limits and what was tried: [record](../../spikes/ZOD-NFR-001-crossing-isolate-check.md)._
- [x] Stop actually cancels the isolate computation, not just hides the toast. _Passed: a host test shows the killed isolate's work stops growing; on the phone the isolate exited in under about 1.3 ms in 19 of 20 Stops (one took 11.5 ms), measured with a temporary instrument that is not in the committed code (see the record)._

## Dependencies

- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)
- [ZOD-UI-011](../shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md) — Implement the toast/feedback component (export status, progress with Stop)

## Specification References

- ARCH-1
- NFR-P3

## Notes

- **From ZOD-CRS-004 (2026-11-29):** call `queryCrossings` inside the isolate and build the port there; `Isolate.run` takes the request and returns the result; progress and Stop are this task's. If it cuts the range it must remove shared-instant duplicates and show the rows match. `Isolate.run` returns no isolate handle, so stopping a running computation (criterion 2) needs another mechanism; an optional per-body progress callback can be added to the query without breaking callers.
- **Start condition (owner decision, 2026-11-29):** this task may start once ZOD-CRS-004 has its implementation, host tests and independent code review passed, even while its criteria 2 and 4 are open (met, `7a57df7`; `fe56900` changed the device test only). Its other dependencies still apply.
- **From ZOD-WHL-021 (2026-12-07):** the background call exists: `_searchInIsolate` in `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart` (`Isolate.run`), reached through `wheelCrossingSearchProvider`, one query at a time (`CrossingSearch`). Progress and Stop remain. The backup library's Pluto cache is filled at startup, before any second isolate calls it.


- **From ZOD-UI-011 (2026-12-17):** the toast component exists. Read `toastControllerProvider` (`apps/astro_mobile/lib/src/toast/toast.dart`) and, for feature-package code, take the controller (or a function that shows a toast) by injection from the app, since a feature package cannot import the app. Show `ZodiannToastSpec.computing(message, progress, stopLabel, onStop)`, update its progress through the returned handle (throttling is the caller's), and at the end update the handle to a canceled, saved or error spec. A tap on Stop leaves the toast as it is and draws the action disabled, so the cancellation code must update the handle itself; the action re-arms only when its label or kind changes. **End the handle on every path, including exceptions (`try`/`finally`):** an active toast has no timeout and cannot be dismissed by the user. Actually cancelling the isolate computation is this task's criterion 2; ZOD-UI-011 delivered only the Stop action and `onStop`.
- **Closing note (2026-12-17):** the search runs in a cancellable isolate (`Isolate.spawn`, not `Isolate.run`: it needs a handle to stop the work), with a progress toast (shown after 600 ms, updated at most every 100 ms) and Stop. **Criterion 2 passed** (the isolate exits in under about 1.3 ms in 19 of 20 device Stops, one 11.5 ms, measured with a temporary instrument; the host test shows the work stops). **Criterion 1 (NFR-P3) was not met and is closed as an accepted exception by the owner, not as a pass.** Final measurement on the Galaxy A51 (profile build, three runs, the ZOD-NFR-002 method): build p99 while computing **19.2, 19.1 and 21.5 ms** against the limit of 16; worst frame **37.2, 32.5 and 32.6 ms** against the limit of 32. The remaining cost is the frame the result arrives in: mounting the 7 visible result rows takes 25 to 30 ms on the phone with no drag at all, and 32 to 37 ms with the drag. Two drag-frame costs and the panel's rebuilds on progress steps were fixed and kept; a hidden, staged build of the rows was measured but not adopted, because it delays the result and the toast's end and the owner stopped further optimization. The acceptance criteria were not changed. See `docs/spikes/ZOD-NFR-001-crossing-isolate-check.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Performance, Accessibility & Reliability" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
