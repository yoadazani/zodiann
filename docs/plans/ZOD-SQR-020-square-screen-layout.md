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
- Tablet portrait (D14, **approved by the product owner 2026-12-13**): details strip above the square, number column 240, rows in two pairs.
- Phone: details above the square in one column.
- The page never scrolls horizontally (NFR-C2). The square is always left to right (SQ-21).
- No layout number outside `shared_ui`'s token files; no text literal; no new l10n string; `feature_square` declares no new provider.

## Product-owner decisions (2026-12-13)

- **P1:** D14 is approved.
- **P2:** on desktop the 360 px column is always reserved; with no cell selected it is blank. The square does not resize on the first tap.

## Technical decisions

- **T1 Sticky column:** a custom two-child render object, `SquareStickyRow`. A `Stack` or a `Row` cannot do it: a 3×3 square is shorter than the details, so the row's height must be the taller child's. It offsets the side child at paint time from the page's `ScrollPosition`, so it does not lag a frame. When the side child is taller than the viewport below the inset, it does not stick (otherwise its bottom could never be reached).
- **T2 Details layouts:** one `SquareCellDetailsLayout { column, strip, compact }` parameter on the existing widgets, not three copies.
- **T3 Strip pairs** are two equal halves with 24 after each value. The kit's `auto` label columns are content-sized; equal halves keep labels aligned without intrinsic measurement (`SquareCellRows` uses `LayoutBuilder`).
- **T4 No reaction to a runtime device time-zone change** (open note from ZOD-SQR-005/010): labels follow it at the next input change. The today mark already reads the zone each minute.
- **T5 Out of scope:** the legend (ZOD-SQR-018, not a dependency) and the Save / Export top-bar actions (they stay disabled). "Matches the screenshot" is judged without the legend. Keyboard selection is ZOD-SQR-011.

## Review Focus

1. A small square (3×3) on desktop: the details are taller than the square panel; nothing is clipped and every row can be tapped and read (Task 2).
2. Rotating a tablet or resizing across 700 / 1100: the selection, a half-typed anchor, the "Show up to today" message and the sideways scroll survive (Task 3).
3. Size 61 at every width, double text size, Hebrew: no overflow and no horizontal page scroll (Task 3).
4. A short desktop-width view (a large phone or small tablet on its side, ≥ 1100 wide): the details are not stuck with their bottom out of reach (Task 2).
5. Leaving `/square` and coming back: the screen state is kept and no timer is left running (Task 4).

## File structure

| File | Responsibility |
|---|---|
| `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (modify) | Three tokens |
| `packages/feature_square/lib/src/details/square_cell_details_parts.dart`, `square_cell_details.dart` (modify) | The three details layouts |
| `packages/feature_square/lib/src/layout/square_sticky_row.dart` (create) | Main column plus sticky end column |
| `packages/feature_square/lib/src/square_screen.dart` (create) | The screen: scroll view and breakpoint arrangement |
| `packages/feature_square/lib/feature_square.dart` (modify) | Export `SquareScreen` |
| `apps/astro_mobile/pubspec.yaml`, `lib/src/navigation/app_router.dart` (modify) | Mount the screen at `/square` |

Run tests one package at a time (`flutter test` inside the package, with the SDK the project pins; see the FVM launcher note: confirm a failing run exits non-zero).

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
  // label bottom <= number top; number font size == 38.
testWidgets('every layout fits at double text size', ...)
  // strip at 652 and compact at 356, cell 3721 at size 61, both locales:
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
class SquareStickyRow extends ... {
  const SquareStickyRow({
    Key? key,
    required Widget main,
    required Widget side,
    required double sideWidth,
    required double gap,
    required double topInset, // where the side stops, from the viewport's top
  });
}
```

**Behavior:** `main` gets a tight width `W - sideWidth - gap`, `side` a tight width `sideWidth`, both unbounded height; the row's height is the taller one. `main` is at the start and `side` at the end of the ambient `Directionality`. With an enclosing vertical `Scrollable`, the side is offset down by

```
dy = 0                                              if side.height > viewport - topInset
dy = clamp(pixels + topInset - rowTop, 0, height - side.height)   otherwise
```

where `rowTop` is `RenderAbstractViewport.of(this).getOffsetToReveal(this, 0).offset` and `viewport` is `position.viewportDimension`. One function computes `dy` for paint, hit testing and `applyPaintTransform`. The render object listens to the position (repaint and semantics update) from `attach` to `detach`. Without a `Scrollable`, `dy` is 0.

- [ ] **Step 1: Write the failing tests** (a `SingleChildScrollView` in a 1200×800 view; boxes of fixed heights; `topInset: 84`):

```dart
'places main at the start and side at the end, both directions'
  // ltr: main.left == 0, side.right == 1200, side.width == 360, main.width == 820 (gap 20)
  // rtl: mirrored
'holds the side at the inset while the page scrolls'
  // spacer 200, main 2000, side 500; jumpTo(600) -> side top == 84
'releases the side at the row end'
  // jumpTo(max) -> side bottom == main bottom
'does not move before the row reaches the inset'
  // jumpTo(50) -> side top == 150
'a side taller than the main sets the height and does not move'   // Review Focus 1
  // main 200, side 700 -> row height 700, side bottom == row bottom at max scroll
'a side taller than the view does not stick'                      // Review Focus 4
  // view 1200×400, side 500, main 2000: jumpTo(600) -> side top == 200 - 600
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
- Body, desktop: `SquareStickyRow(main: square, side: SquareCellDetails(layout: column), sideWidth: squareDetailsColumn, gap: panelGap, topInset: padding.top + panelGap)`.
- Body, tablet and phone: a column of a details slot and the square panel. The slot holds the details (`strip` / `compact`) with `panelGap` below when a cell is selected, else nothing; the screen watches only `squareStateProvider.select((s) => s.selectedCell != null)`.
- `GlobalKey`s, created once in the state, on the controls panel, the square panel and the details, so a breakpoint change moves them.
- The state owns one `SquareScrollerController`, given to both `SquareScroller(controller:)` and `SquareControlsPanel(onReveal: controller.reveal)`.

- [ ] **Step 1: Write the failing tests** with `pumpSquare`, `squareOverrides`, `loadCellFonts`; views 390×844, 834×1194, 1194×834, 1440×900; `MediaQuery` top padding 64 where the sticky inset matters (`tester.view.padding`).

```dart
'phone: controls, details, square, one under the other'
  // select 139; controls.bottom + 16 == details.top; details.bottom + 16 == square.top;
  // all three 390 - 32 wide.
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
  // for each view, en and he, and textScaler 2 at 390: controller.setSize(61), select(3721);
  // takeException() isNull; every horizontal Scrollable is inside SquareScroller or a
  // text field, and the outer Scrollable is vertical with no horizontal ancestor.
'a tap on a cell shows its details'
'Show up to today reveals the cell'
  // anchor 15.4.2026, today 9.11.2026, view 390: tap the button, pumpAndSettle;
  // cell 209's rect centre is inside the view.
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

### Task 4: Mount it in the app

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
  // select a cell, go('/wheel'), go('/square'): still selected
```

In `wheel_route_test.dart`, change 'the other routes still show their stubs' to go to `/saved`.

- [ ] **Step 2: Run** `flutter test test/navigation/square_route_test.dart` in `apps/astro_mobile`. Expected: FAIL (the stub is shown).
- [ ] **Step 3: Implement:** dependency, `flutter pub get`, and `AppRoute.square => const SquareScreen(),`.
- [ ] **Step 4: Run** the whole app suite. Expected: PASS. A test that now mounts the real screen through `appScreenFor` must use `stubRouter` or override the clock and zone.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-020): show the Square screen at /square`

---

### Task 5: Verify, review, device check, record

- [ ] **Step 1:** `dart format --set-exit-if-changed .`, `melos run analyze`, then tests one package at a time: the root architecture tests, `shared_ui`, `feature_square`, `apps/astro_mobile`. All exit 0.
- [ ] **Step 2:** Independent whole-branch code review by a fresh reviewer (`requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 3: Device check on the physical phone**, installing over the existing app only with the owner's approval (no uninstall, no data loss):
  - cell borders at bands and outer edges (SQR-008); `+` / `×` marks and the centre borders at small cells (SQR-014);
  - taps on small cells register; whether the square being pushed down by the first selection is acceptable (SQR-010);
  - sideways swipe, and "Show up to today" landing clear of the top bar (SQR-015);
  - today's mark after midnight or a clock change, and after a return from the background (SQR-009);
  - compass labels (SQR-017); controls row breaks, with the anchor error and message showing (SQR-019);
  - Hebrew: panels mirrored, square left to right (SQR-016); the details rows (SQR-012/013).
- [ ] **Step 4:** Compare host renders at 390, 834, 1194 and 1440 with the screenshots (legend excluded, T5); record differences. Tablet and desktop are **host-verified only**: there is no such device.
- [ ] **Step 5:** Update the task file, `TASKS.md` and `docs/PROGRESS.md`; tick ZOD-SQR-016 criterion 2 and set it Done if the device check passed. Commit, push, open the PR.

## Acceptance criteria mapping

| Criterion | Proven by |
|---|---|
| Each breakpoint matches its screenshot | Task 3 geometry tests; Task 5 steps 3 and 4 |
| Tablet portrait matches D14 | Task 3 'tablet portrait'; P1 |
| The page never scrolls sideways at the largest size | Task 3 'size 61' |
