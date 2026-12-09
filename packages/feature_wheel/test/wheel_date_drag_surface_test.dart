import 'package:astro_core/astro_core.dart' show Body, SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/services.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannSize;

import 'support/drag_harness.dart';
import 'support/fake_port.dart';
import 'support/fake_zone.dart';

final _start = DateTime.utc(2026, 6, 1, 12);
const _day = Duration(days: 1);

final class _Observer extends ProviderObserver {
  int updates = 0;
  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) => updates++;
}

/// Mounts the wheel in change-date mode at [at], with the date field and the
/// positions table beside it over the same provider.
Future<void> pumpDateWheel(
  WidgetTester tester, {
  DateTime? at,
  FakePort? port,
  List<ProviderObserver> observers = const [],
  Locale locale = const Locale('en'),
  LocalTimeZone? zone,
}) async {
  final shared = port ?? FakePort();
  await pumpDragWheel(
    tester,
    port: shared,
    observers: observers,
    locale: locale,
    zone: zone,
    size: const Size(1200, 1600),
    wrap: (screen) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 700, height: 720, child: screen),
        const SizedBox(width: 700, child: WheelTimeField()),
        SizedBox(
          width: 700,
          child: Consumer(
            builder: (context, ref, _) => WheelPositionsTable(
              results: computeWheelPositions(
                shared,
                ref.watch(wheelStateProvider).moment,
              ),
            ),
          ),
        ),
      ],
    ),
  );
  containerOf(tester).read(wheelStateProvider.notifier)
    ..setDragMode(WheelDragMode.changeDate)
    ..setMoment(at ?? _start);
  await tester.pump();
}

DateTime _moment(WidgetTester tester) => wheelState(tester).moment;

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

String _sunRow(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(const ValueKey(Body.sun)),
        matching: find.byType(Text),
      ),
    )
    .map((t) => t.data ?? t.textSpan!.toPlainText())
    .join('|');

const _formatEn =
    'Enter the date and time like 09/11/2026 12:00, in 24-hour time.';

void main() {
  testWidgets('a quarter turn counter-clockwise advances the moment by 90 '
      'days', (tester) async {
    await pumpDateWheel(tester);
    await dragThrough(tester, drawnGeometry(tester), 90, [
      105,
      120,
      135,
      150,
      165,
      180,
    ]);
    expect(_moment(tester), _start.add(_day * 90));
  });

  testWidgets('clockwise goes back', (tester) async {
    await pumpDateWheel(tester);
    await dragThrough(tester, drawnGeometry(tester), 90, [75, 60, 45]);
    expect(_moment(tester), _start.subtract(_day * 45));
  });

  testWidgets('the pointer longitude does not change', (tester) async {
    await pumpDateWheel(tester);
    final before = pointerLongitude(tester);
    await dragThrough(tester, drawnGeometry(tester), 90, [120, 150]);
    expect(pointerLongitude(tester), before);
  });

  testWidgets('the moment changes once per move, not on release', (
    tester,
  ) async {
    final observer = _Observer();
    await pumpDateWheel(tester, observers: [observer]);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    final afterGrab = observer.updates;
    for (var i = 1; i <= 4; i++) {
      await gesture.moveTo(pointAt(g, 90 + 15.0 * i, 0.6));
      await tester.pump();
      expect(observer.updates - afterGrab, i);
    }
    await gesture.up();
  });

  testWidgets('the date field and the positions table follow during the drag', (
    tester,
  ) async {
    await pumpDateWheel(tester);
    final field = _fieldText(tester);
    final sun = _sunRow(tester);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 105, 0.6));
    await gesture.moveTo(pointAt(g, 120, 0.6));
    await tester.pump();
    expect(_fieldText(tester), isNot(field));
    expect(_sunRow(tester), isNot(sun));
    await gesture.up();
  });

  testWidgets('a full turn is 360 days', (tester) async {
    await pumpDateWheel(tester);
    final g = drawnGeometry(tester);
    final angles = [for (var a = 120.0; a <= 450; a += 30) a % 360];
    await dragThrough(tester, g, 90, angles);
    expect(_moment(tester), _start.add(_day * 360));
  });

  testWidgets('a drag pauses playback, and it stays paused after release', (
    tester,
  ) async {
    await pumpDateWheel(tester);
    containerOf(tester).read(wheelStateProvider.notifier).play();
    await tester.pump();
    expect(wheelState(tester).playing, isTrue);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await tester.pump();
    expect(wheelState(tester).playing, isFalse);
    await gesture.moveTo(pointAt(g, 120, 0.6));
    await gesture.up();
    await tester.pump();
    expect(wheelState(tester).playing, isFalse);
  });

  testWidgets('a touch outside the start radius changes nothing and does not '
      'pause', (tester) async {
    await pumpDateWheel(tester);
    containerOf(tester).read(wheelStateProvider.notifier).play();
    await tester.pump();
    final g = drawnGeometry(tester);
    final edge = g.proportions.signBandOuter;
    final outside = pointAt(
      g,
      90,
      (edge * g.radius + ZodiannSize.wheelDragSlop + 6) / g.radius,
    );
    // On the canvas, so the detector sees it and refuses it.
    expect(tester.getRect(find.byType(WheelCanvas)).contains(outside), isTrue);
    final gesture = await tester.startGesture(outside);
    await gesture.moveBy(const Offset(80, 0));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();
    expect(wheelState(tester).playing, isTrue);
    await gesture.up();
    containerOf(tester).read(wheelStateProvider.notifier).pause();
    expect(_moment(tester), _start);
  });

  testWidgets('a second finger does not move the moment', (tester) async {
    await pumpDateWheel(tester);
    final g = drawnGeometry(tester);
    final first = await tester.startGesture(pointAt(g, 90, 0.6));
    final second = await tester.startGesture(pointAt(g, 200, 0.6));
    await second.moveTo(pointAt(g, 260, 0.6));
    await tester.pump();
    expect(_moment(tester), _start);
    await second.up();
    await first.up();
  });

  testWidgets('the dead zone: nothing changes inside it, and the anchor is '
      'taken at the first point outside', (tester) async {
    await pumpDateWheel(tester);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(g.center);
    await gesture.moveBy(Offset(ZodiannSize.wheelDragDeadZone / 2, 0));
    await tester.pump();
    expect(_moment(tester), _start);
    await gesture.moveTo(pointAt(g, 0, 0.6));
    await tester.pump();
    expect(_moment(tester), _start);
    await gesture.moveTo(pointAt(g, 30, 0.6));
    await tester.pump();
    expect(_moment(tester), _start.add(_day * 30));
    await gesture.up();
  });

  testWidgets('switching the mode mid-drag ends the gesture', (tester) async {
    await pumpDateWheel(tester);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 120, 0.6));
    await tester.pump();
    final at = _moment(tester);
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .setDragMode(WheelDragMode.rotateWheel);
    await tester.pump();
    final pointer = pointerLongitude(tester);
    for (final a in [150.0, 180.0]) {
      await gesture.moveTo(pointAt(g, a, 0.6));
      await tester.pump();
    }
    expect(_moment(tester), at);
    expect(pointerLongitude(tester), pointer);
    await gesture.up();
  });

  testWidgets('switching from rotate to change-date mid-drag does not start '
      'moving the date', (tester) async {
    await pumpDateWheel(tester);
    final notifier = containerOf(tester).read(wheelStateProvider.notifier)
      ..setDragMode(WheelDragMode.rotateWheel);
    await tester.pump();
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await gesture.moveTo(pointAt(g, 120, 0.6));
    await tester.pump();
    notifier.setDragMode(WheelDragMode.changeDate);
    await tester.pump();
    for (final a in [150.0, 180.0]) {
      await gesture.moveTo(pointAt(g, a, 0.6));
      await tester.pump();
    }
    expect(_moment(tester), _start);
    await gesture.up();
  });

  testWidgets('a move inside the dead zone adds no update', (tester) async {
    final observer = _Observer();
    await pumpDateWheel(tester, observers: [observer]);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await tester.pump();
    final afterGrab = observer.updates;
    await gesture.moveTo(g.center + const Offset(2, 2));
    await tester.pump();
    expect(observer.updates, afterGrab);
    await gesture.up();
  });

  testWidgets('a finger landing cancels a running snap', (tester) async {
    await pumpDateWheel(tester);
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .snapTo(200, animate: true);
    await tester.pump(const Duration(milliseconds: 100));
    final mid = pointerLongitude(tester);
    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
    await tester.pump(const Duration(milliseconds: 400));
    expect(pointerLongitude(tester), mid);
    await gesture.up();
  });

  group('the date field', () {
    testWidgets('a valid typed date is applied when the finger lands, and the '
        'field then follows the drag', (tester) async {
      await pumpDateWheel(tester);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '10/06/2026 12:00');
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
      await gesture.moveTo(pointAt(g, 100, 0.6));
      await tester.pump();
      final typed = DateTime.utc(2026, 6, 10, 12);
      expect(_moment(tester), typed.add(_day * 10));
      expect(_fieldText(tester), '20/06/2026 12:00');
      await gesture.up();
    });

    testWidgets('an invalid date typed while focused is dropped when the '
        'finger lands', (tester) async {
      await pumpDateWheel(tester);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '99/99/9999');
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
      await gesture.moveTo(pointAt(g, 100, 0.6));
      await tester.pump();
      expect(_fieldText(tester), '11/06/2026 12:00');
      expect(find.text(_formatEn), findsNothing);
      await gesture.up();
    });

    testWidgets('a rejected date with its error row is dropped when the '
        'finger lands', (tester) async {
      await pumpDateWheel(tester);
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '99/99/9999');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text(_formatEn), findsOneWidget);
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
      await gesture.moveTo(pointAt(g, 100, 0.6));
      await tester.pump();
      expect(_fieldText(tester), '11/06/2026 12:00');
      expect(find.text(_formatEn), findsNothing);
      await gesture.up();
    });
  });

  group('the supported range', () {
    testWidgets('the 2100 limit holds and a reverse move leaves it', (
      tester,
    ) async {
      await pumpDateWheel(tester, at: DateTime.utc(2100, 12, 30));
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 0, 0.6));
      for (final a in [30.0, 60.0, 90.0]) {
        await gesture.moveTo(pointAt(g, a, 0.6));
        await tester.pump();
      }
      expect(_moment(tester), SupportedDateRange.end);
      await gesture.moveTo(pointAt(g, 80, 0.6));
      await tester.pump();
      expect(
        _moment(tester)
            .difference(SupportedDateRange.end.subtract(_day * 10))
            .abs(),
        lessThanOrEqualTo(const Duration(microseconds: 1)),
      );
      await gesture.up();
    });

    testWidgets('the 1900 limit holds', (tester) async {
      await pumpDateWheel(tester, at: DateTime.utc(1900, 1, 2));
      final g = drawnGeometry(tester);
      final gesture = await tester.startGesture(pointAt(g, 90, 0.6));
      for (final a in [60.0, 30.0, 0.0]) {
        await gesture.moveTo(pointAt(g, a, 0.6));
        await tester.pump();
      }
      expect(_moment(tester), SupportedDateRange.start);
      await gesture.up();
    });
  });

  testWidgets('a drag across a clock change moves absolute time and the shown '
      'hour jumps by one', (tester) async {
    await pumpDateWheel(
      tester,
      at: DateTime.utc(2026, 3, 26, 12),
      zone: RuleZone.israel2026(),
    );
    expect(_fieldText(tester), '26/03/2026 14:00');
    final g = drawnGeometry(tester);
    await dragThrough(tester, g, 90, [100, 110, 114]);
    expect(
      _moment(tester),
      DateTime.utc(2026, 3, 26, 12).add(const Duration(hours: 24 * 24)),
    );
    expect(_fieldText(tester), '19/04/2026 15:00');
  });

  testWidgets('Hebrew turns the date the same way', (tester) async {
    await pumpDateWheel(tester, locale: const Locale('he'));
    await dragThrough(tester, drawnGeometry(tester), 90, [105, 120]);
    expect(_moment(tester), _start.add(_day * 30));
  });
}
