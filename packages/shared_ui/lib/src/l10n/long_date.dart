import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/zodiann_localizations.dart';

/// Full dates in the interface language (L-13). The pattern is a translation
/// key; month and weekday names come from `intl`, whose date symbols the
/// Material localization delegates load.
///
/// INTERIM: ZOD-L10-010 centralises date formatting and the English date-order
/// setting.
extension ZodiannDates on ZodiannLocalizations {
  /// The full date of [wall], a UTC-flagged carrier of calendar fields:
  /// "Monday, 31 August 2026".
  String longDate(DateTime wall) =>
      DateFormat(longDatePattern, localeName).format(wall);
}
