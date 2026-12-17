import 'dart:async';

import 'package:astro_core/astro_core.dart'
    show CrossingQuery, CrossingQueryResult;
import 'package:feature_wheel/feature_wheel.dart';

/// A run the test answers, stops and reports progress on by hand.
class FakeCrossingRun implements CrossingRun {
  FakeCrossingRun(this.query, this.onProgress);

  final CrossingQuery query;
  final void Function(double fraction) onProgress;
  final _completer = Completer<CrossingQueryResult>();
  int cancelCount = 0;

  @override
  Future<CrossingQueryResult> get result => _completer.future;

  /// Reports [fraction] as the isolate would.
  void progress(double fraction) => onProgress(fraction);

  /// Answers, unless the run was already answered or canceled (a late answer of
  /// a canceled isolate is simply lost).
  void complete(CrossingQueryResult answer) {
    if (!_completer.isCompleted) _completer.complete(answer);
  }

  void fail(Object error) {
    if (!_completer.isCompleted) _completer.completeError(error);
  }

  @override
  void cancel() {
    cancelCount++;
    if (!_completer.isCompleted) {
      _completer
        ..future.ignore()
        ..completeError(const CrossingRunCanceled());
    }
  }
}

/// A search that hands out [FakeCrossingRun]s and keeps them.
class FakeSearch {
  final runs = <FakeCrossingRun>[];

  List<CrossingQuery> get queries => [for (final run in runs) run.query];

  FakeCrossingRun call(CrossingQuery query, void Function(double) onProgress) {
    final run = FakeCrossingRun(query, onProgress);
    runs.add(run);
    return run;
  }
}

/// A search answered by [answer], which cannot be stopped.
WheelCrossingSearch searchOf(
  Future<CrossingQueryResult> Function(CrossingQuery query) answer,
) =>
    (query, onProgress) => _FutureRun(answer(query));

class _FutureRun implements CrossingRun {
  _FutureRun(this.result);

  @override
  final Future<CrossingQueryResult> result;

  @override
  void cancel() {}
}
