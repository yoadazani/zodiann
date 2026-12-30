import 'package:material_ui/material_ui.dart';

/// What the Language control (ZOD-SET-002) lets the user pick, and what is
/// saved under `languageKey` (ZOD-L10-003, L-3).
///
/// [system] follows the device: the device language is resolved at each launch
/// and when the choice is made (a device change while the app runs applies at
/// the next launch). [hebrew] and [english] are fixed.
enum LanguageChoice {
  /// Follow the device language (English when it asks for nothing supported).
  system,

  /// Hebrew, whatever the device says.
  hebrew,

  /// English, whatever the device says.
  english,
}

/// The value saved for [choice]: `system`, `he` or `en`. Never display text.
String languageChoiceName(LanguageChoice choice) => switch (choice) {
  LanguageChoice.system => 'system',
  LanguageChoice.hebrew => 'he',
  LanguageChoice.english => 'en',
};

/// The choice saved under [name], or null for null or anything unknown (the
/// caller then treats it as a first launch).
LanguageChoice? languageChoiceFromName(String? name) {
  for (final choice in LanguageChoice.values) {
    if (languageChoiceName(choice) == name) return choice;
  }
  return null;
}

/// The concrete choice that shows [locale]: Hebrew for `he`, English for
/// anything else (the app supports exactly those two, L-1).
LanguageChoice concreteChoiceFor(Locale locale) => locale.languageCode == 'he'
    ? LanguageChoice.hebrew
    : LanguageChoice.english;
