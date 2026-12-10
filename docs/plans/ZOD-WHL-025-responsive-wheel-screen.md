# ZOD-WHL-025: Responsive Wheel-Screen Layout Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The `/wheel` route shows the real zodiac wheel screen: wheel panel, readout, Time, Positions and Degree crossings, arranged per breakpoint (desktop, tablet, phone), with no horizontal page scroll.

**Architecture:** `feature_wheel` gets one new assembled screen, `WheelScreen`. The current `WheelScreen` (the wheel drawing on the screen's one provider) is renamed `WheelDrawing`, unchanged in behaviour, so the tests that host it keep working through a mechanical rename (the files are listed in D1). The screen computes nothing new: it mounts the finished parts over the existing providers, passes the positions table and readout the one positions map, and arranges them in one non-lazy vertical scroll view. The layout class comes from `ZodiannBreakpoint.forWidth` (the same decision the readout and legend already use). The app's router builds `WheelScreen` for `AppRoute.wheel`.

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `feature_wheel`, `shared_ui`, `apps/astro_mobile`, root `package:test` for the layout measurements.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-025-implement-responsive-wheel-screen-layout-desktop-tablet-phone.md`; `design-reference/zodiann/MASTER.md` §6, §7.1, §7.3; screens `screens/01-zodiac-wheel_desktop_*`, `responsive/tablet/zodiac-wheel_tablet*`, `responsive/mobile/zodiac-wheel_mobile_*`.

## Global Constraints

- Follow MASTER §7.1: desktop grid `1fr | 470` (wheel panel at the start side; Time and Positions stacked at the end side; Degree crossings full width below); tablet (700 to 1099) wheel panel full width with a 250 px readout column beside the wheel, Time full width, then Positions and Degree crossings side by side; phone (below 700) one column: wheel, readout and legend, Time, Positions, Degree crossings.
- Content max width 1440, centred; gutter and panel gap from `ZodiannLayout` (phone 16/16, else 24/20).
- The wheel drawing never mirrors in Hebrew (L-6); the panels' start and end follow the text direction, so the wheel panel is on the right in Hebrew. Use logical `EdgeInsetsDirectional`/`AlignmentDirectional` only.
- One non-lazy vertical scroll view (`SingleChildScrollView`), no sideways scroll view between the page and the wheel (WHL-022 note). Keep the top `MediaQuery` padding from the shell: the page's top padding is that value plus the gutter.
- The panels are mounted under the screen's own `MediaQuery` (the positions table and the crossings panel read the width from it). No `IntrinsicHeight`/`IntrinsicWidth` anywhere above the readout, the table or the wheel.
- The screen reads no provider before it is first shown beyond what the parts already read (WHL-023).
- Each stateful part keeps its state across a layout change (window resize, rotation): `WheelDrawing`, `WheelTimeField`, `WheelStepControl`, `WheelTransportRow`, `WheelPositionsTable`, `WheelCrossingsPanel`, and the wheel panel (as `wheelKey`) each get a `GlobalKey` created once in the screen's `State`, and each is used exactly once per frame in every layout branch. A key on an outer panel alone does not keep state when the inner structure changes (R1-I2).
- The screen's `build` watches only `wheelStateProvider.select((s) => s.moment)` and `wheelEphemerisProvider`; `WheelDrawing` keeps its own full-state watch. A pointer move rebuilds the screen zero times (R1-I5).
- Kit metrics (`_source/wheel.html`): wheel stage padding `s5 s6 s3` (desktop), `s5` (tablet), `s3 0 s2` (phone, so the drawing is the full panel width); the drawing is capped at 680 px and centred in the stage; readout padding `s5 s6 s6`; phone page padding `s3 s4 s6` (24 at the bottom). State the value used for the page's bottom padding in the code and the test (R1-I3). Content box: 1440 including the gutters; tested at 1920 (R1-M1).
- No new dependency, no new provider. New strings only for the three panel heads that have none (Task 1).
- No change under `design-reference/`. Out of scope: the crossings Export button's behaviour (ZOD-XLS-013), the Hebrew wording of anything the kit already has, any change to a part's own internals except where Task 5 names one.
- Call the SDK by path (`.fvm/flutter_sdk/bin/…`), not `fvm.bat`; one package's tests at a time (low memory).

## Decisions

- **D1. Name (decided).** The assembled screen takes the name `WheelScreen` because the router and the task name it; the existing class becomes `WheelDrawing` (public, exported, same file moved to `wheel_drawing.dart`). Files that mention `WheelScreen` today: `test/wheel_screen_test.dart` (renamed to `wheel_drawing_test.dart`), `test/wheel_initial_screen_test.dart`, `test/time/wheel_playback_screen_test.dart`, `test/support/drag_harness.dart`, `test/support/step_harness.dart`, `test/fixtures/aspect_chords/README.md`, `lib/src/table/wheel_positions_table.dart` (doc comment). These switch to `WheelDrawing`. The rename keeps the public name honest at the cost of one mechanical diff; the alternative (a new name for the assembled screen) is not taken.
- **D2. Which width rule (decided: MASTER §6).** The layout uses `ZodiannBreakpoint.forWidth` (desktop from 1100 inclusive). The wheel drawing keeps its own rule from ZOD-WHL-024 (compact at 1100 and narrower). At exactly 1100 the page is therefore the desktop layout with the compact drawing in a roughly 562 px wide wheel panel. The kit's own CSS differs: its tablet rule is `max-width: 1100px` and its phone rule `max-width: 700px`, so in the kit 1100 and 700 are tablet and phone, while MASTER §6 and `ZodiannBreakpoint` say desktop from 1100 and phone below 700. Decision: keep MASTER §6 and `ZodiannBreakpoint` (outranks the kit CSS; every existing part already follows it; no part changes) and check kit fidelity at 1101, 1180, 699 and 701, not at the boundaries, recording the deliberate deviation. Not chosen: following the kit CSS with a page-local rule, which would also need `WheelReadoutPanel` to change. That settles the ZOD-WHL-024 hand-off ("at exactly 1100 handle it"): the readout row never lands in the 250 px column, because the 250 column only exists below 1100. Task 3 tests 1100 and 1099.
- **D3. Row heights on desktop.** The wheel panel and the end column align at the start and take their own heights (the kit's panels end at different heights: the wheel panel is taller). No stretch, so no `IntrinsicHeight`.
- **D4. Panel heads.** Time: title "Time". Positions: title "Positions", meta "11 bodies" (plural of the body count; mind Hebrew's plural categories). Wheel panel: `WheelDragModeBar` renders its own head (see the parts table), no second head. The kit has the text in both languages (`kit.js` ~96 to 99: 'זמן', 'מיקומים', '11 גופים'); take it from there.
- **D5. Router wiring.** `appRouterProvider` passes a `screenBuilder` that returns `WheelScreen` for `AppRoute.wheel` and the existing stub for the others. Tests that override `appRouterProvider` are unaffected, but four that pump `ZodiannApp` without an override are not: `app_shell_test.dart`, `l10n_test.dart`, `localization/first_launch_test.dart`, `theme_switch_test.dart` (`/wheel` is the initial route, and the unbound `wheelEphemerisProvider` throws `StateError: No EphemerisPort is bound for the wheel`). Task 8 gives them a stub `screenBuilder` through an `appRouterProvider` override (or the wheel's fake bindings if a test needs the real screen). A new app-level test proves `/wheel` shows the screen.
- **D6. Verification scope.** Host tests close the layout criteria's structure (order, column counts, proportions, no horizontal scroll). "Matches the screenshot" is closed by measured geometry against the kit and by a by-eye comparison of renders next to the screenshots. The device checks the earlier tasks handed to this one are listed in Task 7; they need the owner's approval to install, and no installed app is overwritten or removed (memory rule).
- **D7. Subagents.** Sequential, native (`executing-plans`). Tasks 3 to 5 touch the same file and depend on each other, so nothing here is independent.

## Existing parts to mount (do not rebuild)

| Part | Mount | Note |
|---|---|---|
| `WheelDragModeBar` | first child of the wheel panel's body column | it is a widget that *returns* a `ZodiannPanelHead` (not one itself, so it cannot be `ZodiannPanel.head`, which is typed `ZodiannPanelHead?`); it draws its own head and rule, so the panel has `bodyPadding: EdgeInsets.zero` and no `head` (R1-C1) |
| `WheelDrawing` (old `WheelScreen`) | wheel panel body | needs a bounded width; owns the drag surface and the failed-positions line |
| `WheelReadoutPanel(longitudes:)` | below the wheel (desktop, phone) or in a 250 column beside it (tablet) | padding 20/24/24 (16 phone) and the `line-soft` rule belong to the screen |
| `WheelTimeField`, `WheelStepControl`, `WheelTransportRow` | Time panel body | the step control's 44 px slot already adds 2 px above and below: take them out of the gap; at tablet width the step control sits beside the field |
| `WheelPositionsTable(results:)` | own `ZodiannPanel`, `Clip.antiAlias`, `bodyPadding: EdgeInsets.zero` | same `Map<Body, EphemerisResult>` the drawing uses |
| `WheelCrossingsPanel(wheelKey:)` | whole crossings panel | bounded width; stable key |

The one positions map: `WheelScreen` resolves it once per build through `WheelPositionsCache` and hands it to the drawing, the table and (as longitudes, `wheelLongitudes`) the readout. To avoid computing twice, `WheelDrawing` gains an optional `results` parameter (Task 2); without it, it resolves its own (so the old tests are unchanged).

## Review Focus

1. Resize or rotate across 700 and 1100 with a crossing result list, a half-typed date and playback running: no state loss, no duplicate query, no remount.
2. 1100 and 1099 exactly (D2); 699 and 700.
3. A drag that starts on the wheel in the scrolling phone page turns the wheel and does not scroll; a drag from beside the disc scrolls.
4. Hebrew: panel sides swap, the wheel does not mirror.
5. Text scale 2.0 at 320 px: no horizontal scroll, no overflow exception (the dates may clip: WHL-020 note; record the finding).
6. The page's top padding under the shell's top bar, and the crossings row tap scrolling to the wheel (WHL-022).

---

### Task 0: Reconcile the records (docs only, first commit)

**Files:** `docs/development/TASKS.md`.

- [ ] ZOD-WHL-014 reads "Not Started" in `TASKS.md` (line 166) while its task file and PROGRESS record it implemented and In Progress for its device check; ZOD-WHL-018 already reads "In Progress". Change only the WHL-014 row, and say so in the commit. Do not change any task file's criteria.
- [ ] Commit `docs(ZOD-WHL-025): reconcile the WHL-014 and WHL-018 statuses`.

### Task 1: Panel head strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` (keep the Hebrew file's line endings: diff against `main` must show only the new lines, see the WHL-013 review), generated l10n output as the repo does it, a string test in `packages/shared_ui/test`.

- [ ] Read the kit's wheel page text for the three heads (search `design-reference/zodiann/` for "11 bodies"), EN and HE.
- [ ] Write the failing test: `wheelTimeTitle`, `wheelPositionsTitle`, `wheelPositionsCount(count)` exist in EN and HE with the kit's text (plural form in both). Run: from `packages/shared_ui`, `<sdk>/flutter test test/<l10n test file>`. Expected RED: `The getter 'wheelTimeTitle' isn't defined`.
- [ ] Add the strings with `@` descriptions as the neighbours have; regenerate (`flutter gen-l10n` in `packages/shared_ui`, per its `l10n.yaml`); run the test green; `dart run melos run lint` for the l10n check.
- [ ] Commit `feat(ZOD-WHL-025): add the Time and Positions panel head strings`.

### Task 2: Extract `WheelDrawing`; share one positions map

**Files:** `lib/src/wheel_drawing.dart` (moved from `wheel_screen.dart`), `lib/feature_wheel.dart`, the harnesses and tests that host the drawing, `lib/src/table/wheel_positions_table.dart` (doc comment mention only).

- [ ] Move the class and `_PositionsUnavailable` to `wheel_drawing.dart` as `WheelDrawing`; add `results` (optional `Map<Body, EphemerisResult>?`) used instead of the cache when given.
- [ ] Rename in the files listed under D1; run `flutter test` from `packages/feature_wheel`: same pass count as before (871 passed, 7 skipped at `139b1c0`); the renamed `wheel_drawing_test.dart` keeps its tests. This is the refactor step: it must be green before the screen exists.
- [ ] Failing test first for the new parameter (Expected RED: `No named parameter with the name 'results'`; run `flutter test test/wheel_drawing_test.dart` from `packages/feature_wheel`): a drawing given `results` does not call the port (a counting fake port), and draws the same markers.
- [ ] Commit `refactor(ZOD-WHL-025): split the wheel drawing from the screen`.

### Task 3: The phone layout (single column) and the page shell

**Files:** `lib/src/wheel_screen.dart` (new assembled screen), `lib/src/layout/wheel_panels.dart` (the wheel panel, Time panel, Positions panel builders), test `test/wheel_screen_layout_test.dart`, harness `test/support/screen_harness.dart`.

- [ ] Harness: pumps `WheelScreen` under the theme, localizations, a fake ephemeris port and a fixed clock at a given logical size, text scale and text direction, under a `MediaQuery` with a 56 px top padding (as the shell supplies).
- [ ] Failing tests (run `flutter test test/wheel_screen_layout_test.dart`; Expected RED: a compile error, `WheelScreen` is not defined (Task 2 renamed the old class); regions are found by `find.byType` of `WheelReadoutPanel`, `WheelPositionsTable`, `WheelCrossingsPanel`) at 390 and 320 wide: the five regions appear in the order wheel, readout (and legend), Time, Positions, crossings, top to bottom, each full width minus the 16 gutters; a chip appears for the Sun (WHL-009 note); the positions table's rows appear and the selected row follows the pointer (WHL-018 note); no horizontal `Scrollable` and no overflow exception; the drawing is the full panel width (zero stage padding on phone); the drag bar's rule and the panel border are 1 px, not doubled; a pointer move rebuilds the screen zero times (a build-counting wrapper); a resize 390 → 699 → 390 keeps a typed date (this passes trivially while only the phone branch exists; re-run it after Tasks 4 and 5, where it starts to exercise reparenting).
- [ ] Implement: `SingleChildScrollView` → `Center` → `ConstrainedBox(maxWidth 1440)` → column with the panel gap; page padding `gutter` plus the top padding; `GlobalKey` per panel in `State`; the wheel panel is `ZodiannPanel(bodyPadding: EdgeInsets.zero, child: Column[WheelDragModeBar(), stage (kit padding, drawing capped at 680 and centred), line-soft rule, readout (kit padding)])`. The Time panel is `ZodiannPanel(head: title "Time")` with the field row (field and Now), the step control, the transport row, spacing as the kit (the step control's 44 px slot: subtract its 2 px margins from the gap).
- [ ] Green (Expected: all Task 3 tests pass; `flutter test` from `packages/feature_wheel` still 871 passed plus the new ones); commit `feat(ZOD-WHL-025): add the wheel screen with the phone layout`.

### Task 4: Tablet layout

**Files:** same two files, same test file.

- [ ] Failing tests at 700, 834 and 1099: the wheel panel is full width with the readout in a 250 px column at its end side (a left rule in LTR: logical), the wheel drawing fills the rest (the readout is found by `find.byType(WheelReadoutPanel)` inside a 250 px box; Task 5's 470 column likewise by a keyed box); the drawing is capped at 680 and centred in its stage at 1099 and 1050 (the cap checks at 1440 and 1920 belong to Task 5); Time full width with the step control beside the field; Positions and Degree crossings side by side with equal widths and the crossings panel at a bounded width; the page has no horizontal scroll; at 700 the drawing is not narrower than its minimum (record the number).
- [ ] Run `flutter test test/wheel_screen_layout_test.dart` from `packages/feature_wheel`. Expected RED: at 700, 834 and 1099 the screen is still the single phone column (the readout is not in a 250 px box; Positions and crossings are not side by side). Also re-run the Task 3 resize test (390 → 834 → 390), now across a real layout change.
- [ ] Implement with `ZodiannBreakpoint.forWidth`. The readout column holds `WheelReadoutPanel`, whose legend sits below the readout at tablet (it decides itself).
- [ ] Green (Expected: Tasks 3 and 4 tests pass); commit `feat(ZOD-WHL-025): add the tablet layout`.

### Task 5: Desktop layout

**Files:** same.

- [ ] Failing tests at 1100, 1101, 1180, 1440 and 1920: the end column is exactly 470 wide, the wheel panel takes the rest (at 1100: 1100 − 48 − 20 − 470 = 562), Time above Positions in the end column with the panel gap between, Degree crossings full width below both, content centred and at most 1440 wide; the readout row has the legend beside the readout; the drawing is compact at 1100 and desktop above (D2), and the compact drawing at 1100 does not overflow its panel.
- [ ] Add the 680 cap and centring checks at 1440 and 1920. Run the same test file. Expected RED: no 470 end column is found; at 1101 and 1180 the layout is still the tablet one.
- [ ] Implement as a `Row` (`crossAxisAlignment: start`, D3) over `Expanded` and a 470 `SizedBox`.
- [ ] Green (Expected: Tasks 3 to 5 tests pass, including the resize test across 1440); commit `feat(ZOD-WHL-025): add the desktop layout`.

### Task 6: State survival, Hebrew, text scale, scrolling

**Files:** `test/wheel_screen_layout_test.dart` (more cases), `test/wheel_screen_gestures_test.dart`.

- [ ] Write these tests (run `flutter test test/wheel_screen_layout_test.dart test/wheel_screen_gestures_test.dart` from `packages/feature_wheel`). Expected: most are already green, because Tasks 3 to 5 built the layouts; a test that fails shows a real defect, which is fixed in the screen. To show the state test can fail, also run it once with one `GlobalKey` deliberately removed (a mutation check) and see it fail, then restore the key:
  - Resize 390 → 834 → 1440 → 390 with a typed, unsubmitted date, a crossing query result and playback running: the text, the result list and the playing state survive; the crossings query ran once.
  - Hebrew at the three widths: the wheel panel is at the right (start) on desktop, the drawing's painter is under an LTR `Directionality`, nothing mirrors in the drawing.
  - Text scale 2.0 at 320: no overflow exception, no horizontal scroll. Record any clipped date field in the plan (WHL-020 note) instead of fixing it in this task unless it is a one-line layout fix in the screen.
  - Drag: a drag started on the disc in the scrolling phone page turns the wheel and the page offset does not change; a vertical drag that starts in the stage's top padding (outside the drag surface's hit area, asserted by offset) scrolls the page.
  - A crossing row tap scrolls the page to the wheel panel and sets the time (WHL-022), under the top bar padding.
- [ ] Fix what fails, minimally, in the screen only. If a failure points into a part (for example the positions table's width), stop and report it before changing the part.
- [ ] Commit `test(ZOD-WHL-025): cover state survival, Hebrew, large text and gestures`.

### Task 7: Fidelity to the kit

**Files:** `test/wheel_screen_fidelity_test.dart`, fixtures under `test/fixtures/wheel_screen/` (measurements only; no copy of the kit's images).

- [ ] Measure the kit's panel rectangles at 1440, 1180, 1101, 1000, 834, 701, 699 and 390 (off the boundaries, D2) with the method the earlier fixtures used (see `test/fixtures/aspect_legend/` and its README or generator). If the kit cannot be rendered here, take the rectangles from the supplied screenshots and say so in the fixture header.
- [ ] Failing test in `test/wheel_screen_fidelity_test.dart` (run `flutter test test/wheel_screen_fidelity_test.dart` from `packages/feature_wheel`; Expected RED before the fixtures exist: the fixture files are missing, then, once they are in, any panel more than 4 px off its measurement): each panel's rectangle in the Flutter layout is within 4 px of the measurement (as ZOD-WHL-018's edges).
- [ ] Render the screen at the three breakpoints and look at it beside the screenshots (by eye, as in WHL-024); record the result and any difference in PROGRESS.
- [ ] Commit `test(ZOD-WHL-025): check the layout against the kit's measurements`.

### Task 8: Mount it in the app

**Files:** `apps/astro_mobile/lib/src/navigation/app_router.dart`, `apps/astro_mobile/test/navigation/wheel_route_test.dart`.

- [ ] Write `test/navigation/wheel_route_test.dart` (it binds a fake `EphemerisPort`, the crossing search and the zone-name provider) and run `flutter test test/navigation/wheel_route_test.dart` from `apps/astro_mobile`. Expected RED: the stub is shown at `/wheel` and no `WheelScreen` is found. The test checks that the real `appRouterProvider` shows `WheelScreen` at `/wheel` and the stub on the other routes; leaving to `/square` pauses playback (the existing guard; do not change it); the shell's top bar sits over the page and the first panel starts below it.
- [ ] Implement D5 (`appRouterProvider` calls `buildAppRouter(screenBuilder: …)`; existing overrides that call `buildAppRouter(...)` without a `screenBuilder` keep the stub). Run the full `apps/astro_mobile` suite. Expected: the four `ZodiannApp` tests named in D5 now fail with `StateError: No EphemerisPort is bound for the wheel`.
- [ ] Fix those four with an `appRouterProvider` override that builds `buildAppRouter()` with no `screenBuilder` (the stub). Run the full suite again. Expected: green, and the router tests that override the provider are unchanged.
- [ ] Commit `feat(ZOD-WHL-025): route the wheel screen`.

### Task 9: Review, verification, records

- [ ] `requesting-code-review`: one independent review of the whole branch by a fresh reviewer; address Critical and Important findings test-first.
- [ ] `verification-before-completion`, one command at a time with the pinned SDK on `PATH` (each expected exit 0 with no failed test: the counts are recorded, compared with `139b1c0`: shared_ui 1041, feature_wheel 871 plus the new tests, astro_mobile 382 plus the new tests, architecture 335): `flutter test` in `packages/shared_ui`, `packages/feature_wheel`, `apps/astro_mobile`; `dart test test/architecture`; `dart run melos run lint`; `dart format` on changed files. Record exit codes, counts and the head commit.
- [ ] Mutation checks: break the 470 width, the 250 column and the panel order; each must fail a test.
- [ ] Update the task file's status and criteria (tick only what the host tests prove, state what waits for a device), `TASKS.md`, `docs/PROGRESS.md` (plan path, decisions, verification, Git State), the Notes of `ZOD-NFR-012`, `ZOD-L10-004` and `ZOD-DAT-007` if this changes what they assume. Keep approval history out of the docs (memory rule).
- [ ] Push the branch and open the PR (Section 8 of the workflow); add the PR link as a follow-up commit. Public repo: no device ids in anything pushed; scan before push.

### Device checks (separate step, owner approval needed; physical phone only, no emulator, no overwrite or removal of the installed app)

Handed to this task by earlier notes: drag on the wheel in the scrolling page versus beside it (WHL-010); keyboard on a Bluetooth keyboard (WHL-012); TalkBack lists the four actions and each speaks, and a silent change-date action may need an announcement (WHL-013); 110 ms playback keeps up, leaving the screen and backgrounding pause it, the play button's look (WHL-017); the step control and transport row (WHL-015, 016); the compact wheel's glyph, label and degree sizes, the 16° spread, ℞ overlap (WHL-024); body markers, ℞, chords (WHL-004, 006, 007); legend and readout (WHL-008, 009); table match to the phone screenshot, row tap, reduced motion (WHL-018, 019); filter menus, keyboard, date picker, both languages, the 320 px large-text date fields (WHL-020); real background search with the Swiss files, drag smooth during a long query, list scrolling in the page, a real retrograde triple crossing (WHL-021); the tap, the scroll under the top bar, whether the table reads the crossed degree (WHL-022); the initial state (WHL-023). Install only as a separate test application id and ask first.

## Plan review

Reviewed twice by the plan-reviewer before this version. Settled decisions are D1 to D7 above; no open items remain.

## Risks

- **Assembly mismatch with a part's width assumptions** (table, crossings panel, readout): caught by Tasks 3 to 7; a needed change inside a part is reported, not made silently.
- **GlobalKey reparenting across layouts** can throw if a key appears twice in one frame: Task 6's resize test covers it.
- **Playback at 110 ms**: the screen watches only the moment and the port (Global Constraints); the per-tick cost is a device check.

## Open items

None from the plan itself. Kit fidelity is checked off the boundaries (D2); the 1100 and 700 deviation from the kit CSS is recorded in PROGRESS.
