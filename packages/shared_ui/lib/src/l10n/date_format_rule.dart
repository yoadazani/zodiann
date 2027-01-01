import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart' as gann;
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/zodiann_localizations.dart';
import 'bidi_isolate.dart';
import 'date_order.dart';
import 'date_order_scope.dart';

/// A calendar date read from text: a real date, years 0 to 9999.
typedef ParsedDate = ({int year, int month, int day});

/// A date and a wall-clock time read from text.
typedef ParsedDateTime = ({int year, int month, int day, int hour, int minute});

/// The one rule every displayed and typed date follows (L-12, ZOD-L10-010).
///
/// Hebrew is always day.month.year (`d.m.yyyy` in fields, `d.m.yy` in cells).
/// English follows the user's [order]: `dd/mm/yyyy` or `mm/dd/yyyy` in fields,
/// `d.m.yy` or `m.d.yy` in cells. Western digits and 24-hour time in both (L-13).
///
/// Dates passed in are UTC-flagged carriers of calendar or wall-clock fields
/// (as `localWallClock` returns). A plain value: [==] compares the language and
/// the order, so a widget can tell when the rule really changed.
@immutable
final class DateFormatRule {
  /// The rule for the interface language [hebrew] and the saved [order].
  const DateFormatRule({
    required this.hebrew,
    this.order = DateOrder.dayMonthYear,
  });

  /// The rule in force at [context]: the interface language from
  /// `Localizations`, the order from the nearest [DateOrderScope].
  factory DateFormatRule.of(BuildContext context) => DateFormatRule(
    hebrew: Localizations.localeOf(context).languageCode == 'he',
    order: DateOrderScope.of(context),
  );

  /// Whether the interface language is Hebrew.
  final bool hebrew;

  /// The saved English order; Hebrew ignores it.
  final DateOrder order;

  /// Whether the month is shown before the day: English with month/day/year.
  bool get monthFirst => !hebrew && order == DateOrder.monthDayYear;

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// The date of [wall] as a field shows it: `4.1.2024`, `04/01/2024` or
  /// `01/04/2024`.
  String formatDate(DateTime wall) {
    final year = wall.year.toString().padLeft(4, '0');
    if (hebrew) return '${wall.day}.${wall.month}.$year';
    final (first, second) = monthFirst
        ? (wall.month, wall.day)
        : (wall.day, wall.month);
    return '${_two(first)}/${_two(second)}/$year';
  }

  /// The 24-hour time of [wall], `HH:mm`.
  String formatTime(DateTime wall) => '${_two(wall.hour)}:${_two(wall.minute)}';

  /// The date, a space, then the time.
  String formatDateTime(DateTime wall) =>
      '${formatDate(wall)} ${formatTime(wall)}';

  /// [text], a date, a time or both as [formatDate], [formatTime] and
  /// [formatDateTime] give them, ready for a sentence (ZOD-L10-006, L-7). In
  /// Hebrew it is one left-to-right unit that never wraps (no-break spaces
  /// inside an isolate), so the neutral characters around it cannot reorder
  /// it; in English it is [text] as it is. Never for the text of a field, or
  /// for anything parsed or exported.
  String shown(String text) => hebrew ? BidiIsolate.unitAlways(text) : text;

  /// The date of [date] as a Square cell shows it (T-FMT-1): `4.1.24`, or
  /// `1.4.24` in English month-first.
  String formatCellDate(DateTime date) =>
      gann.formatCellDate(date, monthFirst: monthFirst);

  /// The full date with the weekday in [l]'s language: "Monday, 31 August 2026",
  /// "Monday, August 31, 2026" in English month-first.
  String longDate(ZodiannLocalizations l, DateTime wall) => DateFormat(
    monthFirst ? l.longDatePatternMonthFirst : l.longDatePattern,
    l.localeName,
  ).format(wall);

  // Built once. The gap between the date and the time is spaces, tabs or
  // non-breaking spaces (a paste or a keyboard may give a tab or a no-break
  // space), never a line break.
  static final _heDate = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');
  static final _enDate = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$');
  static final _heDateTime = RegExp(
    r'^(\d{1,2})\.(\d{1,2})\.(\d{4})[ \t\u00A0]+(\d{1,2}):(\d{2})$',
  );
  static final _enDateTime = RegExp(
    r'^(\d{1,2})/(\d{1,2})/(\d{4})[ \t\u00A0]+(\d{1,2}):(\d{2})$',
  );

  RegExp get _dateRe => hebrew ? _heDate : _enDate;
  RegExp get _dateTimeRe => hebrew ? _heDateTime : _enDateTime;

  ParsedDate? _fields(RegExpMatch m) {
    final a = int.parse(m[1]!);
    final b = int.parse(m[2]!);
    final year = int.parse(m[3]!);
    final (day, month) = monthFirst ? (b, a) : (a, b);
    if (month < 1 || month > 12 || day < 1) return null;
    final probe = DateTime.utc(year, month, day);
    if (probe.month != month || probe.day != day) return null;
    return (year: year, month: month, day: day);
  }

  /// Reads [text] in this rule's field format, or null when it is not a real
  /// date in it. Strict: the separator, the order and four year digits.
  ParsedDate? parseDate(String text) {
    final m = _dateRe.firstMatch(text.trim());
    return m == null ? null : _fields(m);
  }

  /// Reads [text] as a date and a 24-hour time, or null when it is not a real
  /// date and time in this rule's format (hours 0 to 23, minutes 0 to 59).
  ParsedDateTime? parseDateTime(String text) {
    final m = _dateTimeRe.firstMatch(text.trim());
    if (m == null) return null;
    final date = _fields(m);
    final hour = int.parse(m[4]!);
    final minute = int.parse(m[5]!);
    if (date == null || hour > 23 || minute > 59) return null;
    return (
      year: date.year,
      month: date.month,
      day: date.day,
      hour: hour,
      minute: minute,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DateFormatRule && other.hebrew == hebrew && other.order == order;

  @override
  int get hashCode => Object.hash(hebrew, order);

  @override
  String toString() => 'DateFormatRule(hebrew: $hebrew, order: $order)';
}
