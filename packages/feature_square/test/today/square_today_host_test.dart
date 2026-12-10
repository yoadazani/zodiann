import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;

import '../support/dst_zone.dart';
import '../support/square_harness.dart';

const _minute = Duration(minutes: 1);
const _fiveMinutes = Duration(minutes: 5);
final _plus2 = FixedOffsetTimeZone(120);

/// The design's anchor: on 9 Nov 2026 today is cell 209.
final _april15 = anchorAtLocalMidnight(2026, 4, 15, _plus2);
DateTime _nov9Noon() => DateTime.utc(2026, 11, 9, 12);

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
  DateTime? now,
  OffsetDateTime? anchor,
  SquareMode mode = SquareMode.dates,
  LocalTimeZone? zone,
}) async {
  _clock = FakeClock(now ?? _nov9Noon());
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
    ..setAnchor(anchor ?? _april15);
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

void main() {
  group('the value', () {
    testWidgets("starts with today's cell", (tester) async {
      await _pump(tester);
      expect(_today.value, 209);
    });

    testWidgets('an anchor change updates at once', (tester) async {
      final container = await _pump(tester);
      container
          .read(squareStateProvider.notifier)
          .setAnchor(anchorAtLocalMidnight(2026, 11, 1, _plus2));
      await tester.pump();
      expect(_today.value, 9);
    });

    testWidgets('switching between the date modes updates at once', (
      tester,
    ) async {
      final container = await _pump(tester);
      final controller = container.read(squareStateProvider.notifier);
      controller.setMode(SquareMode.datetime);
      await tester.pump();
      expect(_today.value, 1252);
      controller.setMode(SquareMode.dates);
      await tester.pump();
      expect(_today.value, 209);
    });

    testWidgets('a mode change updates at once, and numbers mode reads no '
        'clock', (tester) async {
      final container = await _pump(tester);
      final controller = container.read(squareStateProvider.notifier);
      controller.setMode(SquareMode.numbers);
      await tester.pump();
      expect(_today.value, isNull);
      _clock.reads = 0;
      await _advance(tester, _fiveMinutes);
      expect(_clock.reads, 0);
      controller.setMode(SquareMode.dates);
      await tester.pump();
      expect(_today.value, 209);
    });

    testWidgets('a size or selection change reads the clock not at all', (
      tester,
    ) async {
      final container = await _pump(tester);
      container.read(squareStateProvider.notifier)
        ..setSize(9)
        ..select(5);
      await tester.pump();
      expect(_clock.reads, 0);
      expect(_seen, isEmpty);
    });
  });

  group('time passing', () {
    testWidgets('a tick lands on the whole minute', (tester) async {
      await _pump(tester, now: DateTime.utc(2026, 11, 9, 21, 59, 45));
      await _advance(tester, const Duration(seconds: 15));
      expect(_today.value, 210);
      expect(_clock.reads, 1);
    });

    testWidgets('a minute with the same cell schedules no frame', (
      tester,
    ) async {
      await _pump(tester);
      _clock.now = _clock.now.add(_minute);
      await tester.binding.delayed(_minute);
      expect(_clock.reads, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pump();
      expect(_seen, isEmpty);
      expect(_Bystander.builds, 0);
    });

    testWidgets('at midnight only the listener rebuilds', (tester) async {
      await _pump(tester, now: DateTime.utc(2026, 11, 9, 21, 59));
      await _advance(tester, _minute);
      expect(_seen, [210]);
      expect(_Bystander.builds, 0);
    });

    testWidgets('an anchor minutes ahead appears when it arrives', (
      tester,
    ) async {
      await _pump(
        tester,
        mode: SquareMode.datetime,
        anchor: anchorAtInstant(DateTime.utc(2026, 11, 9, 12, 2), _plus2),
      );
      expect(_today.value, isNull);
      await _advance(tester, _minute);
      expect(_today.value, isNull);
      await _advance(tester, _minute);
      expect(_today.value, 1);
    });

    testWidgets('the next block starts after four hours', (tester) async {
      await _pump(
        tester,
        mode: SquareMode.datetime,
        anchor: anchorAtInstant(DateTime.utc(2026, 11, 9, 8, 1), _plus2),
      );
      expect(_today.value, 1);
      await _advance(tester, _minute);
      expect(_today.value, 2);
    });

    testWidgets('a clock set back moves the cell back', (tester) async {
      await _pump(tester);
      _clock.now = DateTime.utc(2026, 11, 1, 12);
      await tester.pump(_minute);
      expect(_today.value, 201);
      _clock.now = DateTime.utc(2026, 4, 1);
      await tester.pump(_minute);
      expect(_today.value, isNull);
    });

    testWidgets('the spring clock change advances the cell once', (
      tester,
    ) async {
      const zone = DstTestZone();
      await _pump(
        tester,
        zone: zone,
        anchor: anchorAtLocalMidnight(2026, 3, 20, zone),
        now: DateTime.utc(2026, 3, 26, 21, 59),
      );
      expect(_today.value, 7);
      await _advance(tester, _minute);
      expect(_today.value, 8);
      await _advance(tester, _minute);
      expect(_today.value, 8);
      expect(_seen, [8]);
    });

    testWidgets('the repeated autumn hour changes nothing until real '
        'midnight', (tester) async {
      const zone = DstTestZone();
      await _pump(
        tester,
        zone: zone,
        anchor: anchorAtLocalMidnight(2026, 10, 20, zone),
        now: DateTime.utc(2026, 10, 24, 20, 59),
      );
      expect(_today.value, 5);
      await _advance(tester, _minute);
      expect(_today.value, 5);
      await _advance(tester, const Duration(hours: 1));
      expect(_today.value, 6);
      expect(_seen, [6]);
    });
  });

  group('lifecycle', () {
    testWidgets('hidden: no ticks', (tester) async {
      await _pump(tester);
      _lifecycle(tester, _hide);
      _clock.reads = 0;
      await _advance(tester, _fiveMinutes);
      expect(_clock.reads, 0);
      _lifecycle(tester, _show);
    });

    testWidgets('shown again: the new day at once', (tester) async {
      await _pump(tester);
      _lifecycle(tester, _hide);
      _clock
        ..now = DateTime.utc(2026, 11, 10, 12)
        ..reads = 0;
      _lifecycle(tester, _show);
      await tester.pump();
      expect(_today.value, 210);
      expect(_clock.reads, 1);
    });

    testWidgets('shown without focus: ticks again', (tester) async {
      await _pump(tester);
      _lifecycle(tester, _hide);
      _clock
        ..now = DateTime.utc(2026, 11, 10, 12)
        ..reads = 0;
      _lifecycle(tester, [AppLifecycleState.inactive]);
      await tester.pump();
      expect(_today.value, 210);
      expect(_clock.reads, 1);
      await _advance(tester, _minute);
      expect(_clock.reads, 2);
      _lifecycle(tester, [AppLifecycleState.resumed]);
    });

    testWidgets('repeated hide and show leave one timer', (tester) async {
      final container = await _pump(tester);
      for (var i = 0; i < 3; i++) {
        _lifecycle(tester, _hide);
        _lifecycle(tester, _show);
      }
      container.read(squareStateProvider.notifier)
        ..setAnchor(anchorAtLocalMidnight(2026, 11, 1, _plus2))
        ..setAnchor(_april15);
      await tester.pump();
      _clock.reads = 0;
      await _advance(tester, _minute);
      expect(_clock.reads, 1);
    });

    testWidgets('an anchor change while hidden starts no timer', (
      tester,
    ) async {
      final container = await _pump(tester);
      _lifecycle(tester, _hide);
      container
          .read(squareStateProvider.notifier)
          .setAnchor(anchorAtLocalMidnight(2026, 11, 1, _plus2));
      _clock.reads = 0;
      await _advance(tester, _fiveMinutes);
      expect(_clock.reads, 0);
      _lifecycle(tester, _show);
    });

    testWidgets('inactive alone keeps ticking', (tester) async {
      await _pump(tester);
      _lifecycle(tester, [AppLifecycleState.inactive]);
      _clock.reads = 0;
      await _advance(tester, _minute);
      expect(_clock.reads, 1);
      _lifecycle(tester, [AppLifecycleState.resumed]);
    });

    testWidgets('mounted while hidden starts no timer', (tester) async {
      _lifecycle(tester, _hide);
      await _pump(tester);
      await _advance(tester, _fiveMinutes);
      expect(_clock.reads, 0);
      _lifecycle(tester, _show);
    });

    testWidgets('resumed from detached ticks again', (tester) async {
      await _pump(tester);
      _lifecycle(tester, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
        AppLifecycleState.resumed,
      ]);
      await tester.pump();
      _clock.reads = 0;
      await _advance(tester, _minute);
      expect(_clock.reads, 1);
    });

    testWidgets('removing the host stops the timer', (tester) async {
      await _pump(tester);
      await tester.pumpWidget(const SizedBox());
      _clock.reads = 0;
      await _advance(tester, _fiveMinutes);
      expect(_clock.reads, 0);
    });
  });
}
