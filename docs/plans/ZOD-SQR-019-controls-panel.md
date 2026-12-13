# ZOD-SQR-019 Controls Panel and Summary Row Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One exported `SquareControlsPanel` that lays out Mode, Anchor, Size, Cells and "Show up to today / now" in one wrapping row, with the summary row under a rule (SQ-10, MASTER §8.1).

**Architecture:** The five controls already exist in `feature_square`. This task composes them and fixes what stops them composing: `SquareSizeField` and `SquareShowTodayButton` each occupy one rigid box, so each gains an optional `arrange` callback that hands its two parts to the parent while the state stays in the one widget. Without `arrange` both lay out as today. ZOD-SQR-020 mounts the panel, so nothing in `apps/` changes.

**Tech Stack:** Flutter 3.50.0, `flutter_riverpod`, `shared_ui` (`ZodiannPanel`, tokens), widget tests.

**Spec:** `assets/zodiann-specification.md` SQ-5, SQ-6, SQ-10, L-4; `docs/development/gann-square/ZOD-SQR-019-build-the-controls-panel-layout-and-summary-row.md`; `design-reference/zodiann/MASTER.md` §8.1; `design-reference/zodiann/_source/square.html` lines 101 to 117 and its `.controls` / `.cells-line` CSS; screens `02-square-of-nine_dates_desktop_en_dark.png`, `responsive/tablet/*tablet-landscape*`, `*_tablet_*`, `responsive/mobile/square-of-nine_*`.

## Global Constraints

- Controls row: column gap `s6` (24), row gap `s4` (16), items aligned to the bottom; padding 16 top and bottom, 20 at the sides (phone: 16 all round).
- Summary row: a 1 px `lineSoft` rule across the panel, then padding 10 top and bottom, `s5` at the sides (phone `s4`), gap `s5`, items centred.
- Phone (`ZodiannLayout.phone`): every control is its own full-width line; the Cells input stays 92 wide at the start edge.
- The summary shows the actual count, the dimensions, the Today tag and **today's** cell number. It does not show the selected cell.
- No numeric layout literals outside `packages/shared_ui/lib/src/theme/tokens/` (`test/architecture/no_magic_dimensions_test.dart`). No new strings. No new provider (ARCH-3).
- Pinned SDK by path: `"$HOME/fvm/versions/3.50.0/bin/flutter"` and `.../dart`, not `fvm.bat`. One package at a time.
- Execution: sequential (`executing-plans`). Task 2 uses the `arrange` interfaces of Task 1, Task 3 tests the panel of Task 2 and they share files, so no work is independent.

## Decisions

- **D1. Size and Cells are two row items.** The kit has them as separate `.controls` children, and the tablet-landscape screenshot breaks the row between them. `SquareSizeField(arrange: (size, cells) => …)`; both parts share a `TapRegion` `groupId`, so a tap on one does not blur the other.
- **D2. The "Show up to" button and its banner are two row items.** `SquareShowTodayButton(arrange: (button, banner) => …)`. The button is content-wide (full width on a phone). The banner, when shown, is a full-width line after all the controls, so the banner does not move the button. Neither the kit nor the screenshots draw the banner, so this position is a choice. (A Cells error, as in SQR-003, gives the Cells item a full line and so can move the button down.)
- **D3. Numbers mode leaves Anchor and the button out of the row**, rather than adding their empty boxes, which would still take a gap. Every row item has a stable `ValueKey`, so leaving one out does not recreate the others' state.
- **D4. Visible boxes line up.** The segmented control and the button sit in 44 px touch slots around a 40 px box; the text field has no slot. So the two segmented fields use the 4 px label gap (`ZodiannSize.stepLabelGap`), and the Anchor and Cells text fields get 2 px below (new `ZodiannSize.fieldSlotInset`). Labels then share one line and the boxes share one centre line, as drawn.
- **D5. New token `ZodiannSize.summaryRowPaddingBlock` = 10** (`square.html` `.cells-line` `padding: 10px`).
- **D6. Screen reader:** the panel wraps `SquareTodaySummary` in `MergeSemantics`, so "Today, Cell 209" is one stop. The number text becomes its own semantics node, or the merged reading puts it before the tag.
- **D7. The panel takes `onReveal`** and passes it to the button. It needs a `SquareTodayHost` above it and mounts none.

## Review Focus

- A valid anchor or Cells count is typed and the user taps another control: it is applied, as before; a tap on the Size control does not apply a Cells count (Cells: Task 2; anchor: the existing SQR-002 tests).
- Text scale 2.0 at 320 px, in Hebrew, with the Cells error and the banner showing: no overflow, no overlap (Task 3).
- A mode round trip with a Cells error showing: the field keeps its state (Task 3).
- The row's order and edge in Hebrew (Task 3; the check ZOD-SQR-016 left to this task).

## Files

| File | Change |
|---|---|
| `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` | two tokens; widen the `stepLabelGap` doc |
| `packages/feature_square/lib/src/controls/square_size_field.dart` | `arrange`; grouped `TapRegion`s; label gap |
| `packages/feature_square/lib/src/controls/square_show_today_button.dart` | `arrange` |
| `packages/feature_square/lib/src/controls/square_mode_field.dart` | label gap; doc |
| `packages/feature_square/lib/src/controls/square_anchor_field.dart` | 2 px below the field when the button is beside it |
| `packages/feature_square/lib/src/controls/square_cells_summary.dart` | doc comment |
| `packages/feature_square/lib/src/controls/square_controls_panel.dart` | new |
| `packages/feature_square/lib/src/today/square_today_summary.dart` | the number is its own semantics node |
| `packages/feature_square/test/square_mode_field_test.dart`, `square_anchor_field_test.dart` | two geometry expectations change (D4) |
| `packages/shared_ui/test/theme/dimensions_test.dart` | pin the two tokens |
| `packages/feature_square/lib/feature_square.dart` | export |
| `packages/feature_square/test/square_controls_panel_test.dart` | new |
| task file, `TASKS.md`, `PROGRESS.md`, SQR-003 and SQR-020 task Notes | records, after verification |

---

### Task 1: the two `arrange` hooks

**Files:** `square_size_field.dart`, `square_show_today_button.dart`; test `square_controls_panel_test.dart`.

**Interfaces produced:**
- `SquareSizeField({Key? key, Widget Function(Widget size, Widget cells)? arrange})`
- `SquareShowTodayButton({Key? key, ValueChanged<int>? onReveal, Widget Function(Widget? button, Widget? banner)? arrange})`. In numbers mode `arrange(null, null)`.

- [ ] **Step 1: write the failing tests**

```dart
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

List<Override> _overrides() => squareOverrides(
  FakeClock(DateTime.utc(2026, 11, 9, 12)),
  zone: _zone,
);

void main() {
  setUpAll(loadCellFonts);

  testWidgets('arrange gets Size and Cells as separate parts', (tester) async {
    await pumpSquare(
      tester,
      SquareSizeField(
        arrange: (size, cells) =>
            Column(mainAxisSize: MainAxisSize.min, children: [cells, size]),
      ),
      overrides: _overrides(),
    );
    final cells = tester.getTopLeft(find.byType(ZodiannTextField)).dy;
    final size = tester
        .getTopLeft(find.byType(ZodiannSegmentedControl<SquareSizeChoice>))
        .dy;
    expect(cells, lessThan(size));
  });

  testWidgets('arrange gets the button, and no button in numbers mode', (
    tester,
  ) async {
    Widget? got;
    await pumpSquare(
      tester,
      SquareShowTodayButton(
        arrange: (button, banner) {
          got = button;
          return button ?? const SizedBox.shrink();
        },
      ),
      overrides: _overrides(),
    );
    expect(got, isNotNull);
    ProviderScope.containerOf(tester.element(find.byType(SquareShowTodayButton)))
        .read(squareStateProvider.notifier)
        .setMode(SquareMode.numbers);
    await tester.pump();
    expect(got, isNull);
  });
}
```

- [ ] **Step 2: run, expect a compile failure** (`No named parameter with the name 'arrange'`).

Run, in `packages/feature_square`: `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/square_controls_panel_test.dart`

- [ ] **Step 3: `SquareSizeField`.** Add the constructor parameter and field:

```dart
  const SquareSizeField({super.key, this.arrange});

  /// Places the Size control and the Cells field in the parent's layout; the
  /// default is a wrapping row of the two.
  final Widget Function(Widget size, Widget cells)? arrange;
```

In `build`, remove the single outer `TapRegion`. Build the two parts inside the `LayoutBuilder`, each in its own grouped region (the existing `Column` and `SizedBox`, unchanged except `spacing: ZodiannSize.stepLabelGap` in the `Column`):

```dart
    Widget grouped(Widget child) => TapRegion(
      groupId: this,
      onTapOutside: (_) => _focus.unfocus(),
      child: child,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeControl = grouped(Column(/* as now */));
        final cellsField = grouped(SizedBox(/* as now */));
        return widget.arrange?.call(sizeControl, cellsField) ??
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.start,
              spacing: ZodiannSpace.s4,
              runSpacing: ZodiannSpace.s2,
              children: [sizeControl, cellsField],
            );
      },
    );
```

Change the class doc's last sentence to "`SquareControlsPanel` places the two parts itself (`arrange`)."

- [ ] **Step 4: `SquareShowTodayButton`.** Add the parameter the same way:

```dart
  /// Places the button and its message in the parent's layout (both null in
  /// numbers mode; the message is null while there is none). The default is
  /// a column of the two.
  final Widget Function(Widget? button, Widget? banner)? arrange;
```

Replace the numbers-mode early return and the final `Column`:

```dart
    if (s.mode == SquareMode.numbers) {
      return widget.arrange?.call(null, null) ?? const SizedBox.shrink();
    }
    // … unchanged …
    final button = ZodiannButton(/* as now */);
    final arrange = widget.arrange;
    if (arrange != null) return arrange(button, banner);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: button),
        if (banner != null) ...[
          const SizedBox(height: ZodiannSpace.s3),
          banner,
        ],
      ],
    );
```

In the button's class doc, replace "a banner under the button says so" with "a banner says so (under the button, unless `arrange` places it elsewhere)".

- [ ] **Step 5: run the new file and the package's existing control tests; expect all pass.**

`"$HOME/fvm/versions/3.50.0/bin/flutter" test test/square_controls_panel_test.dart test/square_size_field_test.dart test/square_show_today_button_test.dart test/square_mirroring_test.dart`

- [ ] **Step 6: commit** `feat(ZOD-SQR-019): let a parent place the parts of Size and Show up to today`

### Task 2: the panel

**Files:** new `square_controls_panel.dart`; tokens and `dimensions_test.dart`; `square_mode_field.dart`, `square_anchor_field.dart`, `square_cells_summary.dart`, `square_today_summary.dart`, `feature_square.dart`; test file, `square_mode_field_test.dart`, `square_anchor_field_test.dart`.

**Interfaces produced:** `SquareControlsPanel({Key? key, ValueChanged<int>? onReveal})`; row items keyed `ValueKey('square-controls-<mode|anchor|size|cells|show|banner>')`.

- [ ] **Step 1: add the failing layout tests** (helpers above `main`, tests inside it):

```dart
const _names = ['mode', 'anchor', 'size', 'cells', 'show', 'banner'];

Finder _item(String name) => find.byKey(ValueKey('square-controls-$name'));

/// Mounts the panel as the screen will: a view [view] wide, the panel inside
/// the screen's gutters.
Future<void> _pumpPanel(
  WidgetTester tester, {
  required double view,
  Locale locale = const Locale('en'),
  SquareMode mode = SquareMode.dates,
  ValueChanged<int>? onReveal,
}) async {
  final gutter = view < ZodiannBreakpoints.tablet
      ? ZodiannSpace.s4
      : ZodiannSpace.s6;
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: SizedBox(
        width: view - 2 * gutter,
        child: SquareControlsPanel(onReveal: onReveal),
      ),
    ),
    size: Size(view, 4000),
    locale: locale,
    overrides: _overrides(),
  );
  _controller(tester)
    ..setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone))
    ..setMode(mode);
  await tester.pumpAndSettle();
}

SquareController _controller(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(SquareControlsPanel)),
).read(squareStateProvider.notifier);

/// The names of the items on each line, top to bottom.
List<List<String>> _lines(WidgetTester tester) {
  final lines = <double, List<String>>{};
  for (final name in _names) {
    if (_item(name).evaluate().isEmpty) continue;
    lines.putIfAbsent(tester.getRect(_item(name)).bottom, () => []).add(name);
  }
  return [for (final y in lines.keys.toList()..sort()) lines[y]!];
}
```

```dart
  testWidgets('the rows break as the screenshots draw them', (tester) async {
    await _pumpPanel(tester, view: 1440);
    expect(_lines(tester), [
      ['mode', 'anchor', 'size', 'cells', 'show'],
    ]);
    await _pumpPanel(tester, view: 1194);
    expect(_lines(tester), [
      ['mode', 'anchor', 'size'],
      ['cells', 'show'],
    ]);
    await _pumpPanel(tester, view: 834, mode: SquareMode.numbers);
    expect(_lines(tester), [
      ['mode', 'size', 'cells'],
    ]);
    await _pumpPanel(tester, view: 390, mode: SquareMode.datetime);
    expect(_lines(tester), [
      ['mode'], ['anchor'], ['size'], ['cells'], ['show'],
    ]);
  });

  testWidgets('the labels and the drawn boxes line up', (tester) async {
    await _pumpPanel(tester, view: 1440);
    final labelTops = [
      for (final label in ['Mode', 'Anchor', 'Size', 'Cells'])
        tester.getTopLeft(find.text(label)).dy,
    ];
    for (final top in labelTops) {
      expect(top, moreOrLessEquals(labelTops.first, epsilon: 0.5));
    }
    final centres = [
      tester.getCenter(find.text('Dates')).dy,
      tester.getCenter(find.byType(EditableText).first).dy,
      tester.getCenter(find.text('Anchor to today')).dy,
      tester.getCenter(find.text('13×13')).dy,
      tester.getCenter(find.byType(EditableText).last).dy,
      tester.getCenter(find.text('Show up to today')).dy,
    ];
    for (final centre in centres) {
      expect(centre, moreOrLessEquals(centres.first, epsilon: 1));
    }
  });

  testWidgets('the row has the kit gaps and padding', (tester) async {
    await _pumpPanel(tester, view: 1440);
    final panel = tester.getRect(find.byType(ZodiannPanel));
    final mode = tester.getRect(_item('mode'));
    final anchor = tester.getRect(_item('anchor'));
    expect(anchor.left - mode.right, ZodiannSpace.s6);
    // Panel padding sits inside the 1 px border.
    expect(mode.left - panel.left, ZodiannSize.hairline + ZodiannSpace.s5);
    await _pumpPanel(tester, view: 1440, mode: SquareMode.numbers);
    expect(
      tester.getRect(_item('size')).left - tester.getRect(_item('mode')).right,
      ZodiannSpace.s6,
    );
  });

  testWidgets('anchor and Show up to are there in date modes only', (
    tester,
  ) async {
    for (final (mode, label) in [
      (SquareMode.numbers, null),
      (SquareMode.dates, 'Show up to today'),
      (SquareMode.datetime, 'Show up to now'),
    ]) {
      await _pumpPanel(tester, view: 1440, mode: mode);
      final shown = label == null ? findsNothing : findsOneWidget;
      expect(_item('anchor'), shown, reason: mode.name);
      expect(_item('show'), shown, reason: mode.name);
      if (label != null) expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('the summary row is under the controls and reads as one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pumpPanel(tester, view: 1440);
    final summary = find.byType(SquareCellsSummary);
    expect(find.text('289 cells, 17 × 17'), findsOneWidget);
    expect(
      tester.getTopLeft(summary).dy,
      greaterThan(tester.getRect(_item('mode')).bottom),
    );
    var node = tester.getSemantics(find.text('Cell 209'));
    while (node.isMergedIntoParent) {
      node = node.parent!;
    }
    expect(node.getSemanticsData().label, 'Today\nCell 209');
    handle.dispose();
  });

  testWidgets('a typed count is applied by a tap outside, not by one on Size', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).selectCustomSize();
    await tester.pump();
    final cells = find.byType(EditableText).last;
    await tester.enterText(cells, '290');
    await tester.tap(find.text('Custom'));
    await tester.pump();
    expect(tester.widget<EditableText>(cells).focusNode.hasFocus, isTrue);
    expect(find.text('289 cells, 17 × 17'), findsOneWidget);
    await tester.tap(find.text('Mode'));
    await tester.pump();
    expect(find.text('361 cells, 19 × 19'), findsOneWidget);
  });

  testWidgets('the row and the summary have the kit padding and rule', (
    tester,
  ) async {
    for (final (view, side) in [
      (1194.0, ZodiannSpace.s5),
      (390.0, ZodiannSpace.s4),
    ]) {
      await _pumpPanel(tester, view: view);
      final panel = tester.getRect(find.byType(ZodiannPanel));
      final rule = tester.getRect(
        find.byKey(const ValueKey('square-controls-rule')),
      );
      final mode = tester.getRect(_item('mode'));
      final show = tester.getRect(_item('show'));
      final count = tester.getRect(find.byType(SquareCellsSummary));
      final tag = tester.getRect(find.byType(ZodiannTag));
      expect(mode.top - panel.top, ZodiannSize.hairline + ZodiannSpace.s4);
      expect(mode.left - panel.left, ZodiannSize.hairline + side);
      final second = view < ZodiannBreakpoints.tablet ? 'anchor' : 'cells';
      expect(tester.getRect(_item(second)).top - mode.bottom, ZodiannSpace.s4);
      expect(rule.top - show.bottom, ZodiannSpace.s4);
      expect(rule.height, ZodiannSize.hairline);
      expect(rule.width, panel.width - 2 * ZodiannSize.hairline);
      expect(count.left - panel.left, ZodiannSize.hairline + side);
      expect(tag.left - count.right, ZodiannSpace.s5);
      expect(tag.top - rule.bottom, ZodiannSize.summaryRowPaddingBlock);
      expect(
        panel.bottom - ZodiannSize.hairline - tag.bottom,
        ZodiannSize.summaryRowPaddingBlock,
      );
    }
  });

  testWidgets('phone: full-width button, 92 wide Cells input at the start', (
    tester,
  ) async {
    for (final locale in const [Locale('en'), Locale('he')]) {
      await _pumpPanel(tester, view: 390, locale: locale);
      final line = tester.getRect(_item('mode'));
      final button = tester.getRect(
        find.descendant(
          of: _item('show'),
          matching: find.byType(ZodiannButton),
        ),
      );
      final box = tester.getRect(
        find.byKey(ZodiannTextField.inputBoxKey).last,
      );
      expect(button.width, line.width);
      expect(box.width, 92);
      if (locale.languageCode == 'he') {
        expect(box.right, line.right);
      } else {
        expect(box.left, line.left);
      }
    }
  });

  testWidgets('a press on "Show up to today" reveals today\'s cell', (
    tester,
  ) async {
    int? revealed;
    await _pumpPanel(tester, view: 1440, onReveal: (c) => revealed = c);
    await tester.tap(find.text('Show up to today'));
    await tester.pump();
    expect(revealed, 209);
  });

  testWidgets('the message takes its own line and the button stays', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
    await tester.pump();
    final before = tester.getRect(_item('show'));
    await tester.tap(find.text('Show up to today'));
    await tester.pump();
    expect(tester.getRect(_item('show')), before);
    final banner = tester.getRect(_item('banner'));
    expect(banner.top, greaterThan(before.bottom));
    expect(banner.left, tester.getRect(_item('mode')).left);
  });
```

- [ ] **Step 2: run; expect a compile failure** (`SquareControlsPanel` and `ZodiannSize.summaryRowPaddingBlock` are not defined).

- [ ] **Step 3: tokens.** In `ZodiannSize`:

```dart
  /// The space a 40 px control's 44 px touch slot leaves below its box; a
  /// text field has no slot and pads by this to line up with one (ZOD-SQR-019).
  static const double fieldSlotInset = (minTouchTarget - control) / 2;

  /// The Square summary row's padding above and below (square.html `.cells-line`
  /// `padding: 10px`).
  static const double summaryRowPaddingBlock = 10.0;
```

Add "The Square's segmented fields use it too (ZOD-SQR-019)." to the `stepLabelGap` doc. In `packages/shared_ui/test/theme/dimensions_test.dart`, add `expect(ZodiannSize.fieldSlotInset, 2);` and `expect(ZodiannSize.summaryRowPaddingBlock, 10);`.

In `square_today_summary.dart`, wrap the number `Text` in `Semantics(container: true, child: …)`, so the merged reading is the tag first, then the number; in its class doc replace "ZOD-SQR-019 places it." with "`SquareControlsPanel` places it.".

In `square_mode_field_test.dart`, the label gap expectation becomes `ZodiannSize.stepLabelGap`; rename that test to "the label sits above the control's slot, the step label gap away". In `square_anchor_field_test.dart`, `expect(button.bottom, field.bottom);` becomes `expect(button.bottom, field.bottom + ZodiannSize.fieldSlotInset);`; rename "bottoms aligned" to "drawn boxes aligned".

- [ ] **Step 4: the fields.** `square_mode_field.dart`: `spacing: ZodiannSize.stepLabelGap`, and in the class doc replace "the row's own wrapping is ZOD-SQR-019" with "`SquareControlsPanel` places it". `square_anchor_field.dart`: in the beside (`Row`) branch only, wrap the field in the slot padding, both in the `Expanded` and the `SizedBox` case:

```dart
          final aligned = Padding(
            padding: const EdgeInsets.only(bottom: ZodiannSize.fieldSlotInset),
            child: KeyedSubtree(key: _fieldKey, child: field),
          );
```

(import `ZodiannSize`). `square_cells_summary.dart`: replace the second paragraph of the class doc with:

```dart
/// It rebuilds only when the size changes. `SquareControlsPanel` draws the
/// rule above it and places `SquareTodaySummary` (today's cell) beside it.
```

- [ ] **Step 5: the panel.** `square_controls_panel.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLayout,
        ZodiannPanel,
        ZodiannSize,
        ZodiannSpace,
        ZodiannSurfaces;

import '../state/square_state.dart';
import '../today/square_today_summary.dart';
import 'square_anchor_field.dart';
import 'square_cells_summary.dart';
import 'square_mode_field.dart';
import 'square_show_today_button.dart';
import 'square_size_field.dart';

/// The Square screen's controls panel (MASTER §8.1, ZOD-SQR-019): Mode,
/// Anchor, Size, Cells and "Show up to today / now" in one wrapping row, then
/// a rule and the summary row. Anchor and the button are there in the date
/// modes only. On a phone every control takes a line of its own.
///
/// It needs a `SquareTodayHost` above it (ZOD-SQR-009).
class SquareControlsPanel extends ConsumerWidget {
  /// The panel.
  const SquareControlsPanel({super.key, this.onReveal});

  /// Passed to `SquareShowTodayButton.onReveal`.
  final ValueChanged<int>? onReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ZodiannLayout.of(context) == ZodiannLayout.phone;
    final dated = ref.watch(
      squareStateProvider.select((s) => s.mode != SquareMode.numbers),
    );
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final side = phone ? ZodiannSpace.s4 : ZodiannSpace.s5;

    // Keyed, so a mode without an anchor does not recreate its neighbours.
    Widget item(String name, Widget child) => SizedBox(
      key: ValueKey('square-controls-$name'),
      width: phone ? double.infinity : null,
      child: child,
    );
    // A text field beside controls that sit in touch slots.
    Widget aligned(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: ZodiannSize.fieldSlotInset),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: child,
      ),
    );

    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: ZodiannSpace.s4,
              horizontal: side,
            ),
            child: SquareSizeField(
              arrange: (size, cells) => SquareShowTodayButton(
                onReveal: onReveal,
                arrange: (button, banner) => Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: ZodiannSpace.s6,
                  runSpacing: ZodiannSpace.s4,
                  children: [
                    item('mode', const SquareModeField()),
                    if (dated) item('anchor', const SquareAnchorField()),
                    item('size', size),
                    item('cells', aligned(cells)),
                    if (button != null) item('show', button),
                    if (banner != null)
                      SizedBox(
                        key: const ValueKey('square-controls-banner'),
                        width: double.infinity,
                        child: banner,
                      ),
                  ],
                ),
              ),
            ),
          ),
          ColoredBox(
            key: const ValueKey('square-controls-rule'),
            color: surfaces.lineSoft,
            child: const SizedBox(height: ZodiannSize.hairline),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: ZodiannSize.summaryRowPaddingBlock,
              horizontal: side,
            ),
            child: const Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ZodiannSpace.s5,
              children: [
                SquareCellsSummary(),
                MergeSemantics(child: SquareTodaySummary()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

Add `export 'src/controls/square_controls_panel.dart';` to `feature_square.dart`.

- [ ] **Step 6: run the new file and the controls' tests; expect all pass.**

`"$HOME/fvm/versions/3.50.0/bin/flutter" test test/square_controls_panel_test.dart test/square_mode_field_test.dart test/square_anchor_field_test.dart test/square_size_field_test.dart test/square_show_today_button_test.dart test/square_mirroring_test.dart test/today`

And in `packages/shared_ui`: `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/theme/dimensions_test.dart`. If a row breaks differently from a screenshot, stop and report the measured item and panel widths to the user before going on; do not change the expectation or a gap to make it pass. (At 1194 the four-item first line overflows by about 16 px, so this is the tightest case.)

- [ ] **Step 7: commit** `feat(ZOD-SQR-019): the controls panel and its summary row`

### Task 3: narrow widths, Hebrew, state

**Files:** test file only; production changes only for a defect it finds, test-first.

- [ ] **Step 1: add the tests**

```dart
  /// Nothing overflows, no two items overlap, and each is inside the panel.
  void expectTidy(WidgetTester tester, String reason) {
    expect(tester.takeException(), isNull, reason: reason);
    final panel = tester.getRect(find.byType(ZodiannPanel));
    final rects = [
      for (final name in _names)
        if (_item(name).evaluate().isNotEmpty) tester.getRect(_item(name)),
    ];
    for (var i = 0; i < rects.length; i++) {
      expect(panel.expandToInclude(rects[i]), panel, reason: reason);
      for (var j = i + 1; j < rects.length; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse, reason: reason);
      }
    }
  }

  testWidgets('wraps without overlap at every width, mode, language and '
      'text size, with the error and the message showing', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final scale in [1.0, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      for (final view in [320.0, 390.0, 700.0, 834.0, 1100.0, 1194.0, 1440.0]) {
        for (final locale in const [Locale('en'), Locale('he')]) {
          for (final mode in SquareMode.values) {
            final reason = '$view $scale $locale ${mode.name}';
            await _pumpPanel(tester, view: view, locale: locale, mode: mode);
            expectTidy(tester, reason);
            final controller = _controller(tester);
            controller.selectCustomSize();
            await tester.pump();
            await tester.enterText(find.byType(EditableText).last, '2');
            await tester.testTextInput.receiveAction(TextInputAction.done);
            if (mode != SquareMode.numbers) {
              controller.setAnchor(
                anchorAtLocalMidnight(2027, 1, 1, _zone),
              );
              await tester.pump();
              await tester.tap(
                find.descendant(
                  of: _item('show'),
                  matching: find.byType(ZodiannButton),
                ),
              );
              await tester.pumpAndSettle();
              expect(_item('banner'), findsOneWidget, reason: reason);
            }
            await tester.pumpAndSettle();
            expectTidy(tester, '$reason, error and message');
          }
        }
      }
    }
  });

  testWidgets('L-4: the row runs from the right in Hebrew', (tester) async {
    for (final (locale, rtl) in [
      (const Locale('en'), false),
      (const Locale('he'), true),
    ]) {
      await _pumpPanel(tester, view: 1440, locale: locale);
      final xs = [
        for (final name in ['mode', 'anchor', 'size', 'cells', 'show'])
          tester.getCenter(_item(name)).dx,
      ];
      final expected = [...xs]..sort();
      expect(xs, rtl ? expected.reversed.toList() : expected, reason: '$locale');
    }
  });

  testWidgets('a mode round trip keeps the Cells field and its error', (
    tester,
  ) async {
    await _pumpPanel(tester, view: 1440);
    _controller(tester).selectCustomSize();
    await tester.pump();
    await tester.enterText(find.byType(EditableText).last, '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final state = tester.state(find.byType(EditableText).last);
    for (final mode in [SquareMode.numbers, SquareMode.dates]) {
      _controller(tester).setMode(mode);
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(EditableText).last), same(state));
      expect(
        find.textContaining('Enter a whole number of cells'),
        findsOneWidget,
      );
    }
  });
```

- [ ] **Step 2: run, and record the file's run time.** Expect pass. A failure is a defect: keep the failing test, fix the production code, run again.

- [ ] **Step 3: prove the key guard bites.** Temporarily remove the `key:` in `item`, run the round-trip test, see it fail, restore the key.

- [ ] **Step 4: commit** `test(ZOD-SQR-019): wrapping, mirroring and state across modes`

### Task 4: review, verification, records

- [ ] **Step 1:** `superpowers:requesting-code-review`: one independent review of the whole branch. Fix Critical and Important findings test-first.
- [ ] **Step 2:** `superpowers:verification-before-completion`, from the repository root, recording exit codes and counts:
  - `PATH="$HOME/fvm/versions/3.50.0/bin:$PATH" "$HOME/fvm/versions/3.50.0/bin/dart" run melos run lint` (format, analyze and the generated-output checks)
  - `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture`
  - `"$HOME/fvm/versions/3.50.0/bin/flutter" test --concurrency=2` in `packages/feature_square`, then in `packages/shared_ui`
- [ ] **Step 3:** records. Task file: tick the criteria with host evidence, status, notes (no device check: nothing mounts the panel until ZOD-SQR-020). This task's own "From ZOD-SQR-003" note and the SQR-003 task note: the panel shows today's cell beside the count, not the selected cell (Implementation Details, MASTER §8.1). SQR-020 notes: mount `SquareControlsPanel(onReveal: controller.reveal)` under the one `SquareTodayHost` with the screen gutters around it; compare it with the screenshots on a device. `TASKS.md`, `PROGRESS.md`. ZOD-SQR-016 criterion 2 stays open for ZOD-SQR-020 (panel order).
- [ ] **Step 4:** commit, push, PR (workflow Section 8).

## Acceptance criteria

| Criterion | Proof |
|---|---|
| Row wraps gracefully without overlapping | Task 3 matrix; Task 2 row-break test |
| Anchor and Show up to today visibility matches SQR-002/004 | Task 2 visibility test |

## Risks

- Row breaks depend on text widths. The tests load the real Plex fonts, and Flutter may measure differently from the browser that drew the screenshots (Task 2 Step 6).
- `SquareSizeField` and `SquareShowTodayButton` gain an optional parameter. No other code uses either widget today; defaults keep their layout.
- No device check is possible until ZOD-SQR-020 mounts the panel.
- CI time: the `Full suite` step has run over its 240 s budget before. Task 3 Step 2 records the new test file's run time; if it is more than a few seconds, run text scale 2.0 at 320 and 390 only.

## Plan review

**Round 1: approve after corrections.** The reviewer ran the planned code on a scratch copy.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The merged Today reading was "Cell 209, Today" and its test failed | Applied: the number is its own node; the test reads the merged node |
| C2 | Critical | Two existing geometry tests break | Applied: both listed and updated in Task 2 |
| I1 | Important | Task 2 ran only the new file | Applied |
| I2 | Important | The round-trip test's text finder matched nothing | Applied |
| I3 | Important | The tap-outside behaviour had no test | Applied |
| I4 | Important | Padding, rule, gaps and phone widths had no test | Applied |
| I5 | Important | `melos run lint` was missing | Applied |
| M1 to M6 | Minor | Test wording, an import, the Cells-error note, token pins, this task's note, a next action for a row mismatch | Applied |

Needs a user decision: none. Not run by the reviewer: the root architecture guards, the full `shared_ui` and app tests (Task 4 runs the first two).

**Round 2 (focused): approve.** No Critical or Important finding; all round 1 findings resolved. On a scratch copy with the plan applied: full `feature_square` 507 passed, `test/architecture` 347 passed, lint passed. Six Minor wording and comment notes (M1 to M6), all applied. Open items: none.
