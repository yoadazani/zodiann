import 'package:astro_core/astro_core.dart'
    show CrossingQuery, CrossingQueryResult;
import 'package:flutter/foundation.dart';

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

/// Runs one query at a time. A running query cannot be stopped (Stop is
/// ZOD-NFR-001's), so while one runs only the newest next one is remembered and
/// the superseded answer is dropped.
final class CrossingSearch extends ChangeNotifier {
  /// A search over [_run].
  CrossingSearch(this._run);

  final WheelCrossingSearch _run;

  CrossingSearchState _state = const CrossingSearchComputing();
  CrossingQuery? _next;
  bool _running = false;
  bool _disposed = false;

  /// The state of the newest request.
  CrossingSearchState get state => _state;

  /// Asks for [query], replacing any request still waiting.
  void request(CrossingQuery query) {
    _next = query;
    _show(const CrossingSearchComputing());
    if (!_running) _start();
  }

  Future<void> _start() async {
    _running = true;
    while (!_disposed && _next != null) {
      final query = _next!;
      _next = null;
      CrossingSearchState answer;
      try {
        answer = CrossingSearchDone(await _run(query));
      } catch (error) {
        debugPrint('zodiann crossings: the search failed: $error');
        answer = const CrossingSearchError();
      }
      if (!_disposed && _next == null) _show(answer);
    }
    _running = false;
  }

  void _show(CrossingSearchState state) {
    if (identical(state, _state)) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
