# ZOD-SQR-020: Responsive Square Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default for this project) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Assemble the existing Square parts into the screen shown at `/square`, arranged for phone, tablet and desktop widths.

**Architecture:** A new `SquareScreen` in `feature_square` owns one `SquareTodayHost`, one `SquareScrollerController` and one non-lazy vertical scroll view. Below the controls panel it places the square panel and the cell details: a 360 px sticky end column from 1100 px, otherwise above the square. The details parts gain a layout parameter for the tablet strip and the phone arrangement.

**Tech Stack:** Flutter, Riverpod, `shared_ui` tokens and widgets. No new third-party dependency.

**Spec:** `docs/development/gann-square/ZOD-SQR-020-implement-responsive-square-screen-layout-desktop-tablet-portrait.md`; `assets/zodiann-specification.md` (SQ-16, SQ-20, SQ-21, NFR-C2); `design-reference/zodiann/MASTER.md` §6, §8; `design-reference/zodiann/_source/square.html` (the `<style>` block is the source of the paddings below).

## Global Constraints

- Breakpoints come from `ZodiannBreakpoint.forWidth(view width)`: phone `< 700`, tablet `700–1099`, desktop `≥ 1100`. Width decides, not orientation. The kit's `max-width` queries include 1100 and 700; follow the app's convention (1100 is desktop, 700 is tablet).
- Gutter and panel gap: 16 / 16 on a phone, 24 / 20 otherwise (`ZodiannLayout`). Content at most 1440 wide.
- Desktop: grid `1fr | 360`, square on the start side, details sticky at 20 px below the top bar (kit `top: 84px`).
- Tablet portrait (D14): details strip above the square, number column 240, rows in two pairs.
- Phone: details above the square in one column.
- The page never scrolls horizontally (NFR-C2). The square is always left to right (SQ-21).
- No layout number outside `shared_ui`'s token files; no text literal; no new l10n string; `feature_square` declares no new provider.

## Product-owner decisions (2026-12-13)

- **P1:** D14 applies as written.
- **P2:** on desktop the 360 px column is always reserved; with no cell selected it is blank. The square does not resize on the first tap.
- **P3:** after a return to the app, date-and-time cell labels, the details date and the anchor field are rebuilt, so a device time-zone change shows in both (NFR-A3).
- **P4:** "matches the screenshot" is judged without the legend, which ZOD-SQR-018 adds later.

## Technical decisions

- **T1 Sticky column:** a custom two-child render object, `SquareStickyRow`. A `Stack` or a `Row` cannot do it: a 3×3 square is shorter than the details, so the row's height must be the taller child's. It offsets the side child at paint time from the page's `ScrollPosition`, so it does not lag a frame. When the side child is taller than the viewport less the top and bottom insets, it does not stick (otherwise its bottom could never be reached).
- **T2 Details layouts:** one `SquareCellDetailsLayout { column, strip, compact }` parameter on the existing widgets, not three copies.
- **T3 Strip pairs** are two equal halves with 24 after each value. The kit's `auto` label columns are content-sized; equal halves keep labels aligned without intrinsic measurement (`SquareCellRows` uses `LayoutBuilder`).
- **T4 Resume signal (P3):** `SquareTodayHost` already owns the screen's lifecycle listener, so it also counts returns: `SquareTodayHost.resumesOf`. A revision number in the label cache key forces the relayout, because `DeviceTimeZone` instances compare equal.
- **T5 Out of scope:** the legend (ZOD-SQR-018), Save (ZOD-DAT-002) and Export (ZOD-XLS-010) top-bar actions, which stay disabled, and keyboard selection (ZOD-SQR-011).

## Review Focus

1. A small square (3×3) on desktop: the details are taller than the square panel; nothing is clipped and every row can be tapped and read (Task 2).
2. Rotating a tablet or resizing across 700 / 1100: the selection, a half-typed anchor, the "Show up to today" message and the sideways scroll survive (Task 3).
3. Size 61 at every width, double text size, Hebrew: no overflow and no horizontal page scroll (Task 3).
4. A short desktop-width view (a large phone or small tablet on its side, ≥ 1100 wide): the details are not stuck with their bottom out of reach (Task 2).
5. Leaving `/square` and coming back: the screen state is kept and no timer is left running (Task 5).
6. The device time zone changes while the app is in the background: field, cells and details agree (Task 4).

## File structure

| File | Responsibility |
|---|---|
| `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (modify) | Three tokens |
| `packages/feature_square/lib/src/details/square_cell_details_parts.dart`, `square_cell_details.dart` (modify) | The three details layouts |
| `packages/feature_square/lib/src/today/square_today_host.dart`, `board/square_board.dart`, `canvas/square_canvas.dart`, `canvas/square_label_cache.dart`, `controls/square_anchor_field.dart` (modify) | The resume signal and the relayout it causes |
| `packages/feature_square/lib/src/layout/square_sticky_row.dart` (create) | Main column plus sticky end column |
| `packages/feature_square/lib/src/square_screen.dart` (create) | The screen: scroll view and breakpoint arrangement |
| `packages/feature_square/lib/feature_square.dart` (modify) | Export `SquareScreen` |
| `apps/astro_mobile/pubspec.yaml`, `lib/src/navigation/app_router.dart` (modify) | Mount the screen at `/square` |

Call the pinned SDK by path (on this machine `fvm.bat` has returned exit 0 for a failed command): `"$HOME/fvm/versions/3.50.0/bin/flutter"` and `.../bin/dart`, with that folder on `PATH` for nested Melos calls. Below, `flutter` and `dart` mean those binaries. Run tests one package at a time, from the package directory.

---

### Task 1: Tokens and the three details layouts

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart`, `test/theme/dimensions_test.dart`
- Modify: `packages/feature_square/lib/src/details/square_cell_details_parts.dart`, `square_cell_details.dart`
- Test: `packages/feature_square/test/details/square_cell_details_layout_test.dart` (create)

**Interfaces:**
- Produces: `ZodiannSize.squareDetailsColumn = 360.0`, `squareDetailsHeadColumn = 240.0`, `squareDetailsNumberPhone = 38.0`.
- Produces: `enum SquareCellDetailsLayout { column, strip, compact }` in the parts file; `const SquareCellDetails({Key? key, SquareCellDetailsLayout layout = SquareCellDetailsLayout.column})`; the same named `layout` parameter (same default) on `SquareCellHead`, `SquareCellDate` and `SquareCellRows`.

Per layout (values from `square.html`; `pad` is `ZodiannLayout.panelPadding`, 20, or 16 on a phone):

| Part | `column` (unchanged) | `strip` | `compact` |
|---|---|---|---|
| Head | label, number, tags stacked; rule below | same stack, padding `pad`; **no** rule below | label on its own line; below it the number (`displayReadout` at 38) and the tags side by side, centred, gap `s4`; padding `s4`; rule below |
| Date | padding `s4` / `pad` | the same | padding `s3` / `s4` |
| Rows | one per line, padding `s2` top, `s4` bottom | two per line (Squared·Root, Ring·Angle, Direction·Offset, 45°·22.5°), each half followed by `s6`; one rule across between lines, none after the last | one per line, padding `s1` top, `s4` sides, `s3` bottom |
| Arrangement | stacked | head in a 240 column (border-box) at the start, the other three stacked beside it, a 1 px `lineSoft` vertical rule between, full height (`Stack` + `PositionedDirectional`, as `wheel_screen.dart`'s readout column) | stacked |

`SquareCellLine` is unchanged: its `pad` sides and bottom already match all three. In `compact` the number is non-flexible, capped at 0.55 of the head's width, so the tags take the rest and wrap.

- [ ] **Step 1: Add the three tokens** and their rows in `packages/shared_ui/test/theme/dimensions_test.dart`, next to `'squareAxisBand'`. Run that test file: PASS.
- [ ] **Step 2: Write the failing layout tests.** Reuse the `_pump` / `_select` shape of `square_cell_details_test.dart` (copy the two helpers; anchor 15.4.2026, today 9.11.2026, cell 139).

```dart
// Set the view width too: ZodiannLayout follows it, and pumpSquare defaults
// to 1200. Strip tests use a view of 834, compact tests 390.
testWidgets('strip: head in a 240 column at the start, rows beside it', ...)
  // child: SizedBox(width: 786, child: SquareCellDetails(layout: strip))
  // for en and he: width of SquareCellHead == 240 - 1 (inside the border);
  // head.left < rows.left in en, head.right > rows.right in he;
  // date and highlight line share the rows' horizontal extent.
testWidgets('strip: rows sit in pairs', ...)
  // top of 'Squared' == top of 'Square root'; top of 'Ring' == top of 'Angle';
  // 'Square root' is after 'Squared' on the reading axis; all eight labels present.
testWidgets('strip: the vertical rule spans the panel', ...)
  // find.byKey(ValueKey('square-details-strip-rule')): height == panel height - 2, width == 1.
testWidgets('compact: the number and tags share a line under the label', ...)
  // view 390 wide: number's vertical centre within 1 px of the tag's;
  // label bottom <= number top; number font size == 38; in he the number is
  // right of the tag.
testWidgets('every layout fits at double text size', ...)
  // views 700 (strip, width 652), 390 (compact, 358) and 320 (compact, 288),
  // cell 3721 at size 61, both locales:
  // tester.takeException() isNull.
testWidgets('column stays one row per line', ...)
  // default layout: top of 'Square root' > bottom of 'Squared'.
```

- [ ] **Step 3: Run:** `flutter test test/details/square_cell_details_layout_test.dart` in `packages/feature_square`. Expected: FAIL (`SquareCellDetailsLayout` undefined).
- [ ] **Step 4: Implement** the table above. `SquareCellDetails` keeps returning `SizedBox.shrink()` with no selection and keeps one `ZodiannPanel(bodyPadding: EdgeInsets.zero)`.
- [ ] **Step 5: Run** all of `test/details/`. Expected: PASS, the existing tests unchanged.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-020): arrange the cell details for tablet and phone`

---

### Task 2: The sticky end column

**Files:**
- Create: `packages/feature_square/lib/src/layout/square_sticky_row.dart` (not exported)
- Test: `packages/feature_square/test/layout/square_sticky_row_test.dart`

**Interfaces:**
- Produces:

```dart
class SquareStickyRow
    extends SlottedMultiChildRenderObjectWidget<_StickySlot, RenderBox> {
  const SquareStickyRow({
    Key? key,
    required Widget main,
    required Widget side,
    required double sideWidth,
    required double gap,
    required double topInset, // where the side stops, from the viewport's top
    double bottomInset = 0, // the system inset under the viewport's bottom
  });
}
```

**Behavior:** `main` gets a tight width `W - sideWidth - gap`, `side` a tight width `sideWidth`, both unbounded height; the row's height is the taller one. `main` is at the start and `side` at the end of the ambient `Directionality`. With an enclosing vertical `Scrollable`, the side is offset down by

```
dy = 0                                              if side.height > viewport - topInset - bottomInset
dy = clamp(pixels + topInset - rowTop, 0, height - side.height)   otherwise
```

where `rowTop` is `RenderAbstractViewport.of(this).getOffsetToReveal(this, 0).offset` and `viewport` is `position.viewportDimension`. One function computes `dy` for paint, hit testing and `applyPaintTransform`. The render object listens to the position (repaint and semantics update) from `attach` to `detach`. Without a `Scrollable`, `dy` is 0.

- [ ] **Step 1: Write the failing tests** (a `SingleChildScrollView` in a 1200×800 view; boxes of fixed heights; `topInset: 84`):

```dart
'places main at the start and side at the end, both directions'
  // ltr: main.left == 0, side.right == 1200, side.width == 360, main.width == 820 (gap 20)
  // rtl: mirrored
'holds the side at the inset while the page scrolls, both directions'
  // spacer 200, main 2000, side 500; jumpTo(600) -> side top == 84
'releases the side at the row end'
  // spacer 200, main 2000, side 500, trailing spacer 400; jumpTo(1800, the max)
  // -> side bottom == main bottom == 400, side top == -100
'paints the side where it reports it'
  // side is a ColoredBox; same setup, after jumpTo(600), in row-local coordinates:
  // paints..rect(rect: Rect.fromLTWH(840, 484, 360, 500), color: <side colour>)
'does not move before the row reaches the inset'
  // jumpTo(50) -> side top == 150
'a side taller than the main sets the height and does not move'   // Review Focus 1
  // main 200, side 700 -> row height 700, side bottom == row bottom at max scroll
'a side taller than the view does not stick'                      // Review Focus 4
  // view 1200×400, side 500, main 2000: jumpTo(600) -> side top == 200 - 600
'a side exactly the free height still sticks'
  // spacer 200, main 2000, view 800, side 716: jumpTo(600) -> side top == 84; with bottomInset 1 -> top == -400
'a tap lands on the side where it is drawn'
  // side holds a GestureDetector at its top; after jumpTo(600), tapAt that spot fires once
```

- [ ] **Step 2: Run** the file. Expected: FAIL (undefined class).
- [ ] **Step 3: Implement** with `SlottedMultiChildRenderObjectWidget` (slots main, side).
- [ ] **Step 4: Run.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-020): add the sticky details column`

---

### Task 3: The screen

**Files:**
- Create: `packages/feature_square/lib/src/square_screen.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export it)
- Test: `packages/feature_square/test/square_screen_test.dart`

**Interfaces:**
- Consumes: Task 1's `layout`; Task 2's `SquareStickyRow`; `SquareControlsPanel(onReveal:)`, `SquareScroller(controller:)`, `SquareScrollerController.reveal`, `SquareTodayHost`.
- Produces: `class SquareScreen extends ConsumerStatefulWidget { const SquareScreen({Key? key}); }`

**Structure** (copy the page frame of `wheel_screen.dart`'s `build`):
- `SquareTodayHost` → one `SingleChildScrollView` (never a lazy list: a reveal must find the scroller off screen) → system side and bottom insets → `Center` → `ConstrainedBox(maxWidth: ZodiannBreakpoints.contentMaxWidth)` → padding: gutter at the sides, `padding.top + (phone ? s3 : s6)` above, `s6` below → column: controls, `panelGap`, body.
- Square panel: `ZodiannPanel` around `SquareScroller`, `bodyPadding` `EdgeInsets.all(panelPadding)`, or on a phone `EdgeInsets.only(top: s3, bottom: s4)`.
- Body, desktop: `SquareStickyRow(main: square, side: SquareCellDetails(layout: column), sideWidth: squareDetailsColumn, gap: panelGap, topInset: padding.top + panelGap, bottomInset: padding.bottom)`.
- Body, tablet and phone: a column of a details slot and the square panel. The slot holds the details (`strip` / `compact`) with `panelGap` below when a cell is selected, else nothing; the screen watches only `squareStateProvider.select((s) => s.selectedCell != null)`.
- `GlobalKey`s, created once in the state, on the controls panel, the square panel and the details, so a breakpoint change moves them.
- The state owns one `SquareScrollerController`, given to both `SquareScroller(controller:)` and `SquareControlsPanel(onReveal: controller.reveal)`.

- [ ] **Step 1: Write the failing tests** with `pumpSquare`, `squareOverrides`, `loadCellFonts`; views 390×844, 834×1194, 1194×834, 1440×900 (and 320×568, 699/700 and 1099/1100 wide where named); `MediaQuery` top padding 64 where the sticky inset matters (`tester.view.padding`).

```dart
'phone: controls, details, square, one under the other'
  // select 139; controls.bottom + 16 == details.top; details.bottom + 16 == square.top;
  // all three 390 - 32 wide.
'the arrangement changes at 700 and at 1100'
  // 699 compact, 700 strip, 1099 strip, 1100 column beside the square
'desktop: the details stick 20 below the top bar'
  // 1194×834, top padding 64, select 139, jump the page to max: details.top == 84
  // (holds while the details are at most 834 - 84 - 24 = 726 high)
'tablet portrait: the strip is above the square'          // D14
  // details.bottom + 20 == square.top; widths 834 - 48; layout == strip.
'tablet landscape and desktop: the panel is beside the square'
  // details.width == 360, details.left == square.right + 20, tops equal; layout == column.
'desktop: the column is reserved with nothing selected'   // P2
  // square panel width and cell size are equal before and after the first tap.
'tablet and phone: nothing selected leaves no gap'
  // square.top == controls.bottom + gap.
'Hebrew mirrors the panels and keeps the square left to right'   // ZOD-SQR-016 criterion 2
  // desktop he: details.right < square.left; cell 2 left of the centre in both locales
  // (SquareBoard's RenderBox + SquareGridGeometry.cellRectFor).
'the page never scrolls sideways at size 61'              // NFR-C2, Review Focus 3
  // for each view including 320×568, en and he, and textScaler 2 at 390 and 320:
  // controller.setSize(61), select(3721);
  // takeException() isNull; every horizontal Scrollable is inside SquareScroller or a
  // text field, and the outer Scrollable is vertical with no horizontal ancestor.
'a tap on a cell shows its details'
'Show up to today reveals the cell'
  // anchor 15.4.2026, today 9.11.2026, view 390: tap the button, pumpAndSettle;
  // with top padding 64, the whole of cell 209 is below y = 64 and inside the view
  // on both axes.
'crossing a breakpoint keeps the state'                   // Review Focus 2
  // on 1194: type '1/' into the anchor field, cause the anchor-after message in a second
  // case, drag the square sideways; set the view to 834, then 390:
  // field text, message, selection and the scroller's offset (clamped) are kept.
```

- [ ] **Step 2: Run.** Expected: FAIL (`SquareScreen` undefined).
- [ ] **Step 3: Implement** and export.
- [ ] **Step 4: Run** the file, then the whole `feature_square` suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-020): assemble the responsive Square screen`

---

### Task 4: Rebuild zone-dependent text on return (P3)

**Files:**
- Modify: `packages/feature_square/lib/src/today/square_today_host.dart`, `board/square_board.dart`, `canvas/square_canvas.dart`, `canvas/square_label_cache.dart`, `details/square_cell_details.dart`, `controls/square_anchor_field.dart`
- Test: `packages/feature_square/test/square_resume_zone_test.dart` (create)

**Interfaces:**
- Produces: `static ValueListenable<int> SquareTodayHost.resumesOf(BuildContext context)`, incremented in the host's `_show` after its `_hidden` guard (in every mode).
- Produces: `SquareCanvas({... int zoneRevision = 0})`, passed into `SquareLabelKey({... int zoneRevision = 0})` and `SquareLabelCache`, part of `==` and `hashCode`.
- `SquareBoard` passes the count only in date-and-time mode (0 otherwise), so the other modes do not relayout. `SquareCellDetails` builds its date block under a `ValueListenableBuilder` on the same listenable, in all three layouts.
- `SquareAnchorField` owns an `AppLifecycleListener` (`onShow` and `onResume` call its `_syncText`, which keeps half-typed text; disposed with the field). It needs no host (`square_anchor_field_test.dart` mounts it without one).

- [ ] **Step 1: Write the failing tests.** A test `LocalTimeZone` with a mutable `offsetMinutes` (one instance, so it stays equal to itself); date-and-time mode; read the board's labels through its `SquarePainter` as `square_board_test.dart` does; drive the lifecycle as `square_today_host_test.dart` does (hidden, then resumed).

```dart
'a zone change shows in the cells and the details after a return'
  // select 2; set offset 120 -> 180; hide and resume;
  // cell 1's time line and the details date line both moved by one hour;
  // resumesOf rose by exactly 1 (onShow and onResume both call _show)
'the anchor field follows the zone after a return, and keeps half-typed text'
  // field text moves by one hour; with '1/' typed, the text stays '1/'
'inactive without hidden rebuilds nothing'
  // date-and-time mode (the other modes would pass without the _hidden guard);
  // the painter's label cache is identical before and after
'numbers and dates modes keep their labels on return'
  // identical cache before and after
```

- [ ] **Step 2: Run** the file. Expected: the two zone-change tests FAIL (the old time is still shown); the others pass.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run** the whole `feature_square` suite. Expected: PASS.
- [ ] **Step 5: Commit** `fix(ZOD-SQR-020): refresh zone-dependent square text on return`

---

### Task 5: Mount it in the app

**Files:**
- Modify: `apps/astro_mobile/pubspec.yaml` (add `feature_square: {path: ../../packages/feature_square}`, with `feature_wheel`), `pubspec.lock` if pub changes it
- Modify: `apps/astro_mobile/lib/src/navigation/app_router.dart` (`appScreenFor` and its doc comment)
- Test: `apps/astro_mobile/test/navigation/wheel_route_test.dart`; create `square_route_test.dart`

**Interfaces:**
- Consumes: `const SquareScreen()`.

- [ ] **Step 1: Write the failing tests.** In `square_route_test.dart` use `wheel_route_test.dart`'s `_pump` shape with `squareClockProvider` and `squareTimeZoneProvider` also overridden (add them there; `ZodiannApp` otherwise reads the machine's clock and zone).

```dart
'the square route shows the square screen, not the stub'
'the first panel starts below the top bar'
  // SquareControlsPanel.top == ZodiannTopBar.bottom + 12 at 390×844
'leaving and returning keeps the screen state'            // Review Focus 5
  // count squareClockProvider reads in the override; select a cell, go('/wheel'),
  // pumpAndSettle, note the count, pump 2 minutes: count unchanged (no timer
  // left); go('/square'): still selected
```

In `wheel_route_test.dart`, change 'the other routes still show their stubs' to go to `/saved`.

- [ ] **Step 2: Run** `flutter test test/navigation/square_route_test.dart` in `apps/astro_mobile`. Expected: FAIL (the stub is shown).
- [ ] **Step 3: Implement:** dependency; `flutter pub get` at the root; if it deleted generated l10n files, `git checkout -- packages/shared_ui/lib/l10n`; and `AppRoute.square => const SquareScreen(),`.
- [ ] **Step 4: Run** the whole app suite. Expected: PASS. A test that now mounts the real screen through `appScreenFor` must use `stubRouter` or override the clock and zone.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-020): show the Square screen at /square`

---

### Task 6: Verify, review, device check, record

- [ ] **Step 1:** `dart run melos run lint` (l10n, icons, launcher, analyze, format check), `dart test test/architecture` from the root (never `flutter test`), then `flutter test` in `packages/shared_ui`, `packages/feature_square` and `apps/astro_mobile`. All exit 0.
- [ ] **Step 2:** Independent whole-branch code review by a fresh reviewer (`requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 3: Device check on the physical phone** with the separate device-test build (`-PzodiannDeviceTest=true`, `com.zodiann.app.devicetest`), installed beside the app; the existing app is not installed over, uninstalled or opened. Restore any changed display or time-zone setting. Record commands as `-d <device id>`.
  - cell borders at bands and outer edges (SQR-008); `+` / `×` marks and the centre borders at small cells (SQR-014);
  - taps on small cells register; whether the square being pushed down by the first selection is acceptable (SQR-010);
  - sideways swipe, and "Show up to today" landing clear of the top bar (SQR-015);
  - today's mark after midnight or a clock change, and after a return from the background (SQR-009);
  - compass labels (SQR-017); controls row breaks, with the anchor error and message showing (SQR-019);
  - Hebrew: panels mirrored, square left to right (SQR-016); the details rows (SQR-012/013);
  - change the time zone in Settings and return: the anchor field, the centre cell and the details all show the new zone's time (P3). If they do not change, record it as a platform limit, tell the owner, and do not claim NFR-A3 met for a runtime change;
  - tablet width (phone sideways): the details strip is above the square;
  - desktop width (display density lowered, sideways): the column is beside the square; a details panel taller than the view does not stick and its last row is reachable.
- [ ] **Step 4:** Compare renders at 390, 834, 1194 and 1440 with the screenshots (legend excluded, P4), from a throwaway, uncommitted test with real fonts loaded, using the screenshots' states (834: numbers 13×13, cell 49; the others: dates 17×17, cell 139). Expected differences: the strip's equal halves (T3), and the tablet-landscape screenshot shows the square scrolled to its centre while the app starts at the left. Record any other. Tablet and desktop widths are checked on the phone by rotation and density, not on real tablet hardware.
- [ ] **Step 5:** Record: P1 to P4 and T1 to T5 in the task file Notes and PROGRESS Technical Decisions; mark D14 approved in `design-reference/zodiann/DESIGN_DECISIONS.md`; mark it resolved in `TASKS.md` §5.4 and §6.2 (as D11 is); under task criterion 2 note that the approval it waits for was given (criterion text unchanged); hand off to ZOD-SQR-018 that the legend goes inside the square panel, below the scroller, under a rule (`.legend-wrap`; on a phone the panel has no side padding, so the legend adds `s4`). Then status, verification and PROGRESS; tick ZOD-SQR-016 criterion 2 and set it Done if the device check passed. Commit, push, open the PR.

## Acceptance criteria mapping

| Criterion | Proven by |
|---|---|
| Each breakpoint matches its screenshot | Task 3 geometry tests; Task 6 steps 3 and 4 (legend excluded, P4) |
| Tablet portrait matches D14 | Task 3 'tablet portrait'; P1 |
| The page never scrolls sideways at the largest size | Task 3 'size 61' |

## Plan review

### Round 1 (verdict: needs user decision)

| ID | Severity | Finding | Action |
|---|---|---|---|
| C1 | Critical | The 'releases the side at the row end' test could not pass | Applied (trailing spacer) |
| I1 | Important | Bare `melos` / `flutter`, wrong gate commands | Applied |
| I2 | Important | Device check would install over the app | Applied (device-test build; phone widths for tablet and desktop) |
| I3 | Important | Sticky inset and painting unproven | Applied (two tests) |
| I4 | Important | "No timer left running" not asserted | Applied |
| I5 | Important | Records not listed | Applied |
| I6 / D1 | Decision | Runtime time-zone change | Owner: refresh on return (P3, new Task 4) |
| D2 | Decision | Criterion 1 and the legend | Owner: judge without it (P4) |
| M1 to M8 | Minor | Boundary tests, bottom inset, view sizes, reveal assertion, render method, owners, class signature | All applied |

Open items: none.

### Round 2 (focused on the revision; verdict: approve after corrections)

| ID | Severity | Finding | Action |
|---|---|---|---|
| I1 | Important | Task 4 left the anchor field showing the old zone | Applied (part of P3) |
| I2 | Important | No stated outcome if the device does not pick up a zone change | Applied |
| M1 to M6 | Minor | Test coordinates and setup, stale wording | All applied |

Open items: none. These two corrections were not reviewed again (two rounds per cycle).

---

# Follow-up 1: a cell is always selected, anchor alignment, centre-today border

Planned 2026-12-13, after the screen was built (code head `a3720e8`, [PR #130](https://github.com/yoadazani/zodiann/pull/130) open). Tasks 7 to 12 go on the same branch and pull request.

## Product-owner decisions

- **P5:** today's cell is selected when the screen loads, and its details show. There is never a state with no selected cell or empty details.
- **P6:** when today has no cell in the square (numbers mode, an anchor after today, today beyond the square), the centre cell is selected.
- **P7:** the selection follows today until the user taps a cell. It then stays on that cell; if a smaller square drops it, it follows today again.
- **P8:** a tap updates the selection and details without moving the square on screen.
- **P9:** a centre cell that is also today has one turquoise ring, not two (changes SQ-7 and D12). The selected ring still sits outside it. The amber ring is not drawn on that cell.
- **P10:** the anchor field's input box and the "Anchor to today / now" button stay level, with or without an error message.

P5 to P7 replace P2's "with no cell selected it is blank"; the 360 px column stays.

## Causes found

- **Anchor:** the field (label, box, message) and the button share a bottom-aligned `Row`, so a message under the box pushes the button below it.
- **Two turquoise rings:** not a painting fault. `squareCellBorder` draws `today, gap, today` for a centre cell that is today (SQ-7). The default anchor is today, so that is the centre cell on a fresh screen. With the selection ring it takes 8 px from each side of a cell of 38 to 58 px.
- **Date under the rings:** `SquareLabelsLayer` fits a label to the whole cell, not to the space inside the rings, so a long date (`13.12.26`) runs under even one ring. Fitting it inside the rings shrinks it in a ringed cell, down to about 8 px on a phone (bundled fonts: 45.6 px wide at 11 px; a 44 px selected today cell scales it to about 0.79, a 40 px one to 0.70). Because a cell is now always selected, a selected plain cell shrinks too.
- **Square moving:** below 1100 the details are above the square, and their height differs between cells (dash-only centre rows, one or two lines in the sentence, the date and the tags).

## Technical decisions

- **T6 Selection model:** the state keeps only the tapped cell, `int? pickedCell` (renamed from `selectedCell`); null means "follow today". What is shown is always a number: `int squareShownCell({required int? picked, required int? today, required int size})`, in `state/square_derived.dart`. Today stays in `SquareTodayHost` (not moved into the state, ZOD-SQR-009). The host computes it in `initState`, so the first frame is already right.
- **T7 Holding the square still:** `SquareSteadySlot` (`layout/square_steady_slot.dart`) corrects the page offset during layout, so no frame shows the square moved. The slot alone cannot do it on a page shorter than the view plus the growth, because the viewport clamps the offset; a second render box, `SquareSteadyPage`, wraps the scroll content and keeps the page tall enough. Fixed or reserved panel heights are rejected: the tallest panel depends on cell, language, width and text scale.
- **T8 Alignment:** `ZodiannTextField` gets an optional `trailing` widget beside its input box, so the two are level by construction at any text scale. Padding the button by a measured label height is rejected.

## Review Focus

- A tap near the top of the page, where the offset is smaller than the height the panel loses: blank space under the panel, never a jumping square (Task 9).
- Today changes at midnight or a 4-hour block while the user is looking at the square: the highlight moves, the square does not (Task 9).
- The last cell dropped by a smaller size, then the size grown again: the selection follows today and the old cell does not return (Task 7).
- Text scale 2.0 and Hebrew: button level with the box, error under both (Task 11).
- Known limit, not covered: a tap on the square while the anchor or the Cells field holds invalid text applies the field first, and its message can push the square down once. It is the field's validation, not the selection.

---

### Task 7: A cell is always selected (P5 to P7)

**Files:** modify `state/square_state.dart`, `state/square_derived.dart`, `board/square_board.dart`, `details/square_cell_details.dart`, `square_screen.dart` (and the doc comments of `SquareState`, `SquareCellDetails`, `SquareScreen`); tests in `feature_square`: `test/state/square_state_test.dart`, `square_derived_test.dart`, `square_show_today_controller_test.dart`, `test/board/square_board_test.dart`, `test/details/square_cell_details_test.dart`, `test/square_screen_test.dart`, `square_show_today_button_test.dart`, `t_ui_4_test.dart`, the mode-field, size-field and scroller tests that read `selectedCell`; `apps/astro_mobile/test/navigation/square_route_test.dart`.

Only the state's field is renamed: `SquareCanvas`, `SquarePainter` and `SquareDrawing` keep `selectedCell`.

**Interfaces (produces):**
- `SquareState.pickedCell` (`int?`); `copyWith(..., bool clearPick = false)`.
- `squareShownCell(...)` as in T6: `picked`, else `today` when `today <= size * size`, else `1`.
- `SquareController.select(int cell)` (no null). `setSize` and `selectPresetSize` drop a pick that leaves the square. `showUpToToday` clears the pick when today fits (the selection then follows today) and leaves it when today is too far.

- [ ] Write the failing tests:
  - `squareShownCell`: picked wins; today 5 in size 3 gives 5; today null gives 1; today 10 in size 3 gives 1.
  - state: a fresh state has no pick; a resize that drops the pick clears it, and growing back does not restore it; `showUpToToday` that fits clears the pick; too far keeps it.
  - screen, first pump only, at phone, tablet and desktop widths: the details show today's cell and the board's `selectedCell` is the same number. The default anchor makes today cell 1, the same as the fallback, so seed the anchor before the first frame by overriding `squareStateProvider` with a `SquareController` subclass whose `build` returns 15.4.2026: with today 9.11.2026 both show cell 209.
  - `t_ui_4_test`: replace "nothing before the tap" with "cell 1's details, not cell 49's". Show-up-to tests assert `pickedCell` null and the shown cell. "Empties when a resize drops the selection" becomes "returns to today's cell".
  - screen: numbers mode, an anchor after today, and today beyond the square each show cell 1.
  - screen: with no tap, passing midnight moves selection and details to the new cell; after a tap they stay.
- [ ] Run them; expect failures on the missing names and on blank details.
- [ ] Implement. `SquareBoard` and `SquareCellDetails` both read today through `SquareTodayHost.of` and call `squareShownCell`; `SquareScreen` no longer watches whether anything is selected and always places the details. Replace the P2 tests ("reserved with nothing selected", "nothing selected leaves no gap") and `takes no room with nothing selected`.
- [ ] `flutter test` in `feature_square` and `apps/astro_mobile` passes. Commit `feat(ZOD-SQR-020): keep a cell selected, today's by default`.

### Task 8: One ring on a centre cell that is today, with a readable date (P9)

**Files:** modify `canvas/square_border_layer.dart`, `canvas/square_labels_layer.dart`; `assets/zodiann-specification.md` (SQ-7), `design-reference/zodiann/DESIGN_DECISIONS.md` (D12), `MASTER.md` §8.2, `_source/kit.css` (`.cell.today.center`, and a new `.cell.sel.today.center` with the selected and today rings, because `.cell.sel.center` would otherwise keep it amber), `_source/components.html` (that demo's caption); tests `test/canvas/square_border_layer_test.dart`, `test/canvas/square_labels_layer_test.dart` (new).

**Interfaces:** `squareCellBorder` keeps its signature. `today && center` gives `[colors.today]`; with `selected`, `[colors.selOuter, colors.today]`. The labels layer fits each label into `cellRect.deflate(bands * squareBorderWidth)`, where `bands` is that cell's `squareCellBorder(...).length`.

- [ ] Write the failing tests: the two band lists above; painted pixels of a centre-today cell hold one turquoise ring; a selected today cell (cell 44, font 11, an 8-character date; assert first that the unfitted text is wider than the cell less its bands) paints no text pixel on either band; a plain cell's label is placed as before.
- [ ] Run; expect the double-ring and overlap failures.
- [ ] Implement, and update the five documents. The `.png` screenshots are not regenerated; D12 says so.
- [ ] `flutter test` in `feature_square` passes. Commit `fix(ZOD-SQR-020): one today ring on the centre cell, date inside the rings`.

### Task 9: The square stays still (P8)

**Files:** create `layout/square_steady_slot.dart`; modify `square_screen.dart`; tests `test/layout/square_steady_slot_test.dart`, `test/square_screen_test.dart`.

**Interfaces:**
- `SquareSteadySlot({required Object resetKey, required bool above, required Widget child})`. `resetKey` is (width, mode, size, anchor, text scale, locale). A new `resetKey` drops held space and the slot takes the child's height. Under the same `resetKey`, any change of the child's height is corrected, measured against the slot's current height including held blank space; an unchanged child height keeps the space. So a tap, midnight's Today tag and a resume are all covered, and a button that changes the anchor does not move.
  - `above: true` (tablet and phone, wraps the details): the page offset moves by the height change. A shrink moves it by at most the current offset; the rest stays as blank space in the slot.
  - `above: false` (desktop, wraps the sticky row): the offset is not moved. The slot shrinks by at most `maxScrollExtent - pixels`.
- `SquareSteadyPage({required Widget child})`, same file, around the scroll view's content. The slot finds the enclosing page render object and sets its hold when it corrects. While holding, the page takes height `max(content height, position.pixels + position.viewportDimension)`, leaving blank space at the bottom. A new `resetKey` drops the slot's held space but not the page's hold. The page stops holding once `position.pixels + position.viewportDimension <= content height` (checked at layout and on scroll), so releasing never clamps.
- `SquareScreen` wraps its `SingleChildScrollView` in `SizedBox.expand`: under loose constraints the viewport shrink-wraps the content, and `viewportDimension` would give the page no room. `SquareSteadyPage` relies on this.
- Wiring: `SquareScreen` watches only mode, size and anchor for `resetKey`; it does not read today or the shown cell. The slot reads `Scrollable.maybeOf(context, axis: Axis.vertical)` and corrects only when the position has pixels and content dimensions, and when what must stay still (the content under the slot when `above`, else the slot's top), as of the previous frame, is above the viewport's bottom (otherwise the square is off screen and the slot takes the child's height).

- [ ] Write the failing tests, each asserting the square's global top after one `pump`. Every tap case first asserts that the target cell is on screen, and after the tap that the details show the new cell; each pair of cells is asserted to differ in panel height.
  - phone, side 5: square just in view, mid-page and end, between cells 2 and 25.
  - on a short page under `pumpSquare`, the page's `viewportDimension` equals the view height.
  - tablet 800 x 1280: cells 1 and 7. At 9 x 9 the page does not scroll: the square's top is still unchanged.
  - desktop 1194 x 834, 9 x 9, scrolled to the end, from cell 3 to cell 1 (both panels taller than the square's).
  - midnight with no pick (800 x 1280, 9 x 9, anchor 5 days before today, so today moves from cell 6 to cell 7; assert the panel height changed): unchanged.
  - "Anchor to today", starting from held space (800 x 1280, 9 x 9, cell 1 then 7), does not move the button.
  - the square's sideways offset is unchanged by a tap.
  - "Show up to today" still brings the cell clear of the top bar; a new mode, size or width takes the child's own height.
- [ ] Run; expect the square to move.
- [ ] Implement as render proxy boxes; the slot calls `correctBy` during layout.
- [ ] `flutter test` in `feature_square` and `apps/astro_mobile` passes. Commit `fix(ZOD-SQR-020): a tap no longer moves the square`.

### Task 10: `ZodiannTextField.trailing`

**Files:** modify `packages/shared_ui/lib/src/widgets/zodiann_text_field.dart`; test `packages/shared_ui/test/widgets/text_field_test.dart`.

**Interfaces:** `final Widget? trailing;`. Null leaves today's layout unchanged. With it:
- Structure: the label, then a row of [the merged semantics node around the box, carrying the label] and [`trailing`, outside that node so a button keeps its own], then the message. A tap on the label still focuses the field; its gesture detector is `excludeFromSemantics: true` when `trailing` is set, so it adds no unlabelled tappable node.
- Gap `ZodiannSpace.s2`. The row is `max(box, trailing)` high with both centred. The gap under the label is `fieldGap - fieldSlotInset`, so the box stays in line with its neighbours' boxes (this assumes a `trailing` of `minTouchTarget` height, as a button is).
- Width: with `inputWidth` and no error the field is box + gap + `trailing` wide; with an error, or with `inputWidth` null, it fills.

- [ ] Write the failing tests: trailing centre equals box centre with and without `errorText`, in LTR and RTL, at text scale 1 and 2; the message's top is below both; the button has its own semantics node, and a `trailing` variant of text-field test 13 finds one text-field node with label, hint and value and no other tappable node besides the button; `inputWidth` still sizes the box alone and the field's width without an error is as above; the `EditableText` keeps its state and focus when `trailing` switches between null and non-null.
- [ ] Run, implement, `flutter test` in `shared_ui` and `feature_wheel` (which also uses the field) passes. Commit `feat(ZOD-SQR-020): place a control beside a text field's box`.

### Task 11: Level anchor field and button (P10)

**Files:** modify `controls/square_anchor_field.dart`; tests `test/square_controls_panel_test.dart`, `test/square_anchor_field_test.dart`. The latter's layout group compares the button with the whole `ZodiannTextField`, which now contains it: measure against `ZodiannTextField.inputBoxKey` instead (button left >= box right, button centre = box centre).

- [ ] Write the failing test: at 390, 834 and 1440, in dates and date-and-time mode, with an invalid value, the button's centre equals the input box's centre.
- [ ] Run; expect the button to sit lower.
- [ ] In the beside case pass the button as `trailing`, in place of the bottom-aligned `Row` and its bottom padding; keep the full-row width with a message and the narrow stacked case. The existing own-line test stays.
- [ ] `flutter test` in `feature_square` passes. Commit `fix(ZOD-SQR-020): keep the anchor button level with its field`.

### Task 12: Verify, review, device check, record

- [ ] `dart run melos run lint` (pinned binary), `dart test test/architecture`, `flutter test` in `shared_ui`, `feature_square`, `feature_wheel`, `apps/astro_mobile`; one independent review of the Follow-up 1 range.
- [ ] Phone, the separate `.devicetest` build only, settings restored: today selected on load; taps leave the square still, scrolled and near the top; an invalid anchor leaves field and button level; the centre cell shows one ring and a readable date at 17 × 17 and 21 × 21.
- [ ] Update SQ-16 in the specification (a cell is always selected; today's by default, else the centre; a tap does not move the square) and note under SQ-1 that an untapped selection follows today in the new mode. Note in ZOD-SQR-011 that arrow keys and per-cell "selected" semantics start from `squareShownCell`, not `pickedCell`, that `select` takes a non-null cell and that there is no empty selection. Record what is superseded: ZOD-SQR-008 criterion 3 and its note ("double turquoise"), and PROGRESS Technical Decisions SQR-008 (b), SQR-012 (a) ("takes no room") and SQR-020 (a) / P2. Add a note to the ZOD-WHL-014 task file about `wheel_time_field.dart` (below). Update the task file (In Progress while this follow-up runs, Done after), PROGRESS and the PR description. Commit and push.

Out of scope: `wheel_time_field.dart` (ZOD-WHL-014, Done) has the same bottom-aligned "Now" button and probably the same misalignment; it is not changed here.

## Plan review (Follow-up 1)

### Round 1 (verdict: approve after corrections)

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The slot cannot hold the square on a page too short to scroll (the offset is clamped) | Applied: `SquareSteadyPage` (T7, Task 9) |
| I1 | Important | Tests and an app test that would fail were not listed | Applied (Task 7) |
| I2 | Important | The first-frame test could not tell today from the centre fallback | Applied (seeded anchor) |
| I3 | Important | Several stillness tests would pass without the feature | Applied (on-screen and height assertions, new views) |
| I4 | Important | Height changes under the same cell, held space and anchor changes undefined | Applied (`token` dropped, anchor in `resetKey`) |
| I5 | Important | Wiring of the slot unspecified | Applied |
| I6 | Important | `trailing` width, height and semantics unspecified | Applied (Task 10) |
| I7 | Important | Anchor field layout tests would fail | Applied (Task 11) |
| I8 | Important | The shrunk date size was not stated | Applied (Causes found) |
| I9 | Important | No hand-off to ZOD-SQR-011 | Applied (Task 12) |
| M1 to M7 | Minor | CSS selector, counts, records, lint command, wheel note, Cells field limit | Applied |

### Round 2 (focused on the revision; verdict: approve after corrections)

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | `SquareSteadyPage` needs a full-height viewport; under loose constraints the square still moves | Applied (`SizedBox.expand`, test) |
| I1 | Important | Dropping the page's hold on a new `resetKey` moves the controls | Applied (release rule, test) |
| M1 to M5 | Minor | Slot with the square off screen, two tests that could pass or not run as written, `trailing` semantics and gap assumption | Applied |
| M6 | Minor | A review row recorded approval history | Applied |

Open item: the round-2 corrections to Task 9 (`SizedBox.expand`, and when the page holds and releases its height) have not been reviewed again (two rounds at most).

---

# Follow-up 2: the square and square root rows are for numbers only

Planned 2026-12-13, on the same branch and [PR #130](https://github.com/yoadazani/zodiann/pull/130) (head `68104c2`).

## Product-owner decision

- **P11:** the details show "Squared" and "Square root" only when the cell stands for a number (numbers mode). In dates and date-and-time modes both rows are absent. Changes SQ-17, which asked for them in every mode.

## What is there now

`SquareCellRows` (`details/square_cell_details_parts.dart`) always builds eight rows; it takes no mode. `SquareCellDetails` is its only user and already holds the mode. The default mode is dates, so today both rows show on a fresh screen.

## Technical decision

- **T9:** `SquareCellRows` takes `required SquareMode mode` and builds the two rows only for `SquareMode.numbers`. Required, so no caller can get the rows by omission. The other six rows, their order and their texts are unchanged; in the tablet strip they stay three pairs. `squareSquaredText`, `squareRootText` and the two strings stay.

## Review Focus

- Switching mode with a cell selected: the two rows come and go and the other six stay unchanged, in both directions (Task 13).
- Date-and-time mode, not only dates (Task 13).
- Hebrew and the tablet strip in a date mode: the rows pair as Ring and Angle first, none left single (Task 13).
- A shorter panel in date modes: the Follow-up 1 tests that compare panel heights, or need a panel taller than the square, may stop testing what they say. Each must still assert its precondition; a failing one gets other cells, another view or another square size, never a dropped assertion (Task 13).

### Task 13: Rows for numbers only (P11)

**Files:** modify `details/square_cell_details_parts.dart`, `details/square_cell_details.dart`; tests `test/details/square_cell_details_test.dart`, `square_cell_details_layout_test.dart`, `test/square_screen_test.dart`.

**Interfaces:** `SquareCellRows({required SquareCellFacts facts, required SquareMode mode, SquareCellDetailsLayout layout})`.

- [ ] Write the failing test: for cell 139, dates and date-and-time modes show neither label nor either value and show the other six rows; numbers mode shows all eight; switching numbers, dates, numbers with the cell selected removes and restores them.
- [ ] Run; expect the rows in the date modes.
- [ ] Implement T9, and update `SquareCellRows`'s doc comment: eight rows in numbers mode, six in the date modes.
- [ ] Update the tests that assume the rows in a date mode (no assertion dropped without a replacement):
  - `square_cell_details_test.dart`: cell 139's full list, "lists the rows in order", "puts each value in its own row", the Hebrew math test and the English alignment test switch to numbers mode. The double-text-size test keeps its dates pass for the date lines and adds a numbers-mode pass for `10² = 100`, `√10 = 3.1623`, `3,721² = 13,845,841` and `√3,721 = 61.0000`. Tests that only use `n² = …` to say which cell is shown assert the head's number instead (`find.descendant(of: find.byType(SquareCellHead), matching: find.text('209'))`).
  - `square_cell_details_layout_test.dart`: the label list has six entries in date modes; "column stays one row per line" compares Ring and Angle; the strip pairs are checked in dates and numbers, and in Hebrew in dates mode (the second of a pair is left of the first).
  - `square_screen_test.dart`: the tests that find the shown cell by `n² = …` in a date mode use the head's number. "desktop: scrolled to the end, both panels taller than the square" uses `c.setSize(7)` in place of `setSize(9)`: at 9 × 9 the six-row panel (530) is shorter than the square (576). Its precondition stays.
  - `square_board_test.dart` and `t_ui_4_test.dart` run in numbers mode and stay.
- [ ] `flutter test` in `feature_square` and `apps/astro_mobile`, `dart test test/architecture`, `dart run melos run lint` (pinned binary). Commit `fix(ZOD-SQR-020): show the square and root rows for numbers only`.

### Task 14: Records, review, device check

**Files:** `assets/zodiann-specification.md` (SQ-17), `design-reference/zodiann/MASTER.md` §8.3, `DESIGN_DECISIONS.md` (new D23), `_source/kit.js` (`cellDetails` adds the two rows only when `m.mode === 'numbers'`); the fixture manifests that record the `kit.js` hash; the ZOD-SQR-012, ZOD-SQR-020 and ZOD-XLS-005 task files, `docs/PROGRESS.md`, the PR description.

- [ ] Change SQ-17 to say the two values are for numbers mode. MASTER and D23 say the same; D23 also says the `.png` screenshots are not regenerated.
- [ ] Change `kit.js`. The change stays inside `cellDetails`, whose only caller is `square.html`; no manifest or render tool uses that page or that function (checked again at this step). Render `settings.html` and `wheel.html` with the old and the new `kit.js` with the same Chrome: they must be byte-identical, else stop and report. Then change only the `kit.js` hash in the ten manifests (the hash of the LF-normalised text); no render tool is run, since the manifests record different Chrome versions. Then `flutter test` in `shared_ui` and `feature_wheel`, and `dart test test/tool/icons_generated_fresh_test.dart` at the root (pinned binary).
- [ ] Records: under ZOD-SQR-012's criteria and Description, "P11: Squared and Square root show in numbers mode only; criterion 1's dates reference is matched without the two rows, and criterion 2 holds in numbers mode"; under ZOD-SQR-020 criterion 1, "the dates and date-and-time screenshots are matched without the two rows (P11)"; P11 and T9 in PROGRESS Technical Decisions, superseding SQ-17's rows in every mode; in ZOD-XLS-005, that EX-2 still names the square and the root for every mode (and EX-14 the number squared) and the product owner confirms before it is implemented.
- [ ] One independent review of the Follow-up 2 range.
- [ ] Phone, the `.devicetest` build only: the two rows absent in dates and date-and-time, present in numbers.
- [ ] Record, commit and push. Not merged.

Out of scope: the Excel export's cell list (EX-2) names the square and the root for every mode, and EX-14 names the number squared for the cell list and the details. The export is not built and is not changed; whether it follows the same rule is the product owner's decision.

## Plan review (Follow-up 2)

### Round 1 (verdict: approve after corrections)

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | A desktop screen test breaks and was not named | Applied (size 7) |
| I2 | Important | D20 is taken | Applied (D23) |
| I3 | Important | Ticked criteria left contradicted | Applied (records step) |
| I4 | Important | The manifest step could not be followed for generated pages, and the hash must be of LF text | Applied differently: hash only, not the ten render tools, because the manifests record different Chrome versions |
| M1 to M7 | Minor | Weakened tests, finder, Hebrew pairing, doc comment, wording, export note, lint command | Applied |

### Round 2 (focused on the revision; verdict: approve)

No Critical or Important finding. Three Minor items applied: the EX-14 wording, the ZOD-SQR-012 note's first criterion, and the icon freshness test after the `kit.js` change. Open items: none.

