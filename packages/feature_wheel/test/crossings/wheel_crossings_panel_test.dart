// ZOD-WHL-021: the degree-crossings panel: what it asks, the counter, and what
// it says when there are no rows to show.
import 'dart:async';

import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/crossing_ports.dart';
import '../support/crossing_run_fakes.dart';
import '../support/crossings_harness.dart';

const _computing = 'Computing crossings…';
const _none = 'No crossings match these filters.';
const _failed = 'The crossings could not be computed.';
const _badDates = 'These dates cannot be searched. Choose other dates.';
const _noData = 'Position data for this date is not available on this device.';
const _unsupported =
    'This date is outside the supported range (01/01/1900 to 01/01/2101). '
    'Choose a date within it.';

/// A zone whose offset a test changes.
final class _MutableZone implements LocalTimeZone {
  _MutableZone(this.offset);

  int offset;

  @override
  int offsetMinutesAt(DateTime utc) => offset;
}

/// A search over a port, keeping what it was asked and what it answered.
class _Recorder {
  _Recorder(this.port);

  final FunctionPort port;
  final queries = <CrossingQuery>[];
  final results = <CrossingQueryResult>[];

  Future<CrossingQueryResult> run(CrossingQuery query) async {
    queries.add(query);
    final result = queryCrossings(port, query);
    results.add(result);
    return result;
  }

  List<Body> get lastBodies => [
    for (final row in (results.last as CrossingQuerySuccess).rows) row.body,
  ];
}

/// Every body one degree a day.
FunctionPort _linear() => FunctionPort(longitude: (d) => d, speed: (_) => 1);

WheelCrossingSearch _always(CrossingQueryResult result) =>
    searchOf((_) async => result);

CrossingQuerySuccess _rows(int count, {int? total}) => CrossingQuerySuccess(
  rows: [
    for (var i = 0; i < count; i++)
      Crossing(
        timeUtc: DateTime.utc(2026, 11, 10).add(Duration(hours: i)),
        body: Body.sun,
        degree: 240,
        retrograde: false,
      ),
  ],
  total: total ?? count,
);

final _results = find.byType(WheelCrossingResults);

Finder _inResults(String text) => find.descendant(
  of: _results,
  matching: find.textContaining(text, findRichText: true),
);

String? _counter(WidgetTester tester) =>
    tester.widget<ZodiannPanelHead>(find.byType(ZodiannPanelHead)).meta;

WheelController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(wheelStateProvider.notifier);

CrossingFilter _filter(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelCrossingsPanel)))
        .read(wheelStateProvider)
        .crossingFilter;

Future<void> _setDegree(WidgetTester tester, int degree) async {
  _controller(tester)
      .setCrossingFilter(_filter(tester).copyWith(degree: degree));
  await tester.pump();
  await tester.pump();
}

Future<void> _chooseBody(WidgetTester tester, String label) async {
  await tester.tap(find.byType(ZodiannSelectField<Body?>));
  await tester.pumpAndSettle();
  final item = find.widgetWithText(MenuItemButton, label);
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

/// No rows, no counter, and [message].
void _expectOnly(WidgetTester tester, String message) {
  expect(find.text(message), findsOneWidget);
  expect(_results, findsNothing);
  expect(_counter(tester), isNull);
}

void main() {
  testWidgets('the head names the panel and has no export button', (
    tester,
  ) async {
    await pumpCrossingsPanel(tester, _always(_rows(1)));

    expect(find.text('Degree crossings'), findsOneWidget);
    expect(find.byType(WheelCrossingFilters), findsOneWidget);
    expect(find.text('Export'), findsNothing);
  });

  testWidgets('the Moon is computed only when it is chosen alone', (
    tester,
  ) async {
    final search = _Recorder(_linear());
    await pumpCrossingsPanel(tester, searchOf(search.run));

    expect(search.queries.single.allRows, isFalse);
    expect(search.port.asked, const AllExceptMoon().included.toSet());
    expect(search.lastBodies, isNot(contains(Body.moon)));
    expect(_inResults('Moon'), findsNothing);

    search.port.asked.clear();
    await _chooseBody(tester, 'Moon');

    expect(search.port.asked, {Body.moon});
    expect(search.lastBodies, isNotEmpty);
    expect(search.lastBodies.toSet(), {Body.moon});
    expect(_inResults('Moon'), findsWidgets);

    search.port.asked.clear();
    await _chooseBody(tester, 'All except the Moon');

    expect(search.port.asked, isNot(contains(Body.moon)));
    expect(_inResults('Moon'), findsNothing);
  });

  testWidgets('a retrograde loop over one degree gives three marked rows', (
    tester,
  ) async {
    double x(double d) => d - 60;
    final search = _Recorder(
      FunctionPort(
        longitude: (d) => 15 + x(d) * (x(d) * x(d) - 900) / 20000,
        speed: (d) => (3 * x(d) * x(d) - 900) / 20000,
      ),
    );
    await pumpCrossingsPanel(tester, searchOf(search.run));

    _controller(tester).setCrossingFilter(
      CrossingFilter(
        body: Body.mercury,
        from: DateTime.utc(2026, 1, 21),
        to: DateTime.utc(2026, 4, 11),
        sign: ZodiacSign.aries,
        degree: 15,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(_counter(tester), '3 crossings');
    final tops = [
      for (final date in ['31/01/2026', '02/03/2026', '01/04/2026'])
        tester.getTopLeft(_inResults(date)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    final retrograde = '${ZodiannGlyphs.retrograde} Retrograde';
    expect(_inResults(retrograde), findsOneWidget);
    expect(_inResults('Direct'), findsNWidgets(2));
    expect(tester.getTopLeft(_inResults(retrograde)).dy, closeTo(tops[1], 15));
  });

  testWidgets('the counter shows the total, not the capped rows', (
    tester,
  ) async {
    await pumpCrossingsPanel(tester, _always(_rows(2500, total: 3412)));

    expect(_counter(tester), '3,412 crossings');
    final list = tester.widget<ListView>(
      find.descendant(of: _results, matching: find.byType(ListView)),
    );
    expect(list.childrenDelegate.estimatedChildCount, 2500);
  });

  for (final (locale, text) in [
    (const Locale('en'), '1 crossing'),
    (const Locale('he'), 'מעבר אחד'),
  ]) {
    testWidgets('one crossing is singular, ${locale.languageCode}', (
      tester,
    ) async {
      await pumpCrossingsPanel(tester, _always(_rows(1)), locale: locale);

      expect(_counter(tester), text);
    });
  }

  testWidgets('no crossings is said, with a zero counter', (tester) async {
    await pumpCrossingsPanel(tester, _always(_rows(0)));

    expect(find.text(_none), findsOneWidget);
    expect(_results, findsNothing);
    expect(_counter(tester), '0 crossings');
  });

  testWidgets('while computing there are no rows, old or new', (tester) async {
    final answers = <Completer<CrossingQueryResult>>[];
    await pumpCrossingsPanel(
      tester,
      searchOf((_) {
        answers.add(Completer());
        return answers.last.future;
      }),
    );
    _expectOnly(tester, _computing);

    answers[0].complete(_rows(2));
    await tester.pump();
    await tester.pump();
    expect(_results, findsOneWidget);

    await _setDegree(tester, 5);
    _expectOnly(tester, _computing);

    answers[1].complete(_rows(3));
    await tester.pump();
    await tester.pump();
    expect(_counter(tester), '3 crossings');
  });

  final failure = <String, (CrossingQueryResult, String)>{
    'dates the core rejects': (
      const CrossingQueryRejected(CrossingQueryRejectionReason.endBeforeStart),
      _badDates,
    ),
    'missing data': (
      CrossingQueryFailed(
        body: Body.sun,
        failure: CrossingEphemerisFailure(
          OutOfCoveredRange(
            requested: DateTime.utc(2000),
            covered: SupportedDateRange.range,
          ),
        ),
      ),
      _noData,
    ),
    'an unsupported instant': (
      CrossingQueryFailed(
        body: Body.sun,
        failure: CrossingEphemerisFailure(
          OutsideSupportedRange(
            requested: DateTime.utc(1800),
            supported: SupportedDateRange.range,
          ),
        ),
      ),
      _unsupported,
    ),
    'a jump the search cannot explain': (
      CrossingQueryFailed(
        body: Body.sun,
        failure: CrossingUnexplainedJump(
          body: Body.sun,
          degree: 0,
          before: LongitudeSample(
            timeUtc: DateTime.utc(2026),
            longitude: 359,
            speed: 1,
          ),
          after: LongitudeSample(
            timeUtc: DateTime.utc(2026, 1, 2),
            longitude: 10,
            speed: 1,
          ),
        ),
      ),
      _failed,
    ),
  };
  failure.forEach((name, expected) {
    testWidgets('$name is said, never an empty table', (tester) async {
      await pumpCrossingsPanel(tester, _always(expected.$1));

      _expectOnly(tester, expected.$2);
    });
  });

  testWidgets('a search that throws is said', (tester) async {
    await pumpCrossingsPanel(
      tester,
      searchOf((_) => Future<CrossingQueryResult>.error(StateError('isolate'))),
    );

    _expectOnly(tester, _failed);
  });

  testWidgets('dates a changed zone no longer accepts are said as such', (
    tester,
  ) async {
    final zone = _MutableZone(-60);
    await pumpCrossingsPanel(
      tester,
      _always(
        const CrossingQueryRejected(
          CrossingQueryRejectionReason.outsideSupportedRange,
        ),
      ),
      zone: zone,
    );
    final eve = DateTime.utc(1899, 12, 31);
    _controller(tester)
        .setCrossingFilter(_filter(tester).copyWith(from: eve, to: eve));
    zone.offset = 120;

    await _setDegree(tester, 5);

    _expectOnly(tester, _unsupported);
  });

  testWidgets('playback and turning the wheel ask nothing again', (
    tester,
  ) async {
    final search = _Recorder(_linear());
    await pumpCrossingsPanel(tester, searchOf(search.run));

    final controller = _controller(tester)..setPointerLongitude(10);
    controller.play();
    await tester.pump(WheelController.playbackInterval * 3);
    controller.pause();
    await tester.pump();

    expect(search.queries, hasLength(1));
  });

  testWidgets('leaving while the search runs is safe', (tester) async {
    final answer = Completer<CrossingQueryResult>();
    await pumpCrossingsPanel(tester, searchOf((_) => answer.future));

    await tester.pumpWidget(const SizedBox());
    answer.complete(_rows(1));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow phone with doubled text does not overflow', (
    tester,
  ) async {
    await pumpCrossingsPanel(
      tester,
      _always(_rows(3, total: 3412)),
      window: const Size(320, 700),
      locale: const Locale('he'),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(_results, findsOneWidget);
  });
}
