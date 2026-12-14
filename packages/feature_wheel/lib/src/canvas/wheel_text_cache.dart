import 'package:flutter/painting.dart'
    show StrutStyle, TextDirection, TextPainter, TextSpan;

typedef _Key = (TextSpan, TextDirection, StrutStyle?);

/// The wheel's laid-out labels, kept from one paint to the next: a drag moves
/// every label but changes almost none, and laying them out again on every
/// frame was most of the painting time (ZOD-NFR-002).
///
/// It holds what the latest paint asked for, so it never grows past one frame
/// of labels, however often their text changes.
final class WheelTextCache {
  Map<_Key, TextPainter> _last = {};
  Map<_Key, TextPainter> _current = {};
  bool _disposed = false;

  /// How many painters it holds.
  int get length => _last.length + _current.length;

  /// A laid-out painter for [span]: the same one for equal arguments. The cache
  /// owns it, so the caller paints it and never disposes it.
  ///
  /// Throws [StateError] after [dispose].
  TextPainter painterFor(
    TextSpan span, {
    required TextDirection textDirection,
    StrutStyle? strutStyle,
  }) {
    if (_disposed) throw StateError('The text cache is disposed');
    final key = (span, textDirection, strutStyle);
    return _current[key] ??=
        _last.remove(key) ??
        (TextPainter(
          text: span,
          textDirection: textDirection,
          strutStyle: strutStyle,
        )..layout());
  }

  /// Ends a paint: disposes every painter not asked for since the last one.
  void endPaint() {
    _disposeAll(_last);
    final emptied = _last;
    _last = _current;
    _current = emptied;
  }

  /// Disposes every painter, so the next paint lays its labels out again.
  void clear() {
    _disposeAll(_last);
    _disposeAll(_current);
  }

  /// Disposes every painter and ends the cache.
  void dispose() {
    clear();
    _disposed = true;
  }

  static void _disposeAll(Map<_Key, TextPainter> painters) {
    for (final painter in painters.values) {
      painter.dispose();
    }
    painters.clear();
  }
}
