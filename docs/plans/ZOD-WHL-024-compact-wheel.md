# ZOD-WHL-024: Compact Wheel Drawing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The phone and tablet wheel draws the compact variant with the 16° display spread, verified against the designer's responsive screenshots.

**Architecture:** `WheelScreen` makes one width decision that selects both the proportion table and the spread separation. Every layer already reads `WheelProportions`, so no layer changes. The rest is test evidence.

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `feature_wheel`, root `package:test` with `package:image`.

**Spec:** `docs/development/zodiac-wheel/ZOD-WHL-024-build-the-compact-phone-tablet-wheel-drawing-variant.md`; `design-reference/zodiann/MASTER.md` §6 and §7.2; `DESIGN_DECISIONS.md` D6.

## Global Constraints

- Compact values are MASTER §7.2's compact column, already in `WheelProportions.compact`. Do not edit the table.
- Spread: `BodySpread.compactSeparation` (16°) on the compact wheel, `BodySpread.desktopSeparation` (11°) on desktop. The constants stay in `BodySpread`.
- Only displayed positions move; true positions, degree labels and dots stay (WH-4).
- The wheel never mirrors in Hebrew (L-6). No new user-visible strings, dependencies or providers.
- Call the SDK by path (`.fvm/flutter_sdk/bin/…`), not `fvm.bat`.

## Decisions

- **Start condition.** ZOD-WHL-001 to 004 and 006 to 009 are Done. ZOD-WHL-005 is In Progress only because its criterion 1 (phone) needs this task's 16° wiring, so it does not block the start; Task 4 closes it. This replaces, for ZOD-WHL-005 only, the earlier condition that ZOD-WHL-005 to 008 be Done first (`PROGRESS.md` Blockers; this task's Notes), which could not be met as written.
- **D1. 16° in compact mode** (design decision D6, product owner, 2026-12-08).
- **D2. The wheel is compact at 1100 px and narrower, desktop above** (product owner, 2026-12-08). This follows the kit (`innerWidth <= 1100`) and matches the positions table and crossings panel. It differs from MASTER §6, which lists 1100 as desktop, and replaces ZOD-WHL-001's "1100 and wider is desktop". `ZodiannBreakpoint` is not changed, so the readout and the aspect legend still treat 1100 as desktop; ZOD-WHL-025 gets a note.
- **D3. No size clamp.** The compact glyph is about 14.9 px on a 390 px phone and 12.0 px on a 320 px one (the desktop table would give 9.4 px at 390), so ZOD-WHL-001's optional clamp is not added. This is about glyphs only: at 390 / 320 px the compact body labels are about 10.5 / 8.4 px and the degree numbers about 7.7 / 6.2 px.
- **D4. Retrograde labels keep the kit's layout.** `29°℞` is about 43.5 units wide and neighbouring label points are about 39 units apart at 16°, so two adjacent two-digit retrograde labels near the top or bottom of the wheel can overlap by about 4.5 units (2.5 px on a 390 px phone). The kit does the same and no design shows another layout. Recorded as a known limit.
- **D5. Scope.** Out: screen layout and mounting (ZOD-WHL-025), any layer change, any change under `design-reference/`.

## Acceptance evidence (host only)

- **Criterion 1:** `WheelScreen` selects the compact table and 16° (Task 1); each layer matches the kit's compact render (the existing `*_compact.png` fidelity tests, markers at 16°); the designer's phone and tablet screenshots use that compact drawing (Task 3); a by-eye comparison of the rendered wheel (Task 3 Step 5).
- **Criterion 2:** Task 1 and Task 2 Step 2.

## What already exists (do not rebuild)

| Layer | Reads the compact table | Compact evidence |
|---|---|---|
| `SignRingLayer`, `DegreeScaleLayer` | yes | `sign_ring_fidelity_test.dart`, `degree_scale_fidelity_test.dart` (`*_compact.png`) |
| `BodyMarkersLayer` (with ℞) | yes | `body_markers_fidelity_test.dart` (spread at 16°) |
| `AspectChordsLayer`, `PointerLayer` | yes | `aspect_chords_fidelity_test.dart`, `pointer_fidelity_test.dart` |
| `InnerDiscLayer` | yes | `inner_disc_layer_test.dart`, and inside the marker references |

## Review Focus

1. A window resized across 1100 with the moment unchanged: the discs must re-spread (the layer cache keys only on the positions today). Task 1.
2. A window exactly 1100 wide: compact drawing and 16°. Task 1.
3. All bodies within a few degrees, including across 0° Aries: no compact discs overlap. Task 2.
4. A 320 px phone: glyphs stay legible. Task 2.
5. Hit testing and drag use the same table as the drawing after the boundary moves: `WheelDragSurface` and `WheelCanvas` receive one `proportions` value. Task 1.

---

### Task 1: One width decision for the table and the spread

**Files:**
- Modify: `packages/feature_wheel/lib/src/wheel_screen.dart` (class doc, `_refresh`, `build`, imports)
- Modify: `packages/feature_wheel/lib/src/canvas/body_spread.dart` (doc comment of `compactSeparation`)
- Test: `packages/feature_wheel/test/wheel_screen_test.dart`

**Interfaces:**
- Consumes: `ZodiannBreakpoints.desktop` (1100, `shared_ui`), `BodySpread`, `wheelMarkers(results, {required double separation})`.
- Produces: no public API change. `_refresh(Map<Body, EphemerisResult> results, double separation)` rebuilds the layers when either argument differs from the last call.

- [ ] **Step 1: Change the tests**
  - Rename the test at line 99 to `'above 1100 uses the desktop table, 1100 and narrower the compact'`: width 1101 expects `WheelProportions.desktop`, width 1100 expects `WheelProportions.compact` and `tester.widget<WheelDragSurface>(find.byType(WheelDragSurface)).proportions` equal to it.
  - Replace the three "spread at 11 degrees" cases (the `closePair` loop) with `(width, separation)` cases: `(1400.0, 11)`, `(1101.0, 11)`, `(1100.0, 16)`, `(800.0, 16)`, `(390.0, 16)`. Name: `'close bodies spread at $separation degrees at $width wide'`. Keep the true-longitude assertions (100 and 102). For 11: `gap >= 11` and `gap < 16`. For 16: `gap >= 16`. Update the `closePair` comment: at 16° the Sun also pushes Pluto.
  - Add `'resizing across 1100 re-spreads without a new moment'`: pump 1200 with `closePair`; set `tester.view.physicalSize` to `Size(800, 1000)`, pump, expect the Sun to Moon `gap >= 16`; set back to `Size(1200, 1000)`, pump, expect `gap < 16`.
- [ ] **Step 2: Run and see them fail**

  Run in `packages/feature_wheel`: `../../.fvm/flutter_sdk/bin/flutter test test/wheel_screen_test.dart`
  Expected: FAIL on the 1100, 800, 390 and resize cases (desktop table at 1100; gap about 11).
- [ ] **Step 3: Implement.** In `build`, compute `final compact = MediaQuery.sizeOf(context).width <= ZodiannBreakpoints.desktop;` before `_refresh`, and derive both `proportions` and `separation` from it. Store the last separation beside `_results`. Replace `ZodiannBreakpoint` with `ZodiannBreakpoints` in the import. Update the class doc (compact at 1100 and below), remove the "16 waits on D6" comment, and make `compactSeparation`'s doc say the compact wheel uses it (design decision D6).
- [ ] **Step 4: Run and see them pass**, then the whole package: `../../.fvm/flutter_sdk/bin/flutter test`. Expected: all pass, exit 0.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-024): draw the compact wheel with the 16 degree spread`

### Task 2: Overlap and legibility bounds

These pin behaviour that should already hold, so they are expected to pass at once. Each has a control that proves it can fail.

**Files:**
- Test: `packages/feature_wheel/test/canvas/body_spread_legibility_test.dart` (extend)
- Create: `packages/feature_wheel/test/canvas/compact_glyph_size_test.dart`

**Interfaces:**
- Consumes: `_discCentres` and `_closestPair` in the spread test (make `_discCentres` take a `List<double>` of longitudes in `Body` order); `WheelGeometry.fit(Size, WheelProportions)`.

- [ ] **Step 1: Cluster cases.** For `(desktop, 11)` and `(compact, 16)`, with all 11 bodies at 100.0, and with body `i` at `(358 + 0.4 * i) % 360`: `_closestPair >= 2 * bodyDiscRadius * 300`. Control: compact at 11 with all at 100.0 is `lessThan` the diameter.
- [ ] **Step 2: Glyph size.** The phone drawing box is the view width minus 34 (kit: 16 gutters and 1 px panel borders, no stage side padding). Assert `proportions.bodyGlyphSize * WheelGeometry.fit(Size(width - 34, 2000), proportions).radius`: compact at 390 `closeTo(14.9, 0.1)`; compact at 320 `closeTo(12.0, 0.1)`; control, desktop table at 390 `closeTo(9.4, 0.1)`.
- [ ] **Step 3: Run** in `packages/feature_wheel`: `../../.fvm/flutter_sdk/bin/flutter test test/canvas/body_spread_legibility_test.dart test/canvas/compact_glyph_size_test.dart`. Expected: PASS.
- [ ] **Step 4: Commit** `test(ZOD-WHL-024): pin the compact overlap and glyph size bounds`

### Task 3: The designer's screenshots use the compact drawing

**Files:**
- Modify: `test/support/wheel_png.dart` (add `final double bandInner;` to `Wheel`, in kit units)
- Create: `test/design/wheel_compact_png_test.dart`

**Interfaces:**
- Produces: `Wheel.bandInner` = the 0.5th percentile of the kept tint pixels' distance from the centre, divided by `unit`.

- [ ] **Step 1: Write the test.** For each of `responsive/mobile/zodiac-wheel_mobile_{en_dark,he_dark,he_light}.png` and `responsive/tablet/zodiac-wheel_tablet_{en_dark,he_light}.png`: `findWheel(image, dark).bandInner` is `closeTo(240, 2)` (measured 240.9 to 241.5). Controls, the desktop drawing: `screens/01-zodiac-wheel_desktop_en_dark.png` and `responsive/tablet/zodiac-wheel_tablet-landscape_he_dark.png` (1194 wide, so desktop) are `closeTo(250, 2)` (measured 251.2 to 251.3). Add a comment that these values are `WheelProportions.compact.signBandInner` and `desktop.signBandInner` times 300.
- [ ] **Step 2: Run** at the root: `.fvm/flutter_sdk/bin/dart test test/design/wheel_compact_png_test.dart`. Expected: compile FAIL (`bandInner` missing).
- [ ] **Step 3: Add `bandInner`** in `findWheel`.
- [ ] **Step 4: Run** at the root: `.fvm/flutter_sdk/bin/dart test test/design/`. Expected: PASS, including the ring and scale tests.
- [ ] **Step 5: Visual check (not committed).** With a temporary test, call `loadWheelGlyphFonts()` and `loadWheelBodyFonts()` (`test/support/load_wheel_fonts.dart`), then render `WheelScreen` with the kit's `BODIES` longitudes, speed −1 where `rx` is true and +1 otherwise (`kit.js` 169-181), the pointer set to 227.05 through `wheelStateProvider`, in a 356 px wide box at view 390 (dark) and a 494 px wide box at view 834 (light). Save the PNGs to the scratchpad and compare them with the mobile and tablet screenshots. It passes when the disc order, the Sun and Moon swap with crossed connectors, which labels carry ℞, the chord set and colours, and the pointer position all match; record any other difference. Delete the temporary test.
- [ ] **Step 6: Commit** `test(ZOD-WHL-024): check the responsive screenshots use the compact drawing`

### Task 4: Review, verification and records

- [ ] **Step 1:** One independent review of the whole branch (superpowers:requesting-code-review); fix important findings test-first.
- [ ] **Step 2:** Verify with `.fvm/flutter_sdk/bin` on `PATH`: `dart run melos run lint` and `dart run melos run test` (script names as in the root `pubspec.yaml`). Record exit codes, counts and the commit.
- [ ] **Step 3: Records.**
  - ZOD-WHL-024 task file and `TASKS.md`: Done (host); tick both criteria with evidence.
  - ZOD-WHL-005: criterion 1 now holds on the phone (Task 1 and Task 2), so tick it and set Done (host) if nothing else is open.
  - Record the start condition (Decisions) in the ZOD-WHL-024 task Notes.
  - Write D1 and D2 into the ZOD-WHL-024 and ZOD-WHL-005 task Notes; update the evidence text of ZOD-WHL-005 criteria 1 and 3 (no longer "unused" or "pending D6 approval"). Add a ZOD-WHL-001 task note that D2 replaces "1100 and wider is desktop" for the wheel drawing.
  - `docs/PROGRESS.md`: in the Tables convention replace "(WHL-024 decides)" with "the wheel, positions table and crossings are compact at 1100 and below"; correct the "What exists (WHL-005)" sentence about the separation.
  - Mark the earlier records as superseded: the "ZOD-WHL-005 to 008 must still be Done" sentence in `docs/PROGRESS.md` (ZOD-WHL-009 downstream start condition) and in the ZOD-WHL-024 task Notes; and, for the wheel drawing only, "D5 compact is not desktop (desktop from 1100)" in the ZOD-WHL-001 row of PROGRESS Technical Decisions.
  - Correct the "still pending approval" and "only after D6 is approved" wording in the ZOD-WHL-024 task Notes.
  - Set ZOD-WHL-005's `TASKS.md` row to Done with its task-file Status, and update its PROGRESS Completed Tasks entry and Hand-offs line (criterion 1 closed by ZOD-WHL-024; 16° wired). Remove D6 from PROGRESS's open design approvals.
  - `TASKS.md` D6 row: 16° approved. Add D2 to PROGRESS Technical Decisions, with D1.
  - ZOD-WHL-025 notes: check the compact wheel on a device (glyph, label and degree-number sizes of D3, spread, ℞ overlap of D4); at exactly 1100 the wheel is compact while `ZodiannBreakpoint` (readout, legend) says desktop, so the tablet layout there would put the desktop readout row in the 250 px column; ZOD-WHL-025 handles it.
  - `docs/PROGRESS.md`: Current Task, Completed Tasks, Verification, Git State, Next Recommended Task.
- [ ] **Step 4:** Commit `docs(ZOD-WHL-024): …`, push, open the PR, record its link.

**Execution:** native and sequential in this session; the tasks share files and evidence, so subagents are not justified.

**Not verified by this plan:** anything on a device. `WheelScreen` is not mounted in a layout until ZOD-WHL-025.

## Plan review

**Round 1 (2026-12-08): approve after corrections.** No Critical finding, nothing needing a product decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The start condition with ZOD-WHL-005 In Progress was not stated | Applied |
| I2 | Important | The records step left stale text in task files and PROGRESS | Applied |
| I3 | Important | Criterion 1 evidence not mapped; the visual check was underspecified | Applied |
| M1 | Minor | Bare SDK commands | Applied |
| M2 | Minor | Record literals would infer `int` widths | Applied |
| M3 | Minor | The `closePair` test comment becomes false | Applied |
| M4 | Minor | D3 covered glyphs only | Applied |
| M5 | Minor | The ZOD-WHL-025 note on 1100 could be specific | Applied |

**Round 2 (2026-12-08): approve after corrections.** Focused on the revision; the code, test and command changes held.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Earlier records that the plan replaces were left standing | Applied |
| I2 | Important | ZOD-WHL-005's status records would stay stale | Applied |
| M1 | Minor | Old D6 wording in the task Notes | Applied |
| M2 | Minor | PROGRESS lists D6 as an open design approval | Applied |

No open items.
