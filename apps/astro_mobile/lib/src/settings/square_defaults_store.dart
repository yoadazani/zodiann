import 'dart:async';

import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_storage/shared_storage.dart';

import '../storage/settings_store_provider.dart';

/// Where the default mode is saved: `numbers`, `dates` or `datetime` (the
/// [SquareMode] names, never display text).
///
/// **One owner for these three keys** ([squareDefaultModeKey],
/// [squareDefaultSizeKey], [squareDefaultStepHoursKey]): this file's constants
/// and [loadSquareDefaults] are the only reader and writer. ZOD-SET-007
/// (`UserSettings`) must reuse them, so a saved default is never lost or
/// stored twice, and stop [SquareDefaultsController] writing the keys itself in
/// the same change.
const SettingsKey<String> squareDefaultModeKey = SettingsKey<String>(
  'squareDefaultMode',
);

/// Where the default size is saved: one of the preset sides, 9, 13, 17 or 21.
const SettingsKey<int> squareDefaultSizeKey = SettingsKey<int>(
  'squareDefaultSize',
);

/// Where the default step is saved: whole hours, 1 to 24.
const SettingsKey<int> squareDefaultStepHoursKey = SettingsKey<int>(
  'squareDefaultStepHours',
);

/// The value saved for [mode].
String squareModeName(SquareMode mode) => mode.name;

/// The mode saved under [name], or null for null or anything unknown.
SquareMode? squareModeFromName(String? name) {
  for (final mode in SquareMode.values) {
    if (mode.name == name) return mode;
  }
  return null;
}

bool _validSize(int size) => squareSizePresets.contains(size);

bool _validStep(int hours) =>
    hours >= minSquareStepHours && hours <= maxSquareStepHours;

Future<T?> _read<T>(SettingsStore store, SettingsKey<T> key) async {
  try {
    return await store.read(key);
  } on StorageException {
    // Unreadable or the wrong type: this field is the factory value. The store
    // itself reports it to the banner (ZOD-NFR-014).
    return null;
  }
}

/// The saved defaults. Each field falls back to its factory value on its own
/// when it is unset, unreadable, wrong-typed, unknown or out of range, and
/// nothing is written. Other errors are bugs and propagate.
Future<SquareDefaults> loadSquareDefaults(SettingsStore store) async {
  final mode = squareModeFromName(await _read(store, squareDefaultModeKey));
  final size = await _read(store, squareDefaultSizeKey);
  final step = await _read(store, squareDefaultStepHoursKey);
  return SquareDefaults(
    mode: mode ?? squareFactoryDefaults.mode,
    size: size != null && _validSize(size) ? size : squareFactoryDefaults.size,
    stepHours: step != null && _validStep(step)
        ? step
        : squareFactoryDefaults.stepHours,
  );
}

/// The defaults the app started with, set by `main()` through
/// `bootstrapOverrides` (the saved ones).
final Provider<SquareDefaults> initialSquareDefaultsProvider =
    Provider<SquareDefaults>((ref) => squareFactoryDefaults);

/// The Square defaults setting: what a newly created Square screen state starts
/// with (ZOD-SET-004). Changing it saves the change under its own key through
/// [settingsStoreProvider] and never touches a `SquareState` that exists.
///
/// **App-level, not a feature contract:** `bootstrapOverrides` hands its value
/// to `feature_square` through `squareDefaultsProvider`.
final class SquareDefaultsController extends Notifier<SquareDefaults> {
  // Writes run one after another, so the last choice is the last one stored.
  Future<void> _pending = Future<void>.value();

  @override
  SquareDefaults build() => ref.read(initialSquareDefaultsProvider);

  /// Completes when every write queued so far has finished; never throws.
  /// ZOD-DAT-010 awaits it so a queued write cannot land after the clear.
  Future<void> settled() => _pending;

  /// Back to the factory defaults without writing: a fresh install has no saved
  /// defaults. Used after "Delete all data".
  void reset() => state = squareFactoryDefaults;

  /// Sets the default mode and saves it. The current mode does nothing.
  void setMode(SquareMode mode) {
    if (mode == state.mode) return;
    state = SquareDefaults(
      mode: mode,
      size: state.size,
      stepHours: state.stepHours,
    );
    _save(squareDefaultModeKey, squareModeName(mode));
  }

  /// Sets the default size and saves it. Throws [ArgumentError] unless [size]
  /// is a preset (9, 13, 17, 21); nothing changes then.
  void setSize(int size) {
    if (!_validSize(size)) {
      throw ArgumentError.value(size, 'size', 'must be one of the presets');
    }
    if (size == state.size) return;
    state = SquareDefaults(
      mode: state.mode,
      size: size,
      stepHours: state.stepHours,
    );
    _save(squareDefaultSizeKey, size);
  }

  /// Sets the default step and saves it. Throws [ArgumentError] unless [hours]
  /// is from 1 to 24; nothing changes then.
  void setStepHours(int hours) {
    if (!_validStep(hours)) {
      throw ArgumentError.value(hours, 'hours', 'must be from 1 to 24');
    }
    if (hours == state.stepHours) return;
    state = SquareDefaults(
      mode: state.mode,
      size: state.size,
      stepHours: hours,
    );
    _save(squareDefaultStepHoursKey, hours);
  }

  void _save<T>(SettingsKey<T> key, T value) {
    final store = ref.read(settingsStoreProvider);
    if (store == null) return;
    _pending = _pending.then((_) => _write(store, key, value));
  }

  Future<void> _write<T>(
    SettingsStore store,
    SettingsKey<T> key,
    T value,
  ) async {
    try {
      await store.write(key, value);
    } on StorageException {
      // Not saved; reported by the store. The new value stays for the session.
    } catch (e, st) {
      // A bug: surface it without breaking the chain of later writes.
      Zone.current.handleUncaughtError(e, st);
    }
  }
}

/// See [SquareDefaultsController].
final NotifierProvider<SquareDefaultsController, SquareDefaults>
squareDefaultsSettingProvider =
    NotifierProvider<SquareDefaultsController, SquareDefaults>(
      SquareDefaultsController.new,
    );
