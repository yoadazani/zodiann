// ZOD-TST-007, T-CRS-2 and ACC-4: the degree-crossing query against the
// dense-scan oracle, on the production port (Swiss Ephemeris behind the
// product-range guard).
//
// Run only under the no-data-loss rules of
// docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md,
// section 9: build it with the `zodiannDeviceTest` Gradle property, which gives
// the APK its own application id, and install and start that with adb. No
// Flutter tool command touches the device. The screen stays on and the app in
// front for the whole run.
//
// Without a selection it runs every body in both passes, and the Mercury case.
// `--dart-define=SCAN_BODY=<a Body name>` and
// `--dart-define=SCAN_PASS=<fine or whole>`, given to the build, select fewer.
import 'dart:isolate';

import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/crossing_comparison.dart';
import 'support/crossing_runs.dart';
import 'support/crossing_scan.dart';
import 'support/swiss_data.dart';

const _limit = Timeout(Duration(minutes: 30));

/// The production port, built in the isolate that uses it (ARCH-1).
EphemerisPort _port() => SupportedRangeEphemeris(
  SwissEphemeris(source: NativeSwissCalculationSource(SwissEphemerisBinding())),
);

Comparison _compare(ScanRun run) {
  final port = _port();
  final (:pass, :body) = run;
  return compareCrossings(
    body,
    scanCrossings(port, body, from: pass.from, to: pass.to, step: pass.step),
    queryInPieces(port, body, from: pass.from, to: pass.to),
  );
}

/// A top-level function, so the isolate's closure captures only the run. Off
/// the main isolate, a run of minutes leaves the app answering Android.
Future<Comparison> _inIsolate(ScanRun run) => Isolate.run(() => _compare(run));

typedef _Mercury = ({List<ScannedCrossing> scanned, Comparison result});

/// Mercury's crossings of 40 degrees around its first retrograde of 2023.
_Mercury _mercuryAt40() {
  final port = _port();
  final from = DateTime.utc(2023, 4);
  final to = DateTime.utc(2023, 6);
  final scanned = scanCrossings(
    port,
    Body.mercury,
    from: from,
    to: to,
    step: const Duration(minutes: 1),
  ).where((crossing) => crossing.degree == 40).toList();
  return (
    scanned: scanned,
    result: compareCrossings(
      Body.mercury,
      scanned,
      queryInPieces(
        port,
        Body.mercury,
        from: from,
        to: to,
      ).where((row) => row.degree == 40),
    ),
  );
}

Future<_Mercury> _mercuryInIsolate() => Isolate.run(_mercuryAt40);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final data = await installTestSwissData();
    // Once: the path applies to every isolate.
    SwissEphemerisBinding().setEphePath(data.path);
  });

  final List<ScanRun> runs;
  try {
    runs = selectRuns(
      body: const String.fromEnvironment('SCAN_BODY'),
      pass: const String.fromEnvironment('SCAN_PASS'),
    );
  } on ArgumentError catch (error) {
    test('the selection names a body and a pass', () => fail('$error'));
    return;
  }

  void declare(ScanRun run) {
    final (:pass, :body) = run;
    test('${pass.name}: ${body.name}', () async {
      final watch = Stopwatch()..start();
      final result = await _inIsolate(run);
      watch.stop();
      final difference = result.difference;
      // ignore: avoid_print
      print(
        'SCAN ${pass.name} ${body.name}: ${result.compared} crossings, '
        '${result.retrograde} retrograde, ${watch.elapsedMilliseconds} ms'
        '${difference == null ? '' : ', DIFFERENCE $difference'}',
      );
      expect(difference, isNull);
      expect(coverageProblem(body, result), isNull);
    }, timeout: _limit);
  }

  // The short checks first, so a defect shows before the long pass.
  for (final run in runs.where((run) => run.pass == ScanPass.fine)) {
    declare(run);
  }

  if (runs.contains((pass: ScanPass.fine, body: Body.mercury))) {
    test('Mercury crosses 40 degrees three times in 2023', () async {
      final (:scanned, :result) = await _mercuryInIsolate();

      expect(
        [for (final crossing in scanned) crossing.retrograde],
        [false, true, false],
      );
      // The minutes of the ZOD-CRS-001 one-minute scan, which is independent of
      // the solver.
      expect(
        [for (final crossing in scanned) crossing.until],
        [
          DateTime.utc(2023, 4, 10, 21, 9),
          DateTime.utc(2023, 5, 4, 0, 58),
          DateTime.utc(2023, 5, 25, 18, 8),
        ],
      );
      expect(result.difference, isNull);
      expect(result.compared, 3);
    }, timeout: _limit);
  }

  for (final run in runs.where((run) => run.pass == ScanPass.whole)) {
    declare(run);
  }
}
