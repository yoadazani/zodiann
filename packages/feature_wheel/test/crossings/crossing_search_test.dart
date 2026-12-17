// ZOD-WHL-021, ZOD-NFR-001: one crossing query at a time, newest wins; a
// running query can be stopped, and a new request or a dispose stops it.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/src/crossings/crossing_search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/crossing_run_fakes.dart';

CrossingQuery _query(int day) => CrossingQuery(
  bodies: const AllExceptMoon(),
  start: DateTime.utc(2026, 1, day),
  end: DateTime.utc(2026, 2, day),
);

CrossingQuerySuccess _answer(int total) =>
    CrossingQuerySuccess(rows: const [], total: total);

int _total(CrossingSearchState state) =>
    ((state as CrossingSearchDone).result as CrossingQuerySuccess).total;

void main() {
  late FakeSearch fake;
  late CrossingSearch search;
  late int notified;
  var disposed = false;

  setUp(() {
    fake = FakeSearch();
    search = CrossingSearch(fake.call);
    notified = 0;
    disposed = false;
    search.addListener(() => notified++);
  });

  tearDown(() {
    if (!disposed) search.dispose();
  });

  final a = _query(1);
  final b = _query(2);
  final c = _query(3);

  test('a request runs at once and is computing until answered', () async {
    search.request(a);

    expect(search.state, isA<CrossingSearchComputing>());
    expect(fake.queries, [a]);

    fake.runs[0].complete(_answer(7));
    await pumpEventQueue();

    expect(_total(search.state), 7);
    expect(notified, greaterThan(0));
  });

  test('progress reaches the search and notifies', () async {
    search.request(a);
    final before = notified;

    fake.runs[0].progress(0.4);

    expect(search.progress, 0.4);
    expect(notified, before + 1);
  });

  test('stop cancels the run once and shows the stopped state', () async {
    search.request(a);

    search.stop();

    expect(fake.runs[0].cancelCount, 1);
    expect(search.state, isA<CrossingSearchStopped>());

    fake.runs[0].complete(_answer(9));
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchStopped>());
  });

  test('stop twice, and stop with nothing running, change nothing', () async {
    search.stop();
    expect(search.state, isA<CrossingSearchComputing>());
    expect(notified, 0);

    search.request(a);
    fake.runs[0].complete(_answer(1));
    await pumpEventQueue();
    final before = notified;

    search.stop();
    expect(search.state, isA<CrossingSearchDone>());
    expect(notified, before);
    expect(fake.runs[0].cancelCount, 0);

    search.request(b);
    search
      ..stop()
      ..stop();
    expect(fake.runs[1].cancelCount, 1);
  });

  test('a request while one runs cancels it and starts the new one', () async {
    search
      ..request(a)
      ..request(b);

    expect(fake.runs[0].cancelCount, 1);
    expect(fake.queries, [a, b]);
    expect(search.state, isA<CrossingSearchComputing>());

    fake.runs[1].complete(_answer(2));
    await pumpEventQueue();

    expect(_total(search.state), 2);
  });

  test('only the newest of several requests is answered', () async {
    search
      ..request(a)
      ..request(b)
      ..request(c);
    fake.runs[0].complete(_answer(1));
    fake.runs[1].complete(_answer(2));
    fake.runs[2].complete(_answer(3));
    await pumpEventQueue();

    expect(_total(search.state), 3);
  });

  test('late progress of a canceled run is ignored', () async {
    search.request(a);
    fake.runs[0].progress(0.3);
    search.request(b);
    expect(search.progress, 0);

    fake.runs[0].progress(0.9);

    expect(search.progress, 0);
  });

  test('a failed run is an error, and the next request runs', () async {
    search.request(a);
    fake.runs[0].fail(StateError('boom'));
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchError>());

    search.request(b);
    expect(fake.queries, [a, b]);
  });

  test('our own cancel is not an error', () async {
    search.request(a);
    search.stop();
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchStopped>());
  });

  test('a search that throws at once is an error', () async {
    final throwing = CrossingSearch((_, _) => throw StateError('unbound'));
    addTearDown(throwing.dispose);

    throwing.request(a);
    await pumpEventQueue();

    expect(throwing.state, isA<CrossingSearchError>());
  });

  test('dispose while running cancels once and nothing notifies', () async {
    search.request(a);
    search.dispose();
    disposed = true;
    final before = notified;

    fake.runs[0].progress(0.5);
    fake.runs[0].complete(_answer(1));
    await pumpEventQueue();

    expect(fake.runs[0].cancelCount, 1);
    expect(notified, before);
  });

  test('every request, the first included, changes runId and notifies', () {
    final first = search.runId;
    final startNotified = notified;

    search.request(a);
    final second = search.runId;
    search.request(b);
    final third = search.runId;

    expect({first, second, third}, hasLength(3));
    expect(notified, startNotified + 2);
  });
}
