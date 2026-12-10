# ZOD-SQR-009: Today Cell Computation and Live Update Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The Square screen knows today's cell, keeps it correct as time passes, and shows it in a "Today" tag, updating only the widgets that listen, and only when the number changes.

**Architecture:** A pure function `squareTodayCell` computes the number. A new widget `SquareTodayHost` owns one one-shot timer and a `ValueNotifier<int?>`; it never calls `setState` and writes nothing to the Square's Riverpod state. Consumers (`SquareTodaySummary` now, `SquareCanvas` in ZOD-SQR-020) listen through `ValueListenableBuilder`.

**Tech Stack:** Flutter (pinned in `.fvmrc`), `flutter_riverpod`, `gann_core` (`todayCellInDatesMode`, `nowCellInDateTimeMode`), `shared_ui` (`ZodiannTag`, `ZodiannLocalizations`).

**Spec / design:** `docs/development/gann-square/ZOD-SQR-009-implement-the-today-cell-computation-and-live-update.md`; spec SQ-7, T-GAN-4; `design-reference/zodiann/MASTER.md` §8.1; `_source/square.html` lines 10-11 and 115-116; `_source/kit.js` lines 46, 113, 386-388; `screens/02-square-of-nine_dates_desktop_en_dark.png` ("Today · Cell 209"). The design is in Decisions below.

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`. From the repo root `D` = `.fvm/flutter_sdk/bin/dart`, `F` = `.fvm/flutter_sdk/bin/flutter`; from a package directory prefix `../../`. One package at a time, foreground, `--concurrency=2`; after an interrupted run, run only what is left.
- **ARCH-3:** no new provider and no `ProviderScope`. `test/architecture/square_single_provider_test.dart` stays unchanged.
- **ARCH-5:** the canvas stays one `CustomPaint`; no new paint layer, and no file under `lib/src/canvas/` changes.
- **ARCH-7:** no colour literal in `feature_square/lib`; sizes are named constants.
- **Strings:** every visible string comes from `ZodiannLocalizations` (en and he). Run `F gen-l10n` inside `packages/shared_ui`. A root `pub get` deletes the generated l10n files: restore with `git checkout -- packages/shared_ui/lib/l10n`.
- **Pre-commit gates (last step of each code task):** root `D test test/architecture`, `D run melos run lint`, then `F test --concurrency=2` in `packages/feature_square`.
- **Public repo:** no device ids in any file. Not touched: `design-reference/`, acceptance criteria, `apps/astro_mobile`.
- **Out of scope:** placing the tag and the canvas on a screen (ZOD-SQR-019, 020), the Today tag in cell details (ZOD-SQR-012), the legend (SQR-018).

## Review Focus

1. The phone sleeps overnight and the app returns: the new day's cell shows at once, not up to a minute later. Pinned in T2.
2. Midnight on a clock-change night (including a 00:00 that does not exist): the cell advances exactly once. Pinned in T2.
3. The anchor is minutes in the future (date and time mode): nothing shows, then cell 1 appears when the anchor arrives, with no user action. Pinned in T2.
4. Today is beyond the current square (cell 209 in a 9 × 9): the tag still shows the number; the canvas draws no border. Pinned in T3.
5. The device clock is set back: the cell goes back, or disappears if now is before the anchor. Pinned in T2.

## Decisions

- **D1. One computation.** `squareTodayCell` returns null in numbers mode and before the anchor, else the cell number, however large. `squareShowTodayPlan` calls it, so the button and the mark cannot disagree.
- **D2. The value lives in a widget, not in state.** `SquareTodayHost` holds a `ValueNotifier<int?>`. No provider is added, `SquareState` gains no field, and the timer exists only while the host is mounted. The host's `build` returns an `InheritedWidget` around the same `child` instance, and the notifier's identity never changes, so the host itself rebuilds nothing.
- **D3. No update when unchanged.** `ValueNotifier` ignores an equal value: a tick with the same cell runs no listener and schedules no frame.
- **D4. When it recalculates:** on mount; on a change of mode or anchor (`ref.listenManual` on `select((s) => (s.mode, s.anchor))`); at each minute boundary; when the app is shown again. A size change cannot change the number, so the host ignores it. Selection changes are ignored too.
- **D5. Timer.** One field, one-shot, due at the next whole minute. Every recalculation cancels it before scheduling. A minute tick (rather than a computed midnight or block boundary) is exact for anchors to the minute and needs no DST arithmetic; it also picks up a changed device clock. A changed device zone is expected to come through `DeviceTimeZone`, not verified on a device. No timer in numbers mode.
- **D6. Lifecycle.** `AppLifecycleListener(onHide:, onShow:, onResume:)`. Hide cancels the timer and blocks scheduling. Show and resume call one method that returns early unless hidden, so a return recalculates once and schedules one timer (resume covers detached to resumed, where show does not fire). `initState` seeds the hidden flag from `WidgetsBinding.instance.lifecycleState` (hidden, paused or detached). `inactive` alone changes nothing.
- **D7. One repaint on change.** When the number changes, the listening canvas gets a new `todayCell` and repaints whole, once. The label cache key does not include it, so no label is laid out again.
- **D8. Tag visibility.** The tag shows whenever the number is not null, even beyond the square, as `kit.js` computes `today` without regard to the side. Numbers mode and an anchor after now show nothing (zero size).
- **D9. Layout.** `ZodiannTag(variant: today)`, then 10 px (kit: a space plus 6 px), then "Cell N" in `small`, `text2`, N grouped. A `Wrap`, so large text drops the number to a second line instead of overflowing. The summary row, its rule and the placement are ZOD-SQR-019's.

## Files

Paths under `packages/feature_square/` unless they start with `packages/` or `docs/`.

- Create `lib/src/state/square_today.dart`: `squareTodayCell`, `squareDelayToNextMinute` (pure; no riverpod, no widgets).
- Create `lib/src/today/square_today_host.dart`: `SquareTodayHost`.
- Create `lib/src/today/square_today_summary.dart`: `SquareTodaySummary`.
- Modify `lib/src/state/square_show_today.dart`: use `squareTodayCell`.
- Modify `lib/src/controls/square_cells_summary.dart`: doc comment only.
- Modify `lib/feature_square.dart`: export the three new files.
- Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated `zodiann_localizations*.dart`.
- Modify `test/support/square_harness.dart`: `FakeClock` counts its reads.
- Create `test/state/square_today_test.dart`, `test/today/square_today_host_test.dart`, `test/today/square_today_summary_test.dart`.

---

### Task 1: The today computation

**Files:** Create `lib/src/state/square_today.dart`, `test/state/square_today_test.dart`; modify `lib/src/state/square_show_today.dart`, `lib/feature_square.dart`.

**Interfaces:**
- Consumes: `todayCellInDatesMode(anchor, nowUtc, zone)`, `nowCellInDateTimeMode(anchor, nowUtc, stepHours:)`, `squareStepHours`, `anchorAtLocalMidnight`.
- Produces:
  - `int? squareTodayCell({required SquareMode mode, required OffsetDateTime anchor, required DateTime nowUtc, required LocalTimeZone zone})`
  - `Duration squareDelayToNextMinute(DateTime nowUtc)`: the time to the next whole minute, rounded up to a whole millisecond; at least 1 ms, at most one minute. (The VM `Timer` drops sub-millisecond parts, so an unrounded delay fires early.)

- [ ] **Step 1: Write the failing tests**

```dart
void main() {
  final plus2 = FixedOffsetTimeZone(120);
  final april15 = anchorAtLocalMidnight(2026, 4, 15, plus2);
  final nov9 = DateTime.utc(2026, 11, 9, 12);

  int? cell(SquareMode mode, OffsetDateTime anchor, DateTime now) =>
      squareTodayCell(mode: mode, anchor: anchor, nowUtc: now, zone: plus2);

  test("dates mode: the design's anchor puts 9 Nov 2026 in cell 209", () {
    expect(cell(SquareMode.dates, april15, nov9), 209);
  });

  test('numbers mode has no today', () {
    expect(cell(SquareMode.numbers, april15, nov9), isNull);
  });

  test('an anchor after today has no today', () {
    expect(cell(SquareMode.dates, april15, DateTime.utc(2026, 4, 1)), isNull);
  });

  test('date and time mode: four-hour blocks from the anchor instant', () {
    final anchor = anchorAtInstant(DateTime.utc(2026, 11, 9, 10), plus2);
    int? at(int h, int m) =>
        cell(SquareMode.datetime, anchor, DateTime.utc(2026, 11, 9, h, m));
    expect(at(9, 59), isNull);
    expect(at(10, 0), 1);
    expect(at(13, 59), 1);
    expect(at(14, 0), 2);
  });

  test('a cell beyond the largest square is still returned', () {
    final old = anchorAtLocalMidnight(2000, 1, 1, plus2);
    expect(cell(SquareMode.dates, old, nov9), greaterThan(maxCustomCells));
  });

  test('the delay ends on the next whole minute', () {
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12)),
      const Duration(minutes: 1),
    );
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12, 0, 45)),
      const Duration(seconds: 15),
    );
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12, 0, 59, 999, 999)),
      const Duration(milliseconds: 1),
    );
  });
}
```

- [ ] **Step 2:** `F test --concurrency=2 test/state/square_today_test.dart`; expect compile failures (`squareTodayCell` undefined).
- [ ] **Step 3:** Implement both functions in `square_today.dart` and export it. In `squareShowTodayPlan`, keep the early `SquareShowTodayNotApplicable` for numbers mode and replace the mode switch's two computations with one `squareTodayCell` call.
- [ ] **Step 4:** `F test --concurrency=2 test/state/square_today_test.dart test/state/square_show_today_test.dart test/state/square_show_today_controller_test.dart test/square_show_today_button_test.dart`; expect all pass.
- [ ] **Step 5:** Pre-commit gates, then commit `feat(ZOD-SQR-009): compute today's cell in one place`.

---

### Task 2: `SquareTodayHost`

**Files:** Create `lib/src/today/square_today_host.dart`, `test/today/square_today_host_test.dart`; modify `test/support/square_harness.dart`, `lib/feature_square.dart`.

**Interfaces:**
- Consumes: Task 1's two functions; `squareStateProvider`, `squareClockProvider`, `squareTimeZoneProvider`.
- Produces:
  - `class SquareTodayHost extends ConsumerStatefulWidget { const SquareTodayHost({super.key, required Widget child}); }`
  - `static ValueListenable<int?> SquareTodayHost.of(BuildContext context)`: asserts when no host is above.

- [ ] **Step 1:** In `FakeClock`, add `int reads = 0;` and make `call()` increment it before returning `now`.

- [ ] **Step 2: Write the failing tests**

Shared setup in the test file:

```dart
const _minute = Duration(minutes: 1);
final _plus2 = FixedOffsetTimeZone(120);

/// Counts its builds; sits under the host and listens to nothing.
class _Bystander extends StatelessWidget {
  const _Bystander();
  static int builds = 0;
  @override
  Widget build(BuildContext context) {
    builds++;
    return const SizedBox();
  }
}

late FakeClock _clock;
late List<int?> _seen; // one entry per build of the listener
late ValueListenable<int?> _today;

/// A host over a bystander and one listener; the anchor is [anchor] and the
/// mode [mode]. Resets the counters once the first frame has settled.
Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required DateTime now,
  required OffsetDateTime anchor,
  SquareMode mode = SquareMode.dates,
  LocalTimeZone? zone,
}) async {
  _clock = FakeClock(now);
  _seen = [];
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Bystander(),
          Builder(
            builder: (context) {
              _today = SquareTodayHost.of(context);
              return ValueListenableBuilder<int?>(
                valueListenable: _today,
                builder: (_, cell, _) {
                  _seen.add(cell);
                  return const SizedBox();
                },
              );
            },
          ),
        ],
      ),
    ),
    overrides: squareOverrides(_clock, zone: zone ?? _plus2),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(SquareTodayHost)),
  );
  container.read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setAnchor(anchor);
  await tester.pumpAndSettle();
  _clock.reads = 0;
  _seen.clear();
  _Bystander.builds = 0;
  return container;
}

/// Moves the wall clock and the test's timers together.
Future<void> _advance(WidgetTester tester, Duration d) async {
  _clock.now = _clock.now.add(d);
  await tester.pump(d);
}

void _lifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final s in states) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

const _hide = [AppLifecycleState.inactive, AppLifecycleState.hidden];
const _show = [AppLifecycleState.inactive, AppLifecycleState.resumed];
```

Tests (dates anchor `april15 = anchorAtLocalMidnight(2026, 4, 15, _plus2)`, `now = DateTime.utc(2026, 11, 9, 12)`, so the cell is 209):

| Test name | Arrange and act | Expect |
|---|---|---|
| `starts with today's cell` | `_pump` | `_today.value == 209` |
| `a tick lands on the whole minute` | `now = DateTime.utc(2026, 11, 9, 21, 59, 45)`; `_advance(Duration(seconds: 15))` | `_today.value == 210`; `_clock.reads == 1` |
| `switching between the date modes updates at once` | `setMode(datetime)`, `pump()`; then `setMode(dates)`, `pump()` | 1252, then 209 |
| `a minute with the same cell schedules no frame` | set `_clock.now` one minute on; `await tester.binding.delayed(_minute)` | `_clock.reads == 1`; `tester.binding.hasScheduledFrame` is false; after `pump()`, `_seen` empty and `_Bystander.builds == 0` |
| `at midnight only the listener rebuilds` | `now = DateTime.utc(2026, 11, 9, 21, 59)`; `_advance(_minute)` | `_seen == [210]`; `_Bystander.builds == 0` |
| `an anchor change updates at once` | `setAnchor(anchorAtLocalMidnight(2026, 11, 1, _plus2))`; `pump()` | `_today.value == 9` |
| `a mode change updates at once, and numbers mode reads no clock` | `setMode(numbers)`, `pump()`; reset reads; `_advance(Duration(minutes: 5))`; then `setMode(dates)`, `pump()` | null while in numbers; reads 0 over the five minutes; 209 again |
| `a size or selection change reads the clock not at all` | `setSize(9)`, `select(5)`, `pump()` | reads 0; `_seen` empty |
| `an anchor minutes ahead appears when it arrives` | mode datetime, anchor `anchorAtInstant(DateTime.utc(2026, 11, 9, 12, 2), _plus2)`; `_advance(_minute)` twice | null, null, then 1 |
| `the next block starts after four hours` | mode datetime, anchor at `DateTime.utc(2026, 11, 9, 8, 1)` | value 1; after `_advance(_minute)` value 2 |
| `a clock set back moves the cell back` | `_clock.now = DateTime.utc(2026, 11, 1, 12)`; `await tester.pump(_minute)`; then the same with `DateTime.utc(2026, 4, 1)` | 201, then null |
| `the spring clock change advances the cell once` | zone `DstTestZone()`, anchor `anchorAtLocalMidnight(2026, 3, 20, zone)`, `now = DateTime.utc(2026, 3, 26, 21, 59)` | 7; after `_advance(_minute)` 8; after another, still 8 and `_seen == [8]` |
| `the repeated autumn hour changes nothing until real midnight` | zone `DstTestZone()`, anchor 20 Oct 2026, `now = DateTime.utc(2026, 10, 24, 20, 59)`; `_advance(_minute)`, then `_advance(Duration(hours: 1))` | 5, 5, then 6; `_seen == [6]` |
| `hidden: no ticks` | `_lifecycle(tester, _hide)`; reset reads; `_advance(Duration(minutes: 5))` | reads 0 |
| `shown again: the new day at once` | hide; `_clock.now = DateTime.utc(2026, 11, 10, 12)`; `_lifecycle(tester, _show)`; `pump()` | value 210 with no time advanced; reads 1 |
| `shown without focus: ticks again` | hide; `_clock.now = DateTime.utc(2026, 11, 10, 12)`; reset reads; send `inactive` only; `pump()`; then `_advance(_minute)`; then send `resumed` | value 210 and reads 1 before the minute; reads 2 after it |
| `repeated hide and show leave one timer` | three times: hide, show; also two `setAnchor` changes; reset reads; `_advance(_minute)` | reads 1 |
| `an anchor change while hidden starts no timer` | hide; `setAnchor(...)`; reset reads; `_advance(Duration(minutes: 5))` | reads 0 |
| `inactive alone keeps ticking` | send `inactive`; reset reads; `_advance(_minute)`; send `resumed` | reads 1 after the minute |
| `mounted while hidden starts no timer` | `_lifecycle(tester, _hide)` before `_pump`; `_advance(Duration(minutes: 5))` | reads 0 |
| `resumed from detached ticks again` | send `inactive`, `hidden`, `paused`, `detached`, `resumed`; reset reads; `_advance(_minute)` | reads 1 |
| `removing the host stops the timer` | `await tester.pumpWidget(const SizedBox())`; reset reads; `_advance(Duration(minutes: 5))` | reads 0, and the test ends with no pending timer |

Every test that hides ends by showing again (`_lifecycle(tester, _show)`), so it finishes with frames enabled and the tree is torn down normally. (The binding resets the lifecycle state between tests.)

- [ ] **Step 3:** `F test --concurrency=2 test/today/square_today_host_test.dart`; expect compile failures (`SquareTodayHost` undefined).
- [ ] **Step 4: Implement** `square_today_host.dart`. A private `_SquareTodayScope extends InheritedWidget` carries the notifier (`updateShouldNotify` compares identity). `initState` seeds `_hidden` and creates the lifecycle listener per D6, calls `ref.listenManual` per D4, then `_refresh()`. `dispose` cancels the timer and disposes the listener and the notifier. The whole logic is:

```dart
  void _refresh() {
    _timer?.cancel();
    _timer = null;
    final s = ref.read(squareStateProvider);
    if (s.mode == SquareMode.numbers) {
      _today.value = null;
      return;
    }
    final now = ref.read(squareClockProvider)();
    _today.value = squareTodayCell(
      mode: s.mode,
      anchor: s.anchor,
      nowUtc: now,
      zone: ref.read(squareTimeZoneProvider),
    );
    if (!_hidden) _timer = Timer(squareDelayToNextMinute(now), _refresh);
  }
```

- [ ] **Step 5:** Run the Step 3 command; expect all pass.
- [ ] **Step 6:** Pre-commit gates, then commit `feat(ZOD-SQR-009): keep today's cell current without rebuilding the screen`.

---

### Task 3: The Today tag, and the canvas seam

**Files:** Create `lib/src/today/square_today_summary.dart`, `test/today/square_today_summary_test.dart`; modify `lib/feature_square.dart`, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated l10n.

**Interfaces:**
- Consumes: `SquareTodayHost.of`.
- Produces:
  - `class SquareTodaySummary extends StatelessWidget { const SquareTodaySummary({super.key}); }`, usable only under a `SquareTodayHost`.
  - `ZodiannLocalizations.squareTodayTag` and `squareTodayCellNumber(int cell)`.

- [ ] **Step 1:** Add the strings and run `F gen-l10n` in `packages/shared_ui`.

| Key | en | he | `@` description |
|---|---|---|---|
| `squareTodayTag` | `Today` | `היום` | The tag that marks today's cell, in the Square summary and cell details (kit.js tagToday; ZOD-SQR-009, SQ-7). |
| `squareTodayCellNumber` | `Cell {cell}` | `תא {cell}` | Beside the Today tag: today's cell number (kit.js cell; ZOD-SQR-009, SQ-7). `cell`: `int`, `decimalPattern`. |

- [ ] **Step 2: Write the failing tests.** The file defines `final zone = FixedOffsetTimeZone(120);`. Each test except the last pumps `SquareTodayHost(child: SquareTodaySummary())` through `pumpSquare` with `squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12)), zone: zone)`, then sets the anchor through the container.

| Test name | Arrange | Expect |
|---|---|---|
| `shows the tag and the cell number` | anchor 15 Apr 2026 | `find.text('Today')` and `find.text('Cell 209')`; the `ZodiannTag`'s variant is `ZodiannTagVariant.today` |
| `shows a number beyond the square` | same, `setSize(9)` | `Cell 209` still shown |
| `groups a large number` | anchor `anchorAtLocalMidnight(2024, 2, 14, zone)` (cell 1,000) | `find.text('Cell 1,000')` |
| `follows the anchor and the mode` | anchor 1 Nov, then `setMode(numbers)`, then `setMode(dates)` | `Cell 9`; no `ZodiannTag` and the widget's size is `Size.zero`; `Cell 9` |
| `shows nothing before the anchor` | anchor 1 Dec 2026 | no `ZodiannTag`; size zero |
| `is Hebrew in Hebrew` | `locale: Locale('he')`, anchor 15 Apr | `היום` and `תא 209` |
| `fits a narrow phone at double text size` | wrap in `MediaQuery` with `textScaler: TextScaler.linear(2)` inside a `SizedBox(width: 140)` | `tester.takeException()` is null |
| `feeds the canvas one repaint per change` | host over a `ValueListenableBuilder` that builds a 9 × 9 `SquareCanvas` (mode dates, `stepHours: squareStepHours`, `cellSize: 40`) with `todayCell:` the value, counting its builds; `now = DateTime.utc(2026, 11, 9, 21, 59)`; set the state anchor to `anchorAtLocalMidnight(2026, 11, 9, zone)` and pass the same value and `zone: zone` to the canvas | painter's `todayCell == 1`; after one minute `todayCell == 2`, exactly one more build, and the painter's `labels` is `identical` to the earlier one; a further minute adds no build |

For the last test, read the painter as `square_canvas_test.dart` does (`tester.widget<CustomPaint>(...).painter! as SquarePainter`).

- [ ] **Step 3:** `F test --concurrency=2 test/today/square_today_summary_test.dart`; expect compile failures (`SquareTodaySummary` undefined).
- [ ] **Step 4: Implement** per D8 and D9: a `ValueListenableBuilder<int?>` returning `SizedBox.shrink()` for null, else `Wrap(spacing: _tagGap, crossAxisAlignment: WrapCrossAlignment.center, children: [ZodiannTag(...), Text(...)])`, with `const double _tagGap = 10;`.
- [ ] **Step 5:** Run the Step 3 command; expect all pass. In `square_cells_summary.dart`, change the doc comment's last sentence to: "The rule above it and the selected cell's number beside it are ZOD-SQR-019's, which also places `SquareTodaySummary` (ZOD-SQR-009)."
- [ ] **Step 6:** Pre-commit gates, plus `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2` in `packages/shared_ui`; then commit `feat(ZOD-SQR-009): show the Today tag with today's cell number`.

---

### Task 4: Verify, review, record

- [ ] Verification: `D run melos run lint`; `D run melos run test` (packages one at a time if memory forces it, recording what ran); and for the second acceptance criterion, in `packages/gann_core`, `../../.fvm/flutter_sdk/bin/dart test test/accuracy/t_gan_4_date_mapping_test.dart`. Record exit codes and counts.
- [ ] Independent review of the whole branch by a fresh reviewer (superpowers:requesting-code-review); fix Critical and Important findings test-first.
- [ ] No device check: nothing mounts these widgets until ZOD-SQR-019/020. Say so in the status.
- [ ] Documentation:
  - this task's file: status, notes (including that the number does not depend on the size, so a size change needs no recalculation), criterion ticks only with evidence;
  - ZOD-SQR-019's file: place `SquareTodaySummary` beside `SquareCellsSummary`. It needs a `SquareTodayHost` above it; this task mounts none in `lib/` (only in its tests), ZOD-SQR-020 does;
  - ZOD-SQR-020's file: add ZOD-SQR-009 to Dependencies; ZOD-SQR-020 mounts exactly one `SquareTodayHost` for the screen, above the controls panel, the square and the details panel; wrap only the canvas in a `ValueListenableBuilder` on `SquareTodayHost.of(context)`, using a context below the host (a `Builder` or a child widget), and pass `todayCell`; do not read the value higher up, or the whole screen rebuilds with it;
  - ZOD-SQR-012's file: add ZOD-SQR-009 to Dependencies. The Today tag string already exists as `squareTodayTag` (added by ZOD-SQR-009); do not add a second key; the other five vocabulary strings stay there. The head's Today tag shows when the selected cell equals `SquareTodayHost.of(context).value`, read through a `ValueListenableBuilder` around that tag only; do not compute today again and do not mount a second host;
  - `TASKS.md`; `PROGRESS.md` (including D2 and D5 under Technical Decisions).
- [ ] Commit, push, open the PR, record its link.

## Plan review

### Round 1: needs user decision (no Critical)

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | No host test showed ticks land on the whole minute | Applied: new test row |
| I2 | Important | Dates to date-and-time switch untested | Applied: new test row |
| I3 | Important | Unclear who mounts the one host; SQR-020 does not depend on SQR-009 | Applied: Task 4 hand-off notes |
| M1 | Minor | Sub-millisecond timer delay fires early | Applied: delay rounded up to 1 ms |
| M2 | Minor | Detached to resumed, and mounting while hidden, left the wrong timer state | Applied: D6 and three test rows |
| M3 | Minor | Two tests proved less than their names | Applied |
| M4 | Minor | Canvas test contradicted the shared setup | Applied |
| M5 | Minor | `shared_ui` tests not in Task 3's gates | Applied |
| M6 | Minor | Zone-change pickup stated as fact | Applied: marked unverified |
| M7 | Minor | Stale doc comment; size-change note missing | Applied |
| U1 | Needs user decision | ZOD-SQR-012's file claims the "Today" tag string | Open. The plan assumes ZOD-SQR-009 creates it. The side note (ARB key renamed to `squareTodayCellNumber`) is applied |

### Round 2: needs user decision (no Critical)

| ID | Severity | Finding | Done |
|---|---|---|---|
| I4 | Important | The details-panel Today tag note went to ZOD-SQR-013; ZOD-SQR-012 owns that tag | Applied: one note, in ZOD-SQR-012, with the new dependency |
| I5 | Important | No test failed without `onShow` | Applied: new test row |
| M8 | Minor | Wrong reason given for showing again at a test's end | Applied |
| U1 | Needs user decision | As in round 1; the reviewer recommends naming the key `tagToday`, like its five siblings | Open |

### Open items

- **U1:** ZOD-SQR-012's file claims the "Today" tag string. Either ZOD-SQR-009 creates it (as `squareTodayTag`, as written, or as `tagToday`, matching the other five) and ZOD-SQR-012 reuses it, or ZOD-SQR-012 is done first.
