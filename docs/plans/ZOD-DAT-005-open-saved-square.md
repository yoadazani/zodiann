# ZOD-DAT-005 Open a Saved Square Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see "Execution mode"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** The Open button on a Saved squares row (and the phone overflow's Open item) loads that `SquareConfig` into the Square screen's state and navigates to the Square screen, so the screen shows the same square that was saved, with the saved anchor offset intact (DATA-4), also after a time-zone or DST change.

**Architecture:** Two small pieces. (1) `feature_square` gets the reverse of `squareConfigFromState`: a pure `squareStateFromConfig(config, {current})` and a controller method `SquareController.load(SquareConfig)` that replaces the state in one assignment. (2) The app layer's `SavedSquaresRoute` builds each row's `onOpen`: it calls `load`, then `context.go(AppRoute.square.path)`. No feature package navigates, so no feature-accessible route contract is needed (see D1).

**Tech Stack:** Flutter / Dart, Riverpod 3, `gann_core` (`SquareConfig`), `feature_square` (`squareStateProvider`), `go_router`, existing `SavedSquaresScreen` / `SavedSquareRow`.

**Task:** `docs/development/settings-persistence/ZOD-DAT-005-implement-open-load-a-saved-square-into-the-square-screen.md`. **Spec:** UC10, DATA-4. **Design:** no new element (task file); the Square screen populated from stored state, `screens/03-saved-squares_*` for the row's Open action.

## Scope

In: the mapper, the controller `load`, the `onOpen` wiring on every row, the navigation, tests, and the proof that closes ZOD-DAT-002 criterion 1.

Out: rename (DAT-003), delete (DAT-004), the storage-layer cap (DAT-006), last-screen restore (DAT-007), highlights and spiral state on the Square screen (SQR highlight tasks, EXT-008), a "unsaved changes" confirmation before replacing the current square (not specified; see Open items).

## Global Constraints

- No literal text, colour or size in widgets; Open adds no new visible string (the button and menu item exist). If a failure message turns out to be needed, it is an ARB key in EN and HE.
- Feature packages never import the app layer. The mapper and `load` are in `feature_square`; the navigation is in `apps/astro_mobile/lib/src/saved/`.
- Tests: low-memory machine, one package at a time, the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, run from the package directory), only unrun tests after an interruption. Device: physical phone only, never overwrite or remove the installed app, `-d <device id>`.

## Decisions (proposed, to confirm at approval)

- **D1. Where the route contract lives.** The ZOD-FND-014 note asks where a feature-accessible route contract lives. Decision: nowhere new. The only caller is the Saved squares screen, which is in the app layer and already uses `AppRoute`; the feature package exposes only state (`load`). `AppRoute`'s doc comment about the pending decision is updated to say it is settled. A later feature-side navigation reopens this.
- **D2. What is restored.** `mode`, `anchor` (the saved `OffsetDateTime`, instant and offset, unchanged), `size`, `stepHours`. Numbers mode saves no anchor, so the state keeps its current anchor (it is hidden in numbers mode and used by the next date mode, as in SQR-001). `pickedCell` is cleared (selection follows today, as after a size change that drops it) and `customSize` is set to `false`: the size control derives Custom from any non-preset side (`squareSizeIsCustom`), so a saved side of 15 shows Custom with no flag. The Square screen has no highlight or spiral state yet, so a config's `highlights`, `spiralStart` and `spiralRotation` are not applied; every config the app can save today carries the defaults (D1 of DAT-002), so the loaded square is identical. When highlight or spiral state is added, `squareStateFromConfig` takes them from the config (noted in the doc comment and the task notes).
- **D3. Order: load, then navigate.** `onOpen` assigns the state, then calls `context.go`. `go` replaces the Saved route, so the Square screen mounts fresh over the loaded state; the provider is not auto-disposed, so the state survives the route change. The state change before navigation cannot be seen half-applied because `load` is one assignment.
- **D4. Time zone and DST (DATA-4).** The anchor is stored and restored as an `OffsetDateTime` (instant plus offset), so nothing is recomputed from the device zone at load. Dates mode shows the saved wall-clock dates regardless of the device zone. Date-and-time mode re-displays the saved instant in the device's current zone (task note, per the ZOD-GAN-003 decision); the anchor instant and offset are identical. The proof tests (Task 3) override `squareTimeZoneProvider` to a different zone and to a DST-shifted offset after saving and assert the state's anchor and the dates-mode cell labels are unchanged.
- **D5. Open stays enabled while a save is in flight?** Open does not touch the store (it uses the row's already-read config), so it is not gated on the store or on `saveInFlightProvider`.
- **D6. Criterion 1 of ZOD-DAT-002.** This task ticks it, with the round-trip test of Task 3 as evidence (save through the real flow, open the row, compare the Square screen's state with the saved config's fields).

## Task 1: Mapper and controller `load` (TDD)

**Files:** create `packages/feature_square/lib/src/state/square_state_from_config.dart`, export it in `feature_square.dart`; modify `square_state.dart` (add `SquareController.load`); tests `packages/feature_square/test/state/square_state_from_config_test.dart` and an addition to the controller's existing test file.

- [ ] Failing tests: a dates config with a non-zero-offset anchor (`OffsetDateTime(..., 330)`), size 15, `stepHours` 6 maps to a state with the same mode, anchor (instant and offset), size, `stepHours`, `pickedCell == null`, `customSize == false`; a numbers config keeps `current.anchor`; a size-61 config is accepted; the round trip `squareStateFromConfig(squareConfigFromState(s, ...), current: s)` equals `s` with the pick and Custom flag cleared, for all three modes.
- [ ] Controller test: `load(config)` replaces the whole state in one notification (a listener sees exactly one change); loading the same config twice notifies once; after `load`, `setMode` and `setSize` still behave as before (a tapped cell from before the load is gone).
- [ ] Run `cd packages/feature_square; ../../.fvm/flutter_sdk/bin/flutter test test/state/square_state_from_config_test.dart`; expected RED: undefined name. Implement; run again; then the whole `feature_square` suite.

## Task 2: Wire Open on the rows (TDD)

**Files:** modify `apps/astro_mobile/lib/src/saved/saved_squares_screen.dart` (take `onOpen: void Function(SquareConfig)?` and pass `() => onOpen(square)` to each `SavedSquareRow`; `null` keeps Open disabled, as the existing screen tests rely on) and `saved_squares_route.dart` (supply it); tests in `apps/astro_mobile/test/saved/`.

- [ ] Failing widget tests, pumped under the real router with `appScreenFor`: tapping Open on a row loads that square into `squareStateProvider` and the Square screen is shown (`AppRoute.square`); on the phone width the overflow menu's Open does the same; with two rows, each Open loads its own square; the screen constructed without `onOpen` still shows Open disabled (existing tests unchanged).
- [ ] Run `cd apps/astro_mobile; ../../.fvm/flutter_sdk/bin/flutter test test/saved`; RED, implement, GREEN.

## Task 3: Proof of identity and the DAT-002 criterion (TDD)

**Files:** `apps/astro_mobile/test/saved/open_saved_square_test.dart`.

- [ ] Round trip: change the Square screen (dates mode, anchor with offset +330, size 15, `stepHours` 6), save through the real save flow, change the screen to something else (numbers, size 9), open the saved row, and assert `squareStateProvider` has the saved mode, anchor (`==`, so instant and offset), size and `stepHours`; repeat for numbers and for date and time.
- [ ] Time zone: after saving, override `squareTimeZoneProvider` with a different zone (a different offset) and with the same zone after a DST shift; open the row; the anchor is equal to the saved one, and in dates mode the visible anchor field text and the centre cell's label are the saved date. In date and time mode the anchor instant and offset are equal and the labels follow the device zone (documented behaviour).
- [ ] Fresh screen: the Square screen mounted after Open shows the loaded size in the size control (Custom for a non-preset side), the mode control, and the anchor field text.
- [ ] Run `flutter test test/saved` and `test/navigation`.

## Task 4: Visual and device checks

- [ ] Preview: the Saved squares screen is unchanged visually; confirm Open's enabled state in dark and light, EN and HE, phone and desktop (the existing preview tool).
- [ ] Physical phone, the separate `com.zodiann.app.devicetest` build (never touching the installed app, `-d <device id>`): save two squares, change the Square screen, open each from Saved squares and confirm the screen matches; change the device time zone, open again. Record what could not be run.

## Task 5: Verification and documentation

- [ ] `flutter analyze` and `dart format --set-exit-if-changed` for `feature_square` and `astro_mobile`; the full `feature_square` suite; the `astro_mobile` suites for `saved`, `navigation`, `storage`, `l10n_test.dart`.
- [ ] Tick ZOD-DAT-005's criterion and ZOD-DAT-002's criterion 1 only with the Task 3 evidence. Update the task file status and Notes (highlight and spiral restore deferred; D1 route decision), `docs/development/TASKS.md`, the `AppRoute` doc comment, and `docs/PROGRESS.md` (current task, plan path, decisions, verification with commands, results and head commit, git state, next task).

## Execution mode

Sequential, native (`executing-plans`). Task 2 depends on Task 1's `load`; no independent parallel work.

## Risks

- A saved square from a future version could hold highlights or a spiral the screen cannot show; D2 documents that they are not applied until the state exists.
- Opening replaces the current Square screen with no confirmation; the screen's state is not saved elsewhere, so unsaved changes are lost (Open items).
- Date-and-time mode re-displays in the current zone after travel (by decision), so a visual diff across zones is expected there, not a bug.

## Open items

- Whether Open should confirm before replacing the current square when it differs from the last saved or opened one. The specification is silent; the plan does not add it. Needs the owner's decision.
