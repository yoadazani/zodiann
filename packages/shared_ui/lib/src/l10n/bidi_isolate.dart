import 'package:flutter/widgets.dart';

/// The one home of the Unicode direction isolates (L-7, MASTER §13, ZOD-L10-006).
///
/// Latin-script names, dates, times and offsets stay left to right inside
/// Hebrew text, and are isolated so the neutral characters around them (a
/// comma, a parenthesis, a space) cannot reorder them. The isolation is done
/// at render time, by the widget that draws the text: never in the ARB strings
/// and never in `ZodiannLocalizations`, because the localized Excel export
/// reads the same strings and an isolate mark does not belong in a cell.
///
/// Two isolates are used (plan D2). A run of **unknown** direction (a saved
/// name, a file name) gets a first-strong isolate ([value]): Hebrew stays
/// right to left and Latin left to right, so nothing is ever forced. A
/// **known** left-to-right unit (a Latin literal, a date, a time, an offset)
/// gets a left-to-right isolate ([ltr]).
///
/// Every helper that takes a [BuildContext] returns the text as it is when the
/// ambient direction is left to right, so English is unchanged. The `...Always`
/// variants and [value] wrap in both directions.
abstract final class BidiIsolate {
  /// Left-to-right isolate.
  static const String lri = '\u2066';

  /// First-strong isolate.
  static const String fsi = '\u2068';

  /// Pop directional isolate: closes [lri] and [fsi].
  static const String pdi = '\u2069';

  /// Word joiner: no line break before or after it.
  static const String wordJoiner = '\u2060';

  static const String _noBreakSpace = '\u00A0';

  // A Latin word: letters A-Z, a-z and Delta, then letters or digits. Further
  // words join it through one space (before a letter), or one of `. / _ + -`
  // (before a letter or digit), each joiner optionally followed by a word
  // joiner. A hyphen after Hebrew is not part of a run (`ל-Excel`).
  static final RegExp _run = RegExp(
    r'[A-Za-z\u0394][A-Za-z0-9\u0394]*'
    r'(?:(?: (?=[A-Za-z\u0394])|[./_+\-]\u2060?(?=[A-Za-z0-9\u0394]))'
    r'[A-Za-z0-9\u0394]+)*',
  );

  static bool _rtl(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl;

  /// [text] in a first-strong isolate, in both directions. For a run whose
  /// direction is not known: a saved name, a file name.
  static String value(String text) => '$fsi$text$pdi';

  /// [text] in a first-strong isolate when the paragraph is right to left: a
  /// name drawn in a Hebrew screen. Unchanged in English.
  static String valueFor(BuildContext context, String text) =>
      _rtl(context) ? value(text) : text;

  /// [text] as one left-to-right unit, when the paragraph is right to left.
  static String ltr(BuildContext context, String text) =>
      _rtl(context) ? ltrAlways(text) : text;

  /// [text] as one left-to-right unit, in both directions. For the sites that
  /// have always wrapped in English too (the wheel's zone label, the Language
  /// and region zone, the legend's angle list).
  static String ltrAlways(String text) => '$lri$text$pdi';

  /// A time-zone name as one unit whose line may break before or after it,
  /// never inside it: a word joiner after each slash. Gated like [ltr].
  static String zoneName(BuildContext context, String name) =>
      _rtl(context) ? zoneNameAlways(name) : name;

  /// [zoneName] in both directions.
  static String zoneNameAlways(String name) =>
      ltrAlways(name.replaceAll('/', '/$wordJoiner'));

  /// A date, a time or a date and time as one unit that never wraps: every
  /// space inside it becomes a no-break space (plan D7). Gated like [ltr].
  static String unit(BuildContext context, String text) =>
      _rtl(context) ? unitAlways(text) : text;

  /// [unit] in both directions, for the callers that hold no context.
  static String unitAlways(String text) =>
      ltrAlways(text.replaceAll(' ', _noBreakSpace));

  /// [text] with the first match of [span] as one left-to-right unit (the
  /// Gann formula inside a Hebrew sentence, plan D4). Gated like [ltr]; the
  /// text is returned as it is when nothing matches.
  static String ltrSpan(BuildContext context, String text, Pattern span) {
    if (!_rtl(context)) return text;
    final match = span.allMatches(text).firstOrNull;
    if (match == null) return text;
    return '${text.substring(0, match.start)}'
        '${ltrAlways(match.group(0)!)}'
        '${text.substring(match.end)}';
  }

  /// [text] with each Latin run as one left-to-right unit, when the paragraph
  /// is right to left. A run that already sits inside an isolate is left alone,
  /// so applying it twice changes nothing.
  static String latinRuns(BuildContext context, String text) {
    if (!_rtl(context)) return text;
    final out = StringBuffer();
    var last = 0;
    var depth = 0;
    var scanned = 0;
    for (final match in _run.allMatches(text)) {
      for (; scanned < match.start; scanned++) {
        depth += _depthChange(text.codeUnitAt(scanned));
      }
      out.write(text.substring(last, match.start));
      final run = match.group(0)!;
      out.write(depth > 0 ? run : ltrAlways(run));
      last = match.end;
    }
    out.write(text.substring(last));
    return out.toString();
  }

  /// The Latin runs [latinRuns] would isolate in [text], in order.
  static List<String> findRuns(String text) => [
    for (final m in _run.allMatches(text)) m.group(0)!,
  ];

  // U+2066 to U+2068 open an isolate, U+2069 closes one.
  static int _depthChange(int unit) {
    if (unit >= 0x2066 && unit <= 0x2068) return 1;
    if (unit == 0x2069) return -1;
    return 0;
  }
}
