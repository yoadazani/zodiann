import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode;

import '../state/square_derived.dart' show squareCellCount;
import 'square_cell_label.dart';
import 'square_grid_geometry.dart';

/// The time line's size, as a fraction of the date line's (`kit.css`
/// `.cell .t`: `.86em`).
const double squareTimeLineScale = 0.86;

/// The time line's opacity (`kit.css` `.cell .t`: `.78`).
const double squareTimeLineOpacity = 0.78;

/// Lays out one line of text (the date or time of a cell).
typedef SquareTextPainterFactory = TextPainter Function(
  String text,
  TextStyle style,
);

TextPainter _layOut(String text, TextStyle style) => TextPainter(
  text: TextSpan(text: text, style: style),
  textAlign: TextAlign.center,
  textDirection: TextDirection.ltr,
)..layout();

/// What a cell's text depends on: the label cache is valid for as long as its
/// key is equal.
@immutable
final class SquareLabelKey {
  /// A key.
  const SquareLabelKey({
    required this.mode,
    required this.side,
    required this.cellSize,
    required this.anchor,
    required this.stepHours,
    required this.zone,
    required this.style,
  });

  /// The mode.
  final SquareMode mode;

  /// The side.
  final int side;

  /// The cell size.
  final double cellSize;

  /// The anchor.
  final OffsetDateTime anchor;

  /// The hours one cell spans (date and time mode).
  final int stepHours;

  /// The zone date and time cells are shown in.
  final LocalTimeZone zone;

  /// The text style of the date or number line.
  final TextStyle style;

  @override
  bool operator ==(Object other) =>
      other is SquareLabelKey &&
      other.mode == mode &&
      other.side == side &&
      other.cellSize == cellSize &&
      other.anchor.instant == anchor.instant &&
      other.anchor.offsetMinutes == anchor.offsetMinutes &&
      other.stepHours == stepHours &&
      other.zone == zone &&
      other.style == style;

  @override
  int get hashCode => Object.hash(
    mode,
    side,
    cellSize,
    anchor.instant,
    anchor.offsetMinutes,
    stepHours,
    zone,
    style,
  );
}

/// One cell's text, laid out.
final class SquareLabelEntry {
  /// An entry.
  const SquareLabelEntry(this.label, this.primary, this.secondary);

  /// The text.
  final SquareCellLabel label;

  /// The number or date line.
  final TextPainter primary;

  /// The time line, in date and time mode.
  final TextPainter? secondary;
}

/// Every cell's text and its laid-out painters, built once (on the first
/// read, which is the first paint) and kept until [dispose]. Entry `n - 1` is
/// cell `n`.
///
/// It exists because laying out 3,721 labels (7,442 lines in date and time
/// mode) on every paint would make a later repaint, such as a selection
/// change, slow. The owner (the canvas's `State`) replaces it when [key]
/// changes and disposes the replaced one.
final class SquareLabelCache {
  /// A cache for [geometry]'s square. [painterFactory] is for tests that count
  /// layouts.
  SquareLabelCache({
    required this.geometry,
    required this.mode,
    required this.anchor,
    required this.stepHours,
    required this.zone,
    required this.style,
    SquareTextPainterFactory painterFactory = _layOut,
  }) : _painterFactory = painterFactory;

  /// The grid the labels are for.
  final SquareGridGeometry geometry;

  /// The mode.
  final SquareMode mode;

  /// The anchor.
  final OffsetDateTime anchor;

  /// The hours one cell spans (date and time mode).
  final int stepHours;

  /// The zone date and time cells are shown in.
  final LocalTimeZone zone;

  /// The text style of the number or date line, colour included.
  final TextStyle style;

  final SquareTextPainterFactory _painterFactory;
  List<SquareLabelEntry>? _entries;
  bool _disposed = false;

  /// What makes this cache valid.
  SquareLabelKey get key => SquareLabelKey(
    mode: mode,
    side: geometry.side,
    cellSize: geometry.cellSize,
    anchor: anchor,
    stepHours: stepHours,
    zone: zone,
    style: style,
  );

  /// The cells' text, laid out on the first read. Throws [StateError] after
  /// [dispose].
  List<SquareLabelEntry> get entries {
    if (_disposed) throw StateError('The label cache is disposed');
    return _entries ??= _build();
  }

  List<SquareLabelEntry> _build() {
    final color = style.color ?? const Color(0xFF000000);
    final timeStyle = style.copyWith(
      fontSize: (style.fontSize ?? 0) * squareTimeLineScale,
      color: color.withValues(alpha: color.a * squareTimeLineOpacity),
    );
    return [
      for (var n = 1; n <= squareCellCount(geometry.side); n++)
        _entry(n, timeStyle),
    ];
  }

  SquareLabelEntry _entry(int n, TextStyle timeStyle) {
    final label = squareCellLabel(
      mode: mode,
      anchor: anchor,
      n: n,
      stepHours: stepHours,
      zone: zone,
    );
    final time = label.secondary;
    return SquareLabelEntry(
      label,
      _painterFactory(label.primary, style),
      time == null ? null : _painterFactory(time, timeStyle),
    );
  }

  /// Disposes every painter. The cache cannot be read afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final e in _entries ?? const <SquareLabelEntry>[]) {
      e.primary.dispose();
      e.secondary?.dispose();
    }
    _entries = null;
  }
}
