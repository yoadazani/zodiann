import 'package:astro_core/astro_core.dart'
    show CrossingQuery, CrossingQueryResult;
import 'package:flutter/foundation.dart';

import 'crossing_run.dart';
import 'crossing_search_provider.dart';

/// What the degree-crossings results area shows (ZOD-WHL-021).
sealed class CrossingSearchState {
  const CrossingSearchState();
}

/// The newest request has no answer yet.
final class CrossingSearchComputing extends CrossingSearchState {
  /// The computing state.
  const CrossingSearchComputing();
}

/// The newest request was answered.
final class CrossingSearchDone extends CrossingSearchState {
  /// An answer.
  const CrossingSearchDone(this.result);

  /// Rows, a rejection or a failure.
  final CrossingQueryResult result;
}

/// The newest request threw.
final class CrossingSearchError extends CrossingSearchState {
  /// The error state.
  const CrossingSearchError();
}

/// The newest request was stopped (ZOD-NFR-001). It has no rows.
final class CrossingSearchStopped extends CrossingSearchState {
  /// The stopped state.
  const CrossingSearchStopped();
}

/// Runs one query at a time and can stop it. A new [request] stops the running
/// query and starts at once, so only the newest request is ever answered;
/// [dispose] stops it too.
final class CrossingSearch extends ChangeNotifier {
  /// A search over [_run].
  CrossingSearch(this._run);

  final WheelCrossingSearch _run;

  CrossingSearchState _state = const CrossingSearchComputing();
  CrossingRun? _current;
  // Every request takes the next number; a result or progress of an older one
  // is dropped.
  int _generation = 0;
  double _progress = 0;
  bool _disposed = false;

  /// The state of the newest request.
  CrossingSearchState get state => _state;

  /// How much of the running query is done, 0 to 1; 0 when none runs.
  double get progress => _progress;

  /// Changes with every [request], the first included, which `state` alone
  /// cannot tell: a request while one runs leaves it computing.
  int get runId => _generation;

  /// Asks for [query], stopping any query still running.
  void request(CrossingQuery query) {
    _current?.cancel();
    _current = null;
    final generation = ++_generation;
    _progress = 0;
    _state = const CrossingSearchComputing();
    notifyListeners();
    _start(query, generation);
  }

  /// Stops the running query and shows [CrossingSearchStopped]. Does nothing
  /// when none runs.
  void stop() {
    final run = _current;
    if (run == null) return;
    _generation++;
    _current = null;
    _progress = 0;
    run.cancel();
    _show(const CrossingSearchStopped());
  }

  Future<void> _start(CrossingQuery query, int generation) async {
    final CrossingRun run;
    try {
      run = _run(query, (fraction) {
        if (_disposed || generation != _generation) return;
        _progress = fraction;
        notifyListeners();
      });
    } catch (error) {
      debugPrint('zodiann crossings: the search failed to start: $error');
      _answer(const CrossingSearchError(), generation);
      return;
    }
    _current = run;
    CrossingSearchState answer;
    try {
      answer = CrossingSearchDone(await run.result);
    } on CrossingRunCanceled {
      return;
    } catch (error) {
      debugPrint('zodiann crossings: the search failed: $error');
      answer = const CrossingSearchError();
    }
    _answer(answer, generation);
  }

  void _answer(CrossingSearchState answer, int generation) {
    if (_disposed || generation != _generation) return;
    _current = null;
    _progress = 0;
    _show(answer);
  }

  void _show(CrossingSearchState state) {
    if (_disposed || identical(state, _state)) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _current?.cancel();
    _current = null;
    super.dispose();
  }
}
