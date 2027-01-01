// ZOD-NFR-017 (R-2): the banner slot on the wheel screen, at each breakpoint.
import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/drag_harness.dart' show drawnGeometry, pointAt;
import '../support/fake_port.dart';
import '../support/screen_harness.dart';

const _phone = Size(390, 844);
const _tablet = Size(900, 1200);
const _desktop = Size(1400, 1000);

const _forecastText =
    "Dates this far ahead use a forecast of ΔT, so the Moon's position is "
    'less accurate.';

Finder get _banners => find.byType(ZodiannBanner);

void main() {
  midDragTests();
  for (final (name, size) in [
    ('phone', _phone),
    ('tablet', _tablet),
    ('desktop', _desktop),
  ]) {
    group('at $name width', () {
      testWidgets('a forecast moment shows the forecast banner', (
        tester,
      ) async {
        await pumpWheelScreen(tester, size: size, deltaTForecast: (_) => true);
        expect(_banners, findsOneWidget);
        expect(find.text(_forecastText), findsOneWidget);
      });

      testWidgets('a normal moment shows no banner', (tester) async {
        await pumpWheelScreen(tester, size: size);
        expect(_banners, findsNothing);
      });

      testWidgets('a position outside the range shows only that banner', (
        tester,
      ) async {
        await pumpWheelScreen(
          tester,
          size: size,
          port: FakePort(failing: {Body.moon}),
          deltaTForecast: (_) => true,
        );
        expect(_banners, findsOneWidget);
        expect(find.text(_forecastText), findsNothing);
        expect(
          find.textContaining('This date is outside the supported range'),
          findsOneWidget,
        );
        // The bounds are the range's ends as the zone's wall clock (UTC+2).
        expect(
          find.textContaining('01/01/1900 02:00 to 01/01/2101 01:59'),
          findsOneWidget,
        );
      });

      testWidgets('missing data shows the data-unavailable banner', (
        tester,
      ) async {
        await pumpWheelScreen(
          tester,
          size: size,
          port: FakePort(missing: Body.values.toSet()),
        );
        expect(_banners, findsOneWidget);
        expect(
          find.text(
            'Position data for this date is not available on this device.',
          ),
          findsOneWidget,
        );
      });
    });
  }

  testWidgets('the check receives the UTC moment', (tester) async {
    final seen = <DateTime>[];
    await pumpWheelScreen(
      tester,
      deltaTForecast: (utc) {
        seen.add(utc);
        return false;
      },
    );
    expect(seen, isNotEmpty);
    expect(seen.every((d) => d.isUtc), isTrue);
  });

  testWidgets('the boundary is the UTC instant, not the wall clock', (
    tester,
  ) async {
    // The zone is UTC+2: 2028-12-31T23:00Z is already 2029-01-01 01:00 on the
    // wall clock, but delta T is judged on the UTC instant, so no banner.
    await pumpWheelScreen(
      tester,
      deltaTForecast: (utc) => !utc.isBefore(DateTime.utc(2029)),
    );
    screenContainer(tester)
        .read(wheelStateProvider.notifier)
        .setMoment(DateTime.utc(2028, 12, 31, 23));
    await tester.pump();
    expect(_banners, findsNothing);
    screenContainer(tester)
        .read(wheelStateProvider.notifier)
        .setMoment(DateTime.utc(2029));
    await tester.pump();
    expect(_banners, findsOneWidget);
  });

  testWidgets('a banner adds exactly its own height, an empty slot none', (
    tester,
  ) async {
    await pumpWheelScreen(tester, size: _tablet);
    final plain = tester.getTopLeft(find.byType(WheelDrawing)).dy;
    await pumpWheelScreen(tester, size: _tablet, deltaTForecast: (_) => true);
    final withBanner = tester.getTopLeft(find.byType(WheelDrawing)).dy;
    final gap = ZodiannLayout.of(tester.element(find.byType(WheelScreen)))
        .panelGap;
    expect(withBanner - plain, tester.getSize(_banners).height + gap);
  });

  testWidgets('an unbound check throws, never a silent missing banner', (
    tester,
  ) async {
    await pumpWheelScreen(tester, bindDeltaTForecast: false);
    final error = tester.takeException();
    expect(error, isNotNull);
    expect(error.toString(), contains('wheelDeltaTForecastProvider'));
  });

  testWidgets('English: the icon leads at the left', (tester) async {
    await pumpWheelScreen(tester, deltaTForecast: (_) => true);
    final icon = tester.getRect(
      find.descendant(of: _banners, matching: find.byType(ZodiannIcon)),
    );
    final text = tester.getRect(
      find.descendant(of: _banners, matching: find.byType(RichText)).first,
    );
    expect(icon.right, lessThanOrEqualTo(text.left));
  });

  testWidgets('Hebrew: the banner reads right to left with a live region', (
    tester,
  ) async {
    await pumpWheelScreen(
      tester,
      locale: const Locale('he'),
      deltaTForecast: (_) => true,
    );
    final icon = tester.getRect(
      find.descendant(of: _banners, matching: find.byType(ZodiannIcon)),
    );
    final text = tester.getRect(
      find.descendant(of: _banners, matching: find.byType(RichText)).first,
    );
    // Right to left: the icon leads at the right, after the text.
    expect(icon.left, greaterThanOrEqualTo(text.right));
    expect(find.textContaining('תחזית של \u2066ΔT\u2069'), findsOneWidget);
    expect(
      tester.getSemantics(_banners),
      matchesSemantics(
        isLiveRegion: true,
        label: tester.widget<ZodiannBanner>(_banners).message,
      ),
    );
  });
}

// A banner that appears while the user turns the date inserts height above
// the wheel (I2). The pointer must not move the date by itself afterwards.
void midDragTests() {
  testWidgets('the date does not jump when the banner appears mid-drag', (
    tester,
  ) async {
    await pumpWheelScreen(
      tester,
      size: _tablet,
      deltaTForecast: (utc) => utc.year >= 2029,
    );
    screenContainer(tester).read(wheelStateProvider.notifier)
      ..setDragMode(WheelDragMode.changeDate)
      ..setMoment(DateTime.utc(2028, 12, 20, 12));
    await tester.pump();
    expect(_banners, findsNothing);

    final g = drawnGeometry(tester);
    final gesture = await tester.startGesture(pointAt(g, 0, 0.6));
    var angle = 0.0;
    while (_banners.evaluate().isEmpty && angle < 90) {
      angle += 3;
      await gesture.moveTo(pointAt(g, angle, 0.6));
      await tester.pump();
    }
    expect(_banners, findsOneWidget, reason: 'the drag reached 2029');
    final shown = screenContainer(tester).read(wheelStateProvider).moment;

    // The finger stays where it is; the layout has moved under it.
    await gesture.moveTo(pointAt(g, angle, 0.6));
    await tester.pump();
    final after = screenContainer(tester).read(wheelStateProvider).moment;
    expect(after, shown);
    // The drag is still live: a real move still turns the date.
    await gesture.moveTo(pointAt(g, angle + 6, 0.6));
    await tester.pump();
    expect(
      screenContainer(tester).read(wheelStateProvider).moment,
      isNot(shown),
    );
    await gesture.up();
  });
}
