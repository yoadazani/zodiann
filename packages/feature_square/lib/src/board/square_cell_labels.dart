import 'package:flutter/rendering.dart' show CustomPainterSemantics;
import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode;
import 'package:shared_ui/shared_ui.dart'
    show DateFormatRule, ZodiannLocalizations;

import '../details/square_cell_details_text.dart';
import '../details/square_cell_facts.dart';

/// What a screen reader says about each cell of one square (ZOD-SQR-011): the
/// number, in date modes the long date (and time), and the highlight or Center
/// tag. Whether it is today or selected is added when the nodes are built.
///
/// Each label is built on its first read and kept, so nothing is built while
/// semantics are off. It also keeps the last node list, because Flutter asks
/// for it again on every scroll frame.
final class SquareCellLabels {
  /// The labels of a [side] × [side] square in [mode].
  SquareCellLabels(
    this._l, {
    required this.mode,
    required this.side,
    required this.anchor,
    required this.stepHours,
    required this.zone,
    required this.zoneRevision,
    required this._rule,
  });

  final ZodiannLocalizations _l;

  // The date-format rule the long dates were built with.
  final DateFormatRule _rule;

  /// The mode.
  final SquareMode mode;

  /// The side.
  final int side;

  /// The moment in the centre cell.
  final OffsetDateTime anchor;

  /// The hours one cell spans in date and time mode.
  final int stepHours;

  /// The zone date and time cells are shown in.
  final LocalTimeZone zone;

  /// Raised when the same [zone] may answer differently.
  final int zoneRevision;

  final Map<int, String> _built = {};
  Object? _nodesKey;
  List<CustomPainterSemantics> _nodes = const [];

  /// The label of cell [n].
  String operator [](int n) => _built[n] ??= _label(n);

  String _label(int n) {
    final facts = SquareCellFacts.of(n);
    final date = squareCellDateLines(
      _l,
      mode: mode,
      anchor: anchor,
      n: n,
      stepHours: stepHours,
      zone: zone,
      rule: _rule,
    )?.date;
    return [
      _l.squareTodayCellNumber(n),
      ?date,
      if (facts.isCenter || facts.category != null)
        squareCellTagLabel(_l, facts),
    ].join(', ');
  }

  /// Whether these labels are still the ones for these values.
  bool isFor({
    required SquareMode mode,
    required int side,
    required OffsetDateTime anchor,
    required int stepHours,
    required LocalTimeZone zone,
    required int zoneRevision,
    required String localeName,
    required bool monthFirst,
  }) =>
      mode == this.mode &&
      side == this.side &&
      anchor.instant == this.anchor.instant &&
      anchor.offsetMinutes == this.anchor.offsetMinutes &&
      stepHours == this.stepHours &&
      zone == this.zone &&
      zoneRevision == this.zoneRevision &&
      localeName == _l.localeName &&
      (mode == SquareMode.numbers || monthFirst == _rule.monthFirst);

  /// The node list for [key]: the last one while the key is equal, otherwise
  /// the result of [build].
  List<CustomPainterSemantics> nodes(
    Object key,
    List<CustomPainterSemantics> Function() build,
  ) {
    if (key != _nodesKey) {
      _nodesKey = key;
      _nodes = build();
    }
    return _nodes;
  }
}
