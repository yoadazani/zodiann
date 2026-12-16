import 'package:flutter/foundation.dart' show immutable, visibleForTesting;
import 'package:flutter/painting.dart';

import 'package:shared_ui/shared_ui.dart' show SquareColors;
import 'package:gann_core/gann_core.dart'
    show
        HighlightCategory,
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;

import 'square_cell_label.dart';
import 'square_grid_geometry.dart';
import 'square_highlight_style.dart';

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
    this.zoneRevision = 0,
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

  /// Raised when the same [zone] may answer differently.
  final int zoneRevision;

  /// The text style of the date or number line. Only what changes the layout
  /// counts: a different colour is the same key (a theme change recolours the
  /// laid-out labels, [SquareLabelCache.recolor], it does not lay them out
  /// again, which would happen on every frame of the theme animation).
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
      other.zoneRevision == zoneRevision &&
      other.style.compareTo(style).index < RenderComparison.layout.index;

  @override
  int get hashCode => Object.hash(
    mode,
    side,
    cellSize,
    anchor.instant,
    anchor.offsetMinutes,
    stepHours,
    zone,
    zoneRevision,
    style.fontSize,
    style.fontFamily,
    style.fontWeight,
    style.height,
    style.letterSpacing,
  );
}

/// One cell's text, laid out.
final class SquareLabelEntry {
  /// An entry.
  const SquareLabelEntry(
    this.label,
    this.primary,
    this.secondary,
    this.highlight,
  );

  /// The text.
  final SquareCellLabel label;

  /// The number or date line.
  final TextPainter primary;

  /// The time line, in date and time mode.
  final TextPainter? secondary;

  /// The cell's highlight category, from its position (SQ-12 to SQ-15), or
  /// null for a plain cell and the centre.
  final HighlightCategory? highlight;
}

/// Each cell's text and its laid-out painters, built when the cell is first
/// asked for ([entryAt]) and kept until [dispose].
///
/// It exists because laying out 3,721 labels (7,442 lines in date and time
/// mode) on every paint would make a later repaint, such as a selection
/// change, slow; and because only the cells in view are asked for, a new
/// cache costs what the cells in view cost, not the whole square. The owner
/// (the canvas's `State`) replaces it when [key] changes and disposes the
/// replaced one.
final class SquareLabelCache {
  /// A cache for [geometry]'s square. [painterFactory] is for tests that count
  /// layouts.
  SquareLabelCache({
    required this.geometry,
    required this.mode,
    required this.anchor,
    required this.stepHours,
    required this.zone,
    this.zoneRevision = 0,
    required this._style,
    required this._colors,
    required this._centerInk,
    @visibleForTesting this._painterFactory = _layOut,
  });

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

  /// The revision of [zone] the labels were laid out with.
  final int zoneRevision;

  /// The text style of the number or date line; it must carry a colour.
  TextStyle get style => _style;
  TextStyle _style;

  /// The cell colours: highlighted cells take their `-ink` from here.
  SquareColors get colors => _colors;
  SquareColors _colors;

  /// The ink of the centre cell's text: the theme's `text`, which
  /// [SquareColors] does not hold.
  Color get centerInk => _centerInk;
  Color _centerInk;

  final SquareTextPainterFactory _painterFactory;
  late final List<SquareLabelEntry?> _slots = List.filled(
    geometry.side * geometry.side,
    null,
  );
  final Map<HighlightCategory, TextPainter> _marks = {};
  bool _disposed = false;

  /// What makes this cache valid.
  SquareLabelKey get key => SquareLabelKey(
    mode: mode,
    side: geometry.side,
    cellSize: geometry.cellSize,
    anchor: anchor,
    stepHours: stepHours,
    zone: zone,
    zoneRevision: zoneRevision,
    style: style,
  );

  /// Cell [n]'s text, laid out on the first request. Throws [StateError]
  /// after [dispose].
  SquareLabelEntry entryAt(int n) {
    if (_disposed) throw StateError('The label cache is disposed');
    return _slots[n - 1] ??= _entry(n);
  }

  /// Cell [n]'s highlight category (SQ-12 to SQ-15), or null for a plain cell
  /// and the centre. It depends on the position only, so nothing is laid out.
  HighlightCategory? highlightOf(int n) => classifyHighlight(spiralCell(n));

  /// Every cell's text, all laid out. Only tests read it: the layers ask for
  /// the cells they paint ([entryAt]). Throws [StateError] after [dispose].
  @visibleForTesting
  List<SquareLabelEntry> get entries => [
    for (var n = 1; n <= geometry.side * geometry.side; n++) entryAt(n),
  ];

  /// The style of cell [n]'s number or date line: the base style, for a
  /// highlighted cell its `-ink` at weight 500 (MASTER §8), and for the centre
  /// [centerInk] at weight 600 (`kit.css` `.cell.center`).
  TextStyle _primaryStyleOf(
    int n,
    HighlightCategory? category,
    TextStyle base,
    SquareColors colors,
    Color centerInk,
  ) {
    if (n == 1) {
      return base.copyWith(color: centerInk, fontWeight: squareCenterWeight);
    }
    if (category == null) return base;
    return base.copyWith(
      color: squareHighlightInk(category, colors),
      fontWeight: squareHighlightWeight,
    );
  }

  /// The time line in colour [ink]: smaller and fainter, and always in the
  /// base weight (`.cell .t`: 400), also on a highlighted cell and the centre.
  TextStyle _timeStyleOf(Color ink, TextStyle base) {
    return base.copyWith(
      fontSize: (base.fontSize ?? 0) * squareTimeLineScale,
      color: ink.withValues(alpha: ink.a * squareTimeLineOpacity),
    );
  }

  /// The style of the mark of a cell of [category]: small, in the cell's ink,
  /// faint.
  TextStyle _markStyleOf(
    HighlightCategory category,
    TextStyle base,
    SquareColors colors,
  ) {
    final ink = squareHighlightInk(category, colors);
    return base.copyWith(
      fontSize: squareMarkFontSize,
      height: 1,
      fontWeight: squareMarkWeight,
      color: ink.withValues(alpha: ink.a * squareMarkOpacity),
    );
  }

  /// The laid-out mark of [category], or null if it carries none. Each is laid
  /// out on the first request and kept until [dispose]. Throws [StateError]
  /// after it.
  TextPainter? markFor(HighlightCategory category) {
    if (_disposed) throw StateError('The label cache is disposed');
    final mark = squareHighlightMark(category);
    if (mark == null) return null;
    return _marks[category] ??= _painterFactory(
      mark,
      _markStyleOf(category, _style, _colors),
    );
  }

  /// Gives the labels and marks [newStyle]'s colour, [newColors]' inks and the
  /// centre [newCenterInk], without laying them out again. [newStyle] must
  /// differ from the current style in colour only (the same [key]). The owner
  /// calls it when a theme change moves the ink colours.
  void recolor(TextStyle newStyle, SquareColors newColors, Color newCenterInk) {
    if (_disposed) throw StateError('The label cache is disposed');
    assert(
      newStyle.compareTo(_style).index < RenderComparison.layout.index,
      'recolor changes the colour only',
    );
    _style = newStyle;
    _colors = newColors;
    _centerInk = newCenterInk;
    for (final MapEntry(key: category, value: painter) in _marks.entries) {
      painter.text = TextSpan(
        text: squareHighlightMark(category),
        style: _markStyleOf(category, newStyle, newColors),
      );
    }
    for (final (i, e) in _slots.indexed) {
      if (e == null) continue;
      final primaryStyle = _primaryStyleOf(
        i + 1,
        e.highlight,
        newStyle,
        newColors,
        newCenterInk,
      );
      e.primary.text = TextSpan(text: e.label.primary, style: primaryStyle);
      e.secondary?.text = TextSpan(
        text: e.label.secondary,
        style: _timeStyleOf(primaryStyle.color!, newStyle),
      );
    }
  }

  SquareLabelEntry _entry(int n) {
    final label = squareCellLabel(
      mode: mode,
      anchor: anchor,
      n: n,
      stepHours: stepHours,
      zone: zone,
    );
    final category = highlightOf(n);
    final primaryStyle = _primaryStyleOf(
      n,
      category,
      _style,
      _colors,
      _centerInk,
    );
    final time = label.secondary;
    return SquareLabelEntry(
      label,
      _painterFactory(label.primary, primaryStyle),
      time == null
          ? null
          : _painterFactory(time, _timeStyleOf(primaryStyle.color!, _style)),
      category,
    );
  }

  /// Disposes every painter. The cache cannot be read afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final (i, e) in _slots.indexed) {
      if (e == null) continue;
      e.primary.dispose();
      e.secondary?.dispose();
      _slots[i] = null;
    }
    for (final painter in _marks.values) {
      painter.dispose();
    }
    _marks.clear();
  }
}
