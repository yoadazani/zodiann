// ZOD-WHL-021: one crossing query at a time, newest wins.
import 'dart:async';

import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/src/crossings/crossing_search.dart';
import 'package:flutter_test/flutter_test.dart';

CrossingQuery _query(int day) => CrossingQuery(
  bodies: const AllExceptMoon(),
  start: DateTime.utc(2026, 1, day),
  end: DateTime.utc(2026, 2, day),
);

CrossingQuerySuccess _answer(int total) =>
    CrossingQuerySuccess(rows: const [], total: total);

/// A runner whose answers the test gives by hand.
class _Runner {
  final queries = <CrossingQuery>[];
  final answers = <Completer<CrossingQueryResult>>[];

  Future<CrossingQueryResult> run(CrossingQuery query) {
    queries.add(query);
    answers.add(Completer());
    return answers.last.future;
  }
}

int _total(CrossingSearchState state) =>
    ((state as CrossingSearchDone).result as CrossingQuerySuccess).total;

void main() {
  late _Runner runner;
  late CrossingSearch search;
  late int notified;
  var disposed = false;

  setUp(() {
    runner = _Runner();
    search = CrossingSearch(runner.run);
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
    expect(runner.queries, [a]);

    runner.answers[0].complete(_answer(7));
    await pumpEventQueue();

    expect(_total(search.state), 7);
    expect(notified, greaterThan(0));
  });

  test('while one runs only the newest next one is kept', () async {
    search
      ..request(a)
      ..request(b)
      ..request(c);
    expect(runner.queries, [a]);

    runner.answers[0].complete(_answer(1));
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchComputing>());
    expect(runner.queries, [a, c]);

    runner.answers[1].complete(_answer(3));
    await pumpEventQueue();

    expect(_total(search.state), 3);
  });

  test('a superseded failure is dropped and the next one runs', () async {
    search
      ..request(a)
      ..request(b);

    runner.answers[0].completeError(StateError('boom'));
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchComputing>());
    expect(runner.queries, [a, b]);

    runner.answers[1].complete(_answer(2));
    await pumpEventQueue();

    expect(_total(search.state), 2);
  });

  test('a new request after an answer is computing at once', () async {
    search.request(a);
    runner.answers[0].complete(_answer(1));
    await pumpEventQueue();
    final before = notified;

    search.request(b);

    expect(search.state, isA<CrossingSearchComputing>());
    expect(notified, before + 1);
  });

  test('a failed run is an error, and the next request runs', () async {
    search.request(a);
    runner.answers[0].completeError(StateError('boom'));
    await pumpEventQueue();

    expect(search.state, isA<CrossingSearchError>());

    search.request(b);
    expect(runner.queries, [a, b]);
  });

  test('a runner that throws at once is an error', () async {
    final throwing = CrossingSearch((_) => throw StateError('unbound'));
    addTearDown(throwing.dispose);

    throwing.request(a);
    await pumpEventQueue();

    expect(throwing.state, isA<CrossingSearchError>());
  });

  test('after dispose a late answer does nothing', () async {
    search
      ..request(a)
      ..request(b);
    search.dispose();
    disposed = true;
    final before = notified;

    runner.answers[0].complete(_answer(1));
    await pumpEventQueue();

    expect(notified, before);
    expect(runner.queries, [a]);
  });
}
