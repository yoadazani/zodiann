import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import '../storage/settings_store_provider.dart';

/// Where the theme choice is saved: `system`, `dark` or `light` (the
/// [ThemeMode] names, never display text).
///
/// **One owner for this setting.** [themeModeFromName], [themeModeName] and
/// [loadThemeMode] are the only reader and writer of the key. ZOD-SET-007
/// (`UserSettings`) must include or migrate it (as it does the language), by
/// calling these rather than re-implementing the value format, and must stop
/// the controller writing the key itself in the same change, so the theme is
/// never stored twice and a saved preference is never lost.
const SettingsKey<String> themeKey = SettingsKey<String>('theme');

/// The [ThemeMode] saved under [name]; null or anything unknown (a
/// hand-edited or newer-app value) is [ThemeMode.system].
ThemeMode themeModeFromName(String? name) {
  for (final mode in ThemeMode.values) {
    if (mode.name == name) return mode;
  }
  return ThemeMode.system;
}

/// The value saved for [mode].
String themeModeName(ThemeMode mode) => mode.name;

/// The saved theme mode. An unset, invalid, wrong-typed or unreadable value
/// is [ThemeMode.system] and writes nothing: there is nothing to detect.
/// Storage failures never stop the app; the store itself reports them to the
/// banner (ZOD-NFR-014). Other errors are bugs and propagate.
Future<ThemeMode> loadThemeMode(SettingsStore store) async {
  try {
    return themeModeFromName(await store.read(themeKey));
  } on StorageException {
    return ThemeMode.system;
  }
}

/// The mode the app started in, set by `main()` through `bootstrapOverrides`
/// (the saved one), so the first frame is already in the right theme.
final Provider<ThemeMode> initialThemeModeProvider = Provider<ThemeMode>(
  (ref) => ThemeMode.system,
);

/// The app's theme mode: follow the device (default), or force dark or light.
///
/// Setting it re-themes the running app immediately, with no restart, and
/// saves it under [themeKey] through [settingsStoreProvider].
///
/// **App-level, not a feature contract.** Feature packages never import the
/// app layer, and only the app and its Settings screen read the theme. It is
/// app-wide state, not screen state (ARCH-3).
final class ThemeModeController extends Notifier<ThemeMode> {
  // Writes run one after another, so the last choice is the last one stored.
  Future<void> _pending = Future<void>.value();

  @override
  ThemeMode build() => ref.read(initialThemeModeProvider);

  /// Completes when every write queued so far has finished; never throws (the
  /// writes swallow storage failures and route bugs to the zone). ZOD-DAT-010
  /// awaits it so a write queued just before "Delete all data" cannot land
  /// after the clear.
  Future<void> settled() => _pending;

  /// Back to the first-launch theme (follow the system) without writing: a
  /// fresh install has no saved theme. Used after "Delete all data".
  void reset() => state = ThemeMode.system;

  /// Switches the app to [mode] and saves it. Choosing the current mode does
  /// nothing. A failed write keeps the new mode for the session: the store has
  /// already reported it to the banner.
  void set(ThemeMode mode) {
    if (mode == state) return;
    state = mode;
    final store = ref.read(settingsStoreProvider);
    if (store == null) return;
    _pending = _pending.then((_) => _save(store, mode));
  }

  Future<void> _save(SettingsStore store, ThemeMode mode) async {
    try {
      await store.write(themeKey, themeModeName(mode));
    } on StorageException {
      // Not saved; reported by the store.
    } catch (e, st) {
      // A bug: surface it without breaking the chain of later writes.
      Zone.current.handleUncaughtError(e, st);
    }
  }
}

/// See [ThemeModeController].
final NotifierProvider<ThemeModeController, ThemeMode> themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
