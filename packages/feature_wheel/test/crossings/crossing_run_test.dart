// ZOD-NFR-001: the crossing search runs in an isolate that can really be
// stopped. Real isolates; every compute closure is built by a top-level helper
// so that its context holds only what can be sent.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:astro_core/astro_core.dart'
    show CrossingQueryResult, CrossingQuerySuccess;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

CrossingQuerySuccess _empty() => CrossingQuerySuccess(rows: const [], total: 0);

CrossingCompute _reportsHalf() => (onProgress) {
  onProgress(0.5);
  return _empty();
};

CrossingCompute _throws() =>
    (onProgress) => throw StateError('boom in the isolate');

CrossingCompute _runsForever() => (onProgress) {
  onProgress(0.25);
  while (true) {
    sleep(const Duration(milliseconds: 10));
  }
};

/// Appends a byte to [path] every 20 ms until it is killed.
CrossingCompute _heartbeat(String path) => (onProgress) {
  onProgress(0);
  final file = File(path);
  while (true) {
    file.writeAsBytesSync([1], mode: FileMode.append, flush: true);
    sleep(const Duration(milliseconds: 20));
  }
};

CrossingCompute _exitsSilently() => (onProgress) {
  Isolate.exit();
};

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  test('gives the result and the progress the compute reported', () async {
    final seen = <double>[];

    final run = startCrossingIsolate(_reportsHalf(), onProgress: seen.add);

    expect(await run.result, isA<CrossingQuerySuccess>());
    expect(seen, [0.5]);
  });

  test('a compute that throws fails the result and does not hang', () async {
    final run = startCrossingIsolate(_throws());

    await expectLater(
      run.result,
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('boom in the isolate'),
        ),
      ),
    );
  });

  test('an isolate that ends with no answer fails the result', () async {
    final run = startCrossingIsolate(_exitsSilently());

    await expectLater(run.result, throwsA(isA<StateError>()));
  });

  test('cancel completes the result with CrossingRunCanceled', () async {
    final run = startCrossingIsolate(_runsForever());
    await _wait(200);

    final stopwatch = Stopwatch()..start();
    run.cancel();

    await expectLater(run.result, throwsA(isA<CrossingRunCanceled>()));
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('cancel before the isolate has started still stops it', () async {
    final directory = Directory.systemTemp.createTempSync('zodiann_run_');
    addTearDown(() {
      try {
        directory.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may still hold the killed isolate's file for a moment.
      }
    });
    final file = File('${directory.path}/beat');
    int length() => file.existsSync() ? file.lengthSync() : 0;
    final run = startCrossingIsolate(_heartbeat(file.path))..cancel();

    await expectLater(run.result, throwsA(isA<CrossingRunCanceled>()));
    // The isolate was spawned after the cancel and must be killed as soon as it
    // exists: if it were left running, its file would keep growing.
    await _wait(400);
    final lengthAfterStop = length();
    await _wait(300);

    expect(length(), lengthAfterStop);
  });

  test('cancel really stops the isolate: its work stops growing', () async {
    final directory = Directory.systemTemp.createTempSync('zodiann_run_');
    addTearDown(() {
      try {
        directory.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may still hold the killed isolate's file for a moment.
      }
    });
    final path = '${directory.path}/beat';
    final run = startCrossingIsolate(_heartbeat(path));
    unawaited(run.result.then((_) {}, onError: (_) {}));
    await _wait(400);
    expect(File(path).lengthSync(), greaterThan(3), reason: 'it was working');

    run.cancel();
    await _wait(300);
    final lengthAfterStop = File(path).lengthSync();
    await _wait(300);

    expect(File(path).lengthSync(), lengthAfterStop);
  });

  test('cancel twice and after completion does nothing', () async {
    final done = startCrossingIsolate(_reportsHalf());
    await done.result;
    done
      ..cancel()
      ..cancel();
    expect(await done.result, isA<CrossingQueryResult>());

    final canceled = startCrossingIsolate(_runsForever());
    await _wait(100);
    canceled
      ..cancel()
      ..cancel();
    await expectLater(canceled.result, throwsA(isA<CrossingRunCanceled>()));
  });

  test('no progress arrives after cancel', () async {
    final seen = <double>[];
    final run = startCrossingIsolate(_runsForever(), onProgress: seen.add);
    await _wait(300);
    run.cancel();
    final countAtCancel = seen.length;

    await _wait(300);

    expect(seen.length, countAtCancel);
    await expectLater(run.result, throwsA(isA<CrossingRunCanceled>()));
  });
}
