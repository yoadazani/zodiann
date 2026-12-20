// ZOD-UI-015, test only: the text a golden case shows, per language. Labels
// come from `ZodiannLocalizations` where a key fits; anything else a case
// needs is a literal pair in the case itself, written through `pick`. This is
// test fixture text, never product copy.
import 'dart:ui' show Locale;

import 'package:shared_ui/shared_ui.dart';

class GoldenCopy {
  /// The copy for one language.
  GoldenCopy({required this.hebrew})
    : l10n = lookupZodiannLocalizations(Locale(hebrew ? 'he' : 'en'));

  /// Whether the case renders in Hebrew.
  final bool hebrew;

  /// The app's own strings in the case's language.
  final ZodiannLocalizations l10n;

  /// [en] in English, [he] in Hebrew.
  String pick(String en, String he) => hebrew ? he : en;

  // Test fixture text with no ARB key; never product copy.
  String get cancel => pick('Cancel', 'ביטול');
  String get delete => pick('Delete', 'מחיקה');
}
