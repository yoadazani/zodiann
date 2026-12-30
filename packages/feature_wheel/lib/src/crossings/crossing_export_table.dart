import 'package:astro_core/astro_core.dart' show BodyMotion, Crossing;
import 'package:gann_core/gann_core.dart' show LocalTimeZone, localWallClock;
import 'package:shared_ui/shared_ui.dart';

import 'crossing_filter.dart';
import 'crossing_row.dart';

/// The degree-crossings table as text for the export (ZOD-XLS-013): the five
/// headers of the on-screen table and a row of text per crossing, written with
/// the formatters the on-screen rows use, so the text is the same.
///
/// The date and time cell is the table's, in the order of [rule]:
/// `dd/MM/yyyy  HH:mm`, `MM/dd/yyyy  HH:mm` in English month-first, or
/// `d.M.yyyy  HH:mm` in Hebrew. The motion is the word, with `℞` before
/// it for a retrograde and the node's mean motion, as the table marks it.
///
/// A record, so the wheel does not depend on the export package.
({List<String> headers, List<List<String>> rows}) crossingExportTable(
  List<Crossing> crossings,
  ZodiannLocalizations l10n,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) {
  final headers = [
    l10n.crossingsColumnDateTime,
    l10n.tableColumnBody,
    l10n.tableColumnSign,
    l10n.crossingsFilterDegree,
    l10n.tableColumnMotion,
  ];
  final rows = <List<String>>[];
  for (final crossing in crossings) {
    final wall = localWallClock(crossingDisplayInstant(crossing), zone);
    final position = crossingPosition(crossing);
    rows.add([
      '${rule.formatDate(wall)}  ${rule.formatTime(wall)}',
      l10n.bodyName(crossing.body),
      l10n.signName(position.sign),
      wholeDegree(position.degree),
      _motion(l10n, crossingMotion(crossing)),
    ]);
  }
  return (headers: headers, rows: rows);
}

// The mark is the bare `℞` (U+211E): the table draws it with a text-style
// variation selector for its font, which a spreadsheet cell does not need.
String _motion(ZodiannLocalizations l10n, BodyMotion motion) =>
    switch (motion) {
      BodyMotion.direct => l10n.motionDirect,
      BodyMotion.retrograde => '\u211E ${l10n.motionRetrograde}',
      BodyMotion.meanRetrograde => '\u211E ${l10n.motionMean}',
    };
