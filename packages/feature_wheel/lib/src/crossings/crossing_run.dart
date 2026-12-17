import 'dart:async';
import 'dart:isolate';

import 'package:astro_core/astro_core.dart' show CrossingQueryResult;

/// Work for a crossing isolate: it computes the answer and reports progress, a
/// fraction from 0 to 1, through the callback. It is sent to the isolate, so it
/// may capture only values that can be sent.
typedef CrossingCompute = CrossingQueryResult Function(
  void Function(double fraction) onProgress,
);

/// One crossing computation in a background isolate (ARCH-1, ZOD-NFR-001).
///
/// `Isolate.run` returns no handle, so it cannot be stopped; this is started
/// with `Isolate.spawn` and [cancel] kills the isolate.
abstract interface class CrossingRun {
  /// The answer, or an error. After [cancel] it completes with
  /// [CrossingRunCanceled]; it never hangs.
  Future<CrossingQueryResult> get result;

  /// Kills the isolate now. Does nothing once the run has ended, and can be
  /// called again.
  void cancel();
}

/// The run was stopped by [CrossingRun.cancel].
final class CrossingRunCanceled implements Exception {
  /// A stopped run.
  const CrossingRunCanceled();

  @override
  String toString() => 'CrossingRunCanceled';
}

/// Runs [compute] in a new isolate. [onProgress] is called, on the calling
/// isolate, with each fraction [compute] reports, until the run ends or is
/// canceled.
CrossingRun startCrossingIsolate(
  CrossingCompute compute, {
  void Function(double fraction)? onProgress,
}) => _IsolateCrossingRun(compute, onProgress);

/// What the isolate sends when [CrossingCompute] throws.
final class _Failure {
  const _Failure(this.text);

  final String text;
}

void _entry((SendPort, CrossingCompute) message) {
  final (port, compute) = message;
  try {
    port.send(compute(port.send));
  } on Object catch (error) {
    port.send(_Failure('$error'));
  }
}

final class _IsolateCrossingRun implements CrossingRun {
  _IsolateCrossingRun(CrossingCompute compute, this._onProgress) {
    _start(compute);
  }

  final void Function(double fraction)? _onProgress;
  final _completer = Completer<CrossingQueryResult>();
  final _port = ReceivePort();
  Isolate? _isolate;
  bool _ended = false;

  @override
  Future<CrossingQueryResult> get result => _completer.future;

  Future<void> _start(CrossingCompute compute) async {
    _port.listen(_onMessage);
    try {
      final isolate = await Isolate.spawn(
        _entry,
        (_port.sendPort, compute),
        onError: _port.sendPort,
        onExit: _port.sendPort,
        errorsAreFatal: true,
      );
      _isolate = isolate;
      // Canceled while the isolate was still starting.
      if (_ended) isolate.kill(priority: Isolate.immediate);
    } on Object catch (error, stack) {
      _fail(error, stack);
    }
  }

  void _onMessage(Object? message) {
    if (_ended) return;
    switch (message) {
      case final double fraction:
        _onProgress?.call(fraction);
      case final CrossingQueryResult answer:
        _end();
        _completer.complete(answer);
      case _Failure(:final text):
        _fail(StateError('The crossing search failed: $text'));
      case [final Object error, ...]:
        _fail(StateError('The crossing search failed: $error'));
      case null:
        _fail(StateError('The crossing isolate ended with no answer.'));
    }
  }

  void _fail(Object error, [StackTrace? stack]) {
    if (_ended) return;
    _end();
    _completer.completeError(error, stack);
  }

  void _end() {
    _ended = true;
    _port.close();
  }

  @override
  void cancel() {
    if (_ended) return;
    _end();
    _isolate?.kill(priority: Isolate.immediate);
    // Nobody may be listening to a stop they asked for.
    _completer.future.ignore();
    _completer.completeError(const CrossingRunCanceled());
  }
}
