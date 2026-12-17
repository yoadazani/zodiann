// ZOD-WHL-021: startup binds the wheel's crossing search to a background
// isolate over the chosen source (ARCH-1), and fills the backup library's Pluto
// cache before any second isolate can use it.
import 'dart:io' show sleep;

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/di/app_overrides.dart';
import 'package:astro_mobile/src/di/ephemeris_providers.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/ephemeris/ephemeris_status.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_ephemeris_dependencies.dart';

/// Counts its calls in the isolate that holds it: a copy sent to another
/// isolate counts there.
final class _CountingSwissSource implements SwissCalculationSource {
  int calls = 0;

  SwissCalcResult _answer() {
    calls++;
    return const SwissCalcResult(
      longitude: fakeSwissLongitude,
      speed: 1,
      returnFlags: swissAdapterFlags,
      error: '',
    );
  }

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) =>
      _answer();

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) =>
      _answer();
}

/// A source that takes 20 ms a call, so a long query runs for minutes.
final class _SlowSwissSource implements SwissCalculationSource {
  SwissCalcResult _answer() {
    sleep(const Duration(milliseconds: 20));
    return const SwissCalcResult(
      longitude: fakeSwissLongitude,
      speed: 1,
      returnFlags: swissAdapterFlags,
      error: '',
    );
  }

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) =>
      _answer();

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) =>
      _answer();
}

/// Records what it was asked by UTC instant, and can be made to fail.
final class _RecordingBackupSource implements BodyStateSource {
  _RecordingBackupSource({this.fails = false});

  final bool fails;
  final asked = <(Body, DateTime)>[];

  static const _state = BodyState(
    longitude: fakeBackupLongitude,
    x: 1,
    y: 0,
    z: 0,
    vx: 0,
    vy: 0.01,
    vz: 0,
  );

  @override
  BodyState bodyState(Body body, DateTime utc) {
    if (fails) throw StateError('no state');
    asked.add((body, utc));
    return _state;
  }

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) => _state;
}

EphemerisDependencies _swiss(SwissCalculationSource source) =>
    EphemerisDependencies(
      swissLoads: () => true,
      prepareSwissData: () async => '/fake/ephe',
      openSwissSource: (_) => source,
      backupLoads: () => false,
      openBackupSource: () => throw StateError('not used'),
    );

EphemerisDependencies _backup(BodyStateSource source) => EphemerisDependencies(
  swissLoads: () => false,
  prepareSwissData: () async => null,
  openSwissSource: (_) => throw StateError('not used'),
  backupLoads: () => true,
  openBackupSource: () => source,
);

CrossingQuery _query({DateTime? start}) => CrossingQuery(
  bodies: const SingleBody(Body.sun),
  start: start ?? DateTime.utc(2000),
  end: DateTime.utc(2000, 1, 10),
  degreeInSign: 0,
);

Future<ProviderContainer> _bind(EphemerisDependencies dependencies) async =>
    ProviderContainer.test(overrides: await ephemerisOverrides(dependencies));

void main() {
  group('wheelCrossingSearchProvider', () {
    Future<CrossingQueryResult> search(
      EphemerisDependencies dependencies, [
      CrossingQuery? query,
    ]) async {
      final container = await _bind(dependencies);
      return container
          .read(wheelCrossingSearchProvider)(query ?? _query(), (_) {})
          .result;
    }

    test('answers over the primary source', () async {
      final result = await search(
        FakeEphemerisDependencies(swiss: true).dependencies,
      );
      expect(result, isA<CrossingQuerySuccess>());
    });

    test('answers over the backup source', () async {
      final result = await search(
        FakeEphemerisDependencies(backup: true).dependencies,
      );
      expect(result, isA<CrossingQuerySuccess>());
    });

    test('with no source it fails as data not available', () async {
      final result = await search(FakeEphemerisDependencies().dependencies);
      expect(
        result,
        isA<CrossingQueryFailed>().having(
          (failed) => failed.failure,
          'failure',
          isA<CrossingEphemerisFailure>().having(
            (failure) => failure.failure,
            'failure',
            isA<OutOfCoveredRange>(),
          ),
        ),
      );
    });

    test('rejects a range outside the supported dates', () async {
      final result = await search(
        FakeEphemerisDependencies(swiss: true).dependencies,
        _query(start: DateTime.utc(1899, 6)),
      );
      expect(
        result,
        isA<CrossingQueryRejected>().having(
          (rejected) => rejected.reason,
          'reason',
          CrossingQueryRejectionReason.outsideSupportedRange,
        ),
      );
    });

    test('computes outside the calling isolate', () async {
      final source = _CountingSwissSource();
      final container = await _bind(_swiss(source));

      final result = await container
          .read(wheelCrossingSearchProvider)(_query(), (_) {})
          .result;

      expect(result, isA<CrossingQuerySuccess>());
      expect(source.calls, 0, reason: 'this isolate calculated');
      container
          .read(wheelEphemerisProvider)
          .position(Body.sun, DateTime.utc(2000));
      expect(source.calls, greaterThan(0), reason: 'the source is not counted');
    });
  });

  group('progress and Stop (ZOD-NFR-001)', () {
    test('every body reports, in order, and the last is 1.0', () async {
      final container = await _bind(_swiss(_CountingSwissSource()));
      final seen = <double>[];
      final query = CrossingQuery(
        bodies: const AllExceptMoon(),
        start: DateTime.utc(2000),
        end: DateTime.utc(2000, 1, 10),
        degreeInSign: 0,
      );

      final result = await container
          .read(wheelCrossingSearchProvider)(query, seen.add)
          .result;

      expect(result, isA<CrossingQuerySuccess>());
      expect(seen, hasLength(const AllExceptMoon().included.length));
      expect(seen.last, 1.0);
      expect([...seen]..sort(), seen, reason: 'it only goes up');
    });

    test('Stop ends a long search at once (timing-dependent)', () async {
      final container = await _bind(_swiss(_SlowSwissSource()));
      final query = CrossingQuery(
        bodies: const AllExceptMoon(),
        start: DateTime.utc(2000),
        end: DateTime.utc(2000).add(CrossingQuery.maxSpan),
      );
      final run = container.read(wheelCrossingSearchProvider)(query, (_) {});
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final stopwatch = Stopwatch()..start();
      run.cancel();

      await expectLater(run.result, throwsA(isA<CrossingRunCanceled>()));
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
    });
  });

  group('the wheel toast binding (ZOD-NFR-001)', () {
    test('appOverrides binds the wheel to the app toast controller', () {
      final container = ProviderContainer.test(overrides: appOverrides);

      expect(
        container.read(wheelToastControllerProvider),
        same(container.read(toastControllerProvider)),
      );
    });
  });

  group('the backup library Pluto cache', () {
    test('is filled for the whole covered range at startup', () async {
      final source = _RecordingBackupSource();

      await ephemerisOverrides(_backup(source));

      expect(source.asked, [
        (Body.pluto, DateTime.utc(1900, 1, 2)),
        (Body.pluto, DateTime.utc(1960)),
        (Body.pluto, DateTime.utc(2040)),
        (Body.pluto, DateTime.utc(2090)),
      ]);
    });

    test('the backup is left alone when the primary is chosen', () async {
      final fake = FakeEphemerisDependencies(swiss: true, backup: true);

      await ephemerisOverrides(fake.dependencies);

      expect(fake.backupOpens, 0);
    });

    test('a backup that cannot fill it is not used', () async {
      final container = await _bind(
        _backup(_RecordingBackupSource(fails: true)),
      );

      expect(
        container.read(ephemerisStatusProvider).source,
        ActiveEphemerisSource.none,
      );
      expect(
        container
            .read(ephemerisPortProvider)
            .position(Body.sun, DateTime.utc(2000)),
        isA<OutOfCoveredRange>(),
      );
    });
  });
}
