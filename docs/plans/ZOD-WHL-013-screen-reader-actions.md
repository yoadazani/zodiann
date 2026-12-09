# ZOD-WHL-013: Screen-reader accessibility actions for the wheel — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A TalkBack user can turn the wheel 1° and 10° in either direction through accessibility actions, and the wheel's semantics announce the position under the pointer (sign, degree, minute) (WH-10, NFR-X2).

**Architecture:** One `Semantics` node around the wheel's existing `Focus` in `WheelDragSurface`, built by a small private `ConsumerWidget` so only it rebuilds as the pointer moves. It carries a label ("Zodiac wheel, pointer position"), a value (the reading under the pointer), a hint (the drag mode's existing hint string) and four `customSemanticsActions` that call `WheelController.turnBy` (ZOD-WHL-012), so they follow the drag mode, clamp at 1900 to 2100 and pause playback in change-date mode exactly like the arrow keys. No painter, state or controller change.

**Tech Stack:** Flutter 3.50.0 (FVM pin), `Semantics.customSemanticsActions` / `CustomSemanticsAction`, Riverpod, `shared_ui` ARB strings (EN and HE).

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-013-implement-screen-reader-accessibility-actions-for-the-wheel.md`; specification WH-10, NFR-X2.

**Branch:** `task/ZOD-WHL-013-screen-reader-actions` (from `main` @ `bed7363`, which contains the merged ZOD-WHL-012, PR #109).

**Dependencies:** ZOD-WHL-012 is merged.

## Global Constraints

- Step sizes and meaning are those of the keys (WHL-012 D1): counter-clockwise = positive `turnBy`, clockwise = negative; 1° and 10° (the Shift size). The wheel never mirrors, so the same in Hebrew (L-6).
- All behavior stays in `WheelController.turnBy`; the actions add none (no second implementation of clamp or pause).
- One screen-state provider (ARCH-3; `test/architecture/wheel_single_provider_test.dart` unchanged). No new dependency.
- Strings go through the ARB files with a Hebrew value (L-8); see PROGRESS → Architecture Conventions → Localization for the generation steps. No literal user-visible text in Dart.
- The value is not a live region (hand-off from ZOD-WHL-009 and ZOD-WHL-018: it changes on every frame of a drag).
- No change to painter layers or fidelity fixtures. Keep each file's line endings.

## Decisions

- **D1:** **four custom actions**, not adjustable increase/decrease: "Turn 1 degree counter-clockwise", "Turn 10 degrees counter-clockwise", "Turn 1 degree clockwise", "Turn 10 degrees clockwise". Direction is explicit, equals the arrow keys and the drag, and avoids "increase" being ambiguous on a circular control and in change-date mode. No swipe up/down shortcut.
- **D2:** the spoken value is the **position only**: sign, degree and minute under the pointer. Nearby bodies and retrograde wording stay with the readout chips and the positions table, which already speak them. This **defers** the ZOD-WHL-006 hand-off (the ℞ on the canvas is not spoken; "the wheel's semantics need a retrograde wording per body") and the ZOD-WHL-018 one (announce the body under the pointer). Both stay open in the task notes for a later task or ZOD-NFR-006.
- **D3:** semantics sit on a `Semantics` wrapped **around** the existing `Focus` (key `wheel-focus` unchanged), so the one node is focusable, labelled and carries the actions; the `Focus` closes the "unlabelled focus stop" minor from WHL-012. Task 2 proves with `tester.getSemantics` that the label, value, hint, focusable flag and four actions land on one merged node and that the canvas adds no second node. If `Focus` produces its own node that does not merge, set `container: true` / `explicitChildNodes` accordingly; do not change the focus behavior.
- **D4:** label = new string `wheelSemanticsLabel` ("Zodiac wheel, pointer position"; worded apart from the existing `screenWheelTitle` "Zodiac wheel", so ZOD-WHL-025's screen does not hold two nodes with one label). Value = new string `wheelSemanticsValue(sign, degree, minute)`: EN "{sign}, degree {degree}, minute {minute}"; HE "{sign}, מעלה {degree}, דקה {minute}". Words and integers rather than "14°32′", which readers speak badly, and no plural forms (the words are labels, not counted nouns). Sign name from `ZodiannLocalizations.signName`; degree and minute from `ZodiacPosition.fromLongitude(pointerLongitude)`, the same source as `UnderPointerReadout`, so the two cannot disagree.
- **D5:** hint = the existing `wheelDragRotateHint` / `wheelDragChangeDateHint` chosen by `dragMode`, so a user learns what the actions do in the current mode (rotate, or move time one day per degree). No new string.
- **D6:** the four action labels are new strings `wheelActionCcw1`, `wheelActionCcw10`, `wheelActionCw1`, `wheelActionCw10`. Each `CustomSemanticsAction` is created in `_WheelSemantics.build` from the current locale's label (a localized label needs a `BuildContext`, so no top-level final); identity is by label, there are four distinct labels per locale, and nothing is cached across locales.
- **D7:** an action does what `turnBy` does and nothing else: in change-date mode it pauses playback and clamps. Actions are always offered (also when the wheel is not focused: a screen reader acts on the node it has accessibility focus on, which is independent of keyboard focus). They do not call `requestFocus`.
- **D8:** the value rebuilds the semantics on each pointer change (a drag frame). Cost is one small node update; a drag is not a screen-reader gesture. Not announced as a live region (constraint above).
- **D9 (device check):** whether TalkBack actually lists the four actions in its menu, speaks the value, and **produces speech after each action** is confirmed on the physical phone when ZOD-WHL-025 mounts the screen; `flutter_test` proves the semantics tree only. If an action is silent (in change-date mode the pointer reading does not change, only the date), a follow-up adds a one-off announcement. Same hand-off as WHL-012. The VoiceOver clause belongs to ZOD-IOS-011.

## Review Focus

- That the actions reach `turnBy` with the right sign and size in both modes and both languages (D1, D7).
- That one merged node carries label, value, hint, focusability and actions, with no duplicate node from the canvas or the ring (D3).
- That no behavior was copied out of `turnBy`.
- Strings: EN and HE present, generated files in step, no literal text.

## Execution

Default: sequential, in this session (`executing-plans`). No subagent split: two small tasks that touch the same file.

Commands use the pinned SDK by path (`$HOME/fvm/versions/3.50.0/bin/flutter`, `dart`), because the FVM launcher swallows exit codes; one package at a time.

### Task 1: Strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, the generated `zodiann_localizations*.dart`; test `packages/shared_ui/test/l10n/` (extend the existing screen-copy test).

- [ ] Add to the ARB pair, with `@` descriptions in EN: `wheelSemanticsLabel`, `wheelSemanticsValue` (placeholders `sign` String, `degree` int, `minute` int), `wheelActionCcw1`, `wheelActionCcw10`, `wheelActionCw1`, `wheelActionCw10`. Place them after `wheelDragChangeDateHint`.
- [ ] RED: extend `screen_copy_test.dart` to expect the six keys in EN and HE. Run `cd packages/shared_ui; $HOME/fvm/versions/3.50.0/bin/flutter test test/l10n/screen_copy_test.dart`. Expected: compile error, "The getter 'wheelSemanticsLabel' isn't defined for the type 'ZodiannLocalizations'" (and the five others).
- [ ] GREEN: run `$HOME/fvm/versions/3.50.0/bin/flutter gen-l10n` in `packages/shared_ui`, then the same test, then the whole package: all pass, exit 0; `l10n:check` green; the Hebrew key-parity guard covers the six keys.
- [ ] Commit `feat(ZOD-WHL-013): add the wheel's spoken label, value and action strings`.

### Task 2: Semantics and actions on the wheel surface

**Files:** modify `packages/feature_wheel/lib/src/wheel_drag_surface.dart` (wrap the `Focus` in a private `_WheelSemantics`); test `packages/feature_wheel/test/wheel_semantics_test.dart` (new; reuse `pumpDragWheel` and `containerOf` from `support/drag_harness.dart`, as `wheel_keyboard_surface_test.dart` does).

Tests (write first; each calls `final h = tester.ensureSemantics();` and disposes it at the end; the Hebrew test passes `locale: const Locale('he')` to `pumpDragWheel`). RED: `cd packages/feature_wheel; $HOME/fvm/versions/3.50.0/bin/flutter test test/wheel_semantics_test.dart`. Expected: assertion failures (empty label, no `customAction` flag, no actions), not compile errors. Then implement:

- [ ] Rotate mode, longitude 100.5: the wheel node's label is "Zodiac wheel, pointer position"; value is "Cancer, degree 10, minute 30" (100.5° is 10°30′ Cancer); hint is the rotate hint; `SemanticsAction.customAction` is present; flags include focusable.
- [ ] Change-date mode: the hint is the change-date hint; the value is unchanged.
- [ ] Hebrew: label, value (sign name from the Hebrew table), hint and all four action labels are the Hebrew strings, and the four are distinct.
- [ ] Four distinct action ids are present. Read `node.getSemanticsData().customSemanticsActionIds`, resolve each with `CustomSemanticsAction.getAction(id)` and match on `.label` (the l10n string for ccw1, ccw10, cw1, cw10), never by order, so a swapped pair fails. Perform each with `tester.semantics.performAction(finder, SemanticsAction.customAction, args: id)`. In rotate mode from 100.5: ccw1 gives 99.5, ccw10 gives 90.5, cw1 gives 101.5, cw10 gives 110.5; the value text updates after a pump.
- [ ] Change-date mode: ccw1 moves the moment +1 day, cw10 moves −10 days, playback is paused afterwards (start playing first), and at the 2100 limit ccw1 clamps (same fixtures as the keyboard tests).
- [ ] One node: the semantics tree under the wheel holds exactly one node with the label (no second node from the canvas), and the keyboard focus ring (shown) adds none; give the assertion a `reason:`.
- [ ] A running snap is cancelled by an action (as `turnBy` does).
- [ ] Mutation check afterwards: invert one action's sign, and drop the `turnBy` call; each makes a test fail.

Implement:

- [ ] `_WheelSemantics extends ConsumerWidget`: watches `pointerLongitude` and `dragMode` through `select`; builds `Semantics(label:, value:, hint:, customSemanticsActions: {...}, child: focus)`. Actions map `CustomSemanticsAction(label: l10n.wheelActionCcw1)` and so on to `() => controller.turnBy(±1 / ±10)`. The `CustomSemanticsAction` objects are created in `build` from the current locale's labels (they are `==` by label, so a rebuild is harmless); no top-level final and no cache across locales.
- [ ] Update the class doc comment (screen-reader actions, ZOD-WHL-013).
- [ ] GREEN: `flutter test` in `packages/feature_wheel`, exit 0; the existing keyboard, drag and screen tests unchanged and passing.
- [ ] Commit `feat(ZOD-WHL-013): add the wheel's label, value and turn actions for screen readers`.

### Task 3: Verify and document

- [ ] With the pinned SDK on `PATH` (`$HOME/fvm/versions/3.50.0/bin`), one package at a time: `flutter test` in `packages/feature_wheel`, `packages/shared_ui`, `apps/astro_mobile`; `dart test test/architecture` at the workspace root; `dart run melos run lint` (includes `l10n:check`, which must be green; supply the SDK path as in earlier tasks' notes, since `MELOS_SDK_PATH=auto` fails); `dart format` of the pinned SDK on the changed files. Record counts and exit codes.
- [ ] Task file: tick criteria 1 and 2 as host-verified with the device check outstanding (D9); write notes for ZOD-WHL-025 (mount the screen, device TalkBack check), ZOD-NFR-006 and ZOD-IOS-011, and keep the two deferred hand-offs (D2) in the notes. Criterion 2 note: the reading is the node's spoken value, read together with the label. Tell ZOD-NFR-006 the drag-mode hint is spoken twice when traversing the screen (the bar and the wheel) and may be pruned if noisy, and tell ZOD-WHL-025 about the label wording (M2) and the D9 speech check. `docs/development/TASKS.md` and `docs/PROGRESS.md` (current task, verification, git state), after verification only.
- [ ] Independent whole-branch review (fresh reviewer), resolve Important findings test-first, then commit, push and open the PR per Section 8.

## Risks

- `Focus` may add its own semantics node that does not merge with the wrapper's: covered by the one-node test and D3.
- `CustomSemanticsAction` identity: two actions with the same label collide; the four labels differ in both languages (a test asserts four distinct actions).
- TalkBack behavior cannot be proved off-device (D9).

## Plan review

### Round 1 (comprehensive; plan at `b25d43e`)

No Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | D6 (top-level final action objects) contradicted the implement step; tests could not reach the actions | Applied: actions built in `build`; tests resolve actions by id and label |
| I2 | Important | No runnable RED/GREEN commands, no semantics handle | Applied: commands, expected failures, `ensureSemantics` |
| M1 | Minor | Criterion 2 says "label"; plan uses label plus value | Applied: noted in the task-file step |
| M2 | Minor | Label equals `screenWheelTitle` | Applied: "Zodiac wheel, pointer position" (D4) |
| M3 | Minor | Lint and test commands unspecific | Applied (Task 3) |
| M4 | Minor | Hint spoken twice with the mode bar | Applied: hand-off to ZOD-NFR-006 |
| M5 | Minor | Hebrew action labels and distinctness untested | Applied |
| N1 | Needs user decision | No spoken feedback after an action | Resolved: no announcement now; speech is a device check (D9) |

**Open items:** none; TalkBack speech is a device check (D9).

### Round 2 (focused; revision `b25d43e..e4a6d5e`)

No Critical or Important finding. M6 (stale label in the architecture summary), M7 (contradictory wording on when the action objects are created) and M8 (approval wording in the plan) applied.
