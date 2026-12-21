import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

/// The settings store the app was started with, set by `main()` through
/// `bootstrapOverrides` (ZOD-SET-003). `null` means nothing is saved, which is
/// what tests that pump `ZodiannApp` without overrides see; the real startup
/// always binds it (`bootstrap_theme_test.dart` pins that).
///
/// **App-level, not a feature contract:** feature packages never import the
/// app layer. The Settings panels (ZOD-SET-002 to 006) write their settings
/// through it, and ZOD-SET-007 builds `UserSettings` on the same store.
final Provider<SettingsStore?> settingsStoreProvider = Provider<SettingsStore?>(
  (ref) => null,
);
