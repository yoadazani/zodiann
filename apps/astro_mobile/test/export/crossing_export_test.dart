// ZOD-XLS-013: the degree-crossings export run: the full query, the table, the
// file and the toast flow it shares with the Square export (EX-6).
import 'dart:async';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:feature_square/feature_square.dart'
    show squareClockProvider, squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';

final _now = DateTime.utc(2026, 11, 9, 10);
final _zone = FixedOffsetTimeZone(120);
final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(EclipticPosition(longitude: 0, speed: 1));

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

class _Run implements CrossingRun {
  _Run(this.result);

  @override
  final Future<CrossingQueryResult> result;

  @override
  void cancel() {}
}

CrossingQuerySuccess _rows(int count) => CrossingQuerySuccess(
  rows: [
    for (var i = 0; i < count; i++)
      Crossing(
        timeUtc: DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
        body: i.isEven ? Body.sun : Body.mercury,
        degree: 240,
        retrograde: i % 3 == 0,
      ),
  ],
  total: count,
);

class _Builds {
  final tables = <CrossingTable>[];
  final sheetNames = <String>[];
  final rtl = <bool>[];
  Completer<Uint8List>? gate;

  Future<Uint8List> call(
    CrossingTable table, {
    required String sheetName,
    bool rightToLeft = false,
  }) {
    tables.add(table);
    sheetNames.add(sheetName);
    rtl.add(rightToLeft);
    return gate?.future ?? Future.value(Uint8List.fromList([1, 2, 3]));
  }
}

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

class _Setup {
  _Setup(Future<CrossingQueryResult> Function(CrossingQuery) answer) {
    container = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => _now),
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelTimeZoneProvider.overrideWithValue(_zone),
        wheelCrossingSearchProvider.overrideWithValue((query, _) {
          queries.add(query);
          return _Run(answer(query));
        }),
        crossingTableBuilderProvider.overrideWithValue(builds.call),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
    );
  }

  late final ProviderContainer container;
  final builds = _Builds();
  final delivery = _Delivery();
  final queries = <CrossingQuery>[];

  void setFilter(CrossingFilter filter) =>
      container.read(wheelStateProvider.notifier).setCrossingFilter(filter);

  Future<void> run([ZodiannLocalizations? l]) =>
      container.read(exportControllerProvider.notifier).runCrossings(l ?? _en);

  ZodiannToastSpec get toast =>
      container.read(toastControllerProvider).entries.single.spec;
}

_Setup _setup([Future<CrossingQueryResult> Function(CrossingQuery)? answer]) {
  final s = _Setup(answer ?? (_) async => _rows(3));
  addTearDown(s.container.dispose);
  s.setFilter(
    CrossingFilter(
      body: Body.mercury,
      from: DateTime.utc(2026, 1, 5),
      to: DateTime.utc(2026, 12, 31),
      sign: ZodiacSign.sagittarius,
      degree: 5,
    ),
  );
  return s;
}

void main() {
  exportDateOrderTests();
  test('asks for every row with the filter applied now', () async {
    final s = _setup();
    await s.run();

    final q = s.queries.single;
    expect(q.allRows, isTrue);
    expect(q.bodies, isA<SingleBody>());
    expect(q.sign, ZodiacSign.sagittarius);
    expect(q.degreeInSign, 5);
  });

  test('a 2,600-row answer is built and delivered whole', () async {
    final s = _setup((_) async => _rows(2600));
    await s.run();

    expect(s.builds.tables.single.rows, hasLength(2600));
    expect(s.delivery.saved.single.bytes, [1, 2, 3]);
  });

  test('the file is an xlsx named from the two dates', () async {
    final s = _setup();
    await s.run();

    expect(s.delivery.saved.map((f) => f.name), [
      'gann-degree-crossings_20260105_20261231.xlsx',
    ]);
  });

  test('the date and time cell is the on-screen text', () async {
    final s = _setup();
    await s.run();

    final table = s.builds.tables.single;
    expect(table.rows.first.first, '01/01/2026  02:00');
  });

  test(
    'English gives English text and an LTR sheet, Hebrew the reverse',
    () async {
      final s = _setup();
      await s.run(_en);
      await s.run(_he);

      expect(s.builds.rtl, [isFalse, isTrue]);
      expect(s.builds.sheetNames, [
        _en.crossingsExportSheetName,
        _he.crossingsExportSheetName,
      ]);
      expect(s.builds.tables[0].headers.first, _en.crossingsColumnDateTime);
      expect(s.builds.tables[1].headers.first, _he.crossingsColumnDateTime);
    },
  );

  test('the toast goes preparing, then saved with Share', () async {
    final s = _setup();
    s.builds.gate = Completer();
    final done = s.run();
    await pumpEventQueue();

    expect(s.toast.kind, ZodiannToastKind.progress);
    expect(
      s.toast.message,
      'Preparing gann-degree-crossings_20260105_20261231.xlsx',
    );
    expect(s.container.read(exportControllerProvider), isTrue);

    s.builds.gate!.complete(Uint8List(1));
    await done;

    expect(s.toast.kind, ZodiannToastKind.saved);
    expect(s.container.read(exportControllerProvider), isFalse);
  });

  test('a second export while one runs does nothing', () async {
    final s = _setup();
    s.builds.gate = Completer();
    final first = s.run();
    await pumpEventQueue();
    await s.run();

    expect(s.queries, hasLength(1));
    s.builds.gate!.complete(Uint8List(1));
    await first;
  });

  test('the filter changed after the tap does not change the file', () async {
    final gate = Completer<CrossingQueryResult>();
    final answered = _setup((_) => gate.future);
    final done = answered.run();
    await pumpEventQueue();
    answered.setFilter(
      CrossingFilter(
        from: DateTime.utc(2030, 1, 1),
        to: DateTime.utc(2030, 1, 2),
      ),
    );
    gate.complete(_rows(2));
    await done;

    expect(
      answered.delivery.saved.single.name,
      'gann-degree-crossings_20260105_20261231.xlsx',
    );
  });

  for (final (label, answer) in <(String, CrossingQueryResult)>[
    (
      'a rejection',
      CrossingQueryRejected(CrossingQueryRejectionReason.endBeforeStart),
    ),
    (
      'a failed query',
      CrossingQueryFailed(
        body: Body.sun,
        failure: CrossingEphemerisFailure(
          OutOfCoveredRange(
            requested: DateTime.utc(2000),
            covered: SupportedDateRange.range,
          ),
        ),
      ),
    ),
    ('an empty answer', _rows(0)),
  ]) {
    test('$label ends as the error toast and frees the controller', () async {
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      final s = _setup((_) async => answer);
      await s.run();

      expect(s.toast.kind, ZodiannToastKind.error);
      expect(s.builds.tables, isEmpty);
      expect(s.delivery.saved, isEmpty);
      expect(s.container.read(exportControllerProvider), isFalse);
      expect(errors.single.context.toString(), contains('degree crossings'));
    });
  }

  test('a search that throws ends as the error toast', () async {
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);
    final s = _setup((_) => Future.error(StateError('isolate died')));
    await s.run();

    expect(s.toast.kind, ZodiannToastKind.error);
    expect(s.container.read(exportControllerProvider), isFalse);
    expect(errors.single.context.toString(), contains('degree crossings'));
  });

  group('one export at a time across both screens', () {
    ({
      ProviderContainer container,
      List<String> squareBuilds,
      Completer<Uint8List> squareGate,
      _Builds crossings,
    })
    both() {
      final squareBuilds = <String>[];
      final squareGate = Completer<Uint8List>();
      final crossings = _Builds();
      final container = ProviderContainer(
        overrides: [
          squareClockProvider.overrideWithValue(() => _now),
          squareTimeZoneProvider.overrideWithValue(_zone),
          wheelClockProvider.overrideWithValue(() => _now),
          wheelEphemerisProvider.overrideWithValue(_Port()),
          wheelTimeZoneProvider.overrideWithValue(_zone),
          wheelCrossingSearchProvider.overrideWithValue(
            (query, _) => _Run(Future.value(_rows(2))),
          ),
          crossingTableBuilderProvider.overrideWithValue(crossings.call),
          exportBuilderProvider.overrideWithValue((
            input, {
            required exportedAt,
            required text,
          }) {
            squareBuilds.add('built');
            return squareGate.future;
          }),
          exportDeliveryProvider.overrideWithValue(_Delivery()),
        ],
      );
      addTearDown(container.dispose);
      return (
        container: container,
        squareBuilds: squareBuilds,
        squareGate: squareGate,
        crossings: crossings,
      );
    }

    test(
      'a Square export that is building blocks a crossings export',
      () async {
        final b = both();
        final c = b.container.read(exportControllerProvider.notifier);
        final square = c.run(_en);
        await pumpEventQueue();
        await c.runCrossings(_en);
        expect(b.crossings.tables, isEmpty);
        b.squareGate.complete(Uint8List(1));
        await square;
      },
    );

    test(
      'a crossings export that is building blocks a Square export',
      () async {
        final b = both();
        b.crossings.gate = Completer();
        final c = b.container.read(exportControllerProvider.notifier);
        final crossings = c.runCrossings(_en);
        await pumpEventQueue();
        await c.run(_en);
        expect(b.squareBuilds, isEmpty);
        b.crossings.gate!.complete(Uint8List(1));
        await crossings;
      },
    );
  });
}

void exportDateOrderTests() {
  Future<CrossingQueryResult> fourthOfJanuary(CrossingQuery _) async =>
      CrossingQuerySuccess(
        rows: [
          Crossing(
            timeUtc: DateTime.utc(2026, 1, 4, 10),
            body: Body.sun,
            degree: 240,
            retrograde: false,
          ),
        ],
        total: 1,
      );

  test('English: day-first, then month/day/year, reads as on screen '
      '(ZOD-L10-010)', () async {
    final s = _setup(fourthOfJanuary);
    await s.run(_en);
    expect(s.builds.tables.last.rows.first.first, '04/01/2026  12:00');
    s.container
        .read(dateOrderProvider.notifier)
        .replaceWith(DateOrder.monthDayYear);
    await s.run(_en);
    expect(s.builds.tables.last.rows.first.first, '01/04/2026  12:00');
  });

  test('Hebrew stays day.month.year with month/day/year saved', () async {
    final s = _setup(fourthOfJanuary);
    s.container
        .read(dateOrderProvider.notifier)
        .replaceWith(DateOrder.monthDayYear);
    await s.run(_he);
    expect(s.builds.tables.last.rows.first.first, '4.1.2026  12:00');
  });
}
