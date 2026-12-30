import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The language the app was started in (ZOD-L10-002), set by `main()` through
/// `bootstrapOverrides`. `null` follows the device with English as the
/// fallback, which is what tests that pump `ZodiannApp` without overrides see.
///
/// Only the starting value: the language the app shows now is
/// [appLocaleProvider].
final Provider<Locale?> initialAppLocaleProvider = Provider<Locale?>(
  (ref) => null,
);

/// The language the app shows now. It starts as [initialAppLocaleProvider] and
/// changes in place, only through `languageChoiceProvider` (ZOD-L10-003), which
/// sets it together with the language choice and saves the choice under
/// `languageKey`; "Delete all data" and a backup import go through the same
/// provider.
///
/// **App-level, not a feature contract** (feature packages never import the
/// app layer).
final NotifierProvider<AppLocaleController, Locale?> appLocaleProvider =
    NotifierProvider<AppLocaleController, Locale?>(AppLocaleController.new);

/// Holds the language the app shows. It does not save anything: the saved
/// language belongs to `loadLanguageStart` and the settings store.
final class AppLocaleController extends Notifier<Locale?> {
  @override
  Locale? build() => ref.read(initialAppLocaleProvider);

  /// Shows [locale]; `null` follows the device.
  void set(Locale? locale) => state = locale;
}
