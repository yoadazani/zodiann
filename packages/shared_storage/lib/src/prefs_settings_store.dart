import 'package:shared_preferences/shared_preferences.dart';

import 'settings_store.dart';
import 'storage_exception.dart';
import 'storage_failure_reporter.dart';

/// [SettingsStore] over `shared_preferences` (the async API). Every platform
/// failure is reported on [reporter] and rethrown as a [StorageException].
final class PrefsSettingsStore implements SettingsStore {
  PrefsSettingsStore(this._prefs, {this.reporter});

  final SharedPreferencesAsync _prefs;

  /// Where failures are announced before they are thrown; may be `null`.
  final StorageFailureReporter? reporter;

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    _checkSupported<T>();
    final Map<String, Object?> found;
    try {
      found = await _prefs.getAll(allowList: {key.name});
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
    final stored = found[key.name];
    if (stored == null) return null;
    final value = _convert<T>(stored);
    if (value == null) {
      throw _fail(
        StorageException(
          StorageFailureKind.corrupt,
          'Setting "${key.name}" holds a ${stored.runtimeType}, expected $T',
        ),
      );
    }
    return value;
  }

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async {
    _checkSupported<T>();
    try {
      await _put(key.name, value as Object);
    } on ArgumentError {
      rethrow;
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
  }

  Future<void> _put(String name, Object value) async {
    switch (value) {
      case final bool v:
        await _prefs.setBool(name, v);
      case final int v:
        await _prefs.setInt(name, v);
      case final double v:
        await _prefs.setDouble(name, v);
      case final String v:
        await _prefs.setString(name, v);
      case final List<String> v:
        await _prefs.setStringList(name, v);
      default:
        throw ArgumentError.value(value, 'value', 'unsupported type');
    }
  }

  @override
  Future<Map<String, Object>> readAll() async {
    try {
      return _snapshot(await _prefs.getAll());
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
  }

  static Map<String, Object> _snapshot(Map<String, Object?> found) => {
    for (final entry in found.entries)
      if (entry.value case final Object value)
        entry.key: value is List ? List<String>.from(value) : value,
  };

  @override
  Future<void> replaceAll(Map<String, Object> values) async {
    for (final entry in values.entries) {
      final value = entry.value;
      final supported =
          value is bool ||
          value is int ||
          value is double ||
          value is String ||
          (value is List && value.every((e) => e is String));
      if (entry.key.isEmpty || !supported) {
        throw ArgumentError.value(
          entry.key.isEmpty ? entry.key : value,
          'values',
          entry.key.isEmpty ? 'empty key' : 'unsupported type',
        );
      }
    }
    final Map<String, Object> previous;
    try {
      previous = _snapshot(await _prefs.getAll());
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
    try {
      for (final entry in values.entries) {
        final value = entry.value;
        await _put(entry.key, value is List ? List<String>.from(value) : value);
      }
      for (final name in previous.keys) {
        if (!values.containsKey(name)) await _prefs.remove(name);
      }
    } on Object catch (error) {
      final failure = classifyStorageError(error);
      try {
        for (final entry in previous.entries) {
          await _put(entry.key, entry.value);
        }
        for (final name in values.keys) {
          if (!previous.containsKey(name)) await _prefs.remove(name);
        }
      } on Object {
        // Best effort: the original failure is the one to surface.
      }
      throw _fail(failure);
    }
  }

  @override
  Future<void> remove<T>(SettingsKey<T> key) async {
    _checkSupported<T>();
    try {
      await _prefs.remove(key.name);
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _prefs.clear();
    } on Object catch (error) {
      throw _fail(classifyStorageError(error));
    }
  }

  StorageException _fail(StorageException failure) {
    reporter?.report(failure);
    return failure;
  }

  static void _checkSupported<T>() {
    final supported =
        T == bool ||
        T == int ||
        T == double ||
        T == String ||
        _isStringList<T>();
    if (!supported) {
      throw ArgumentError.value(T, 'T', 'is not a supported setting type');
    }
  }

  static bool _isStringList<T>() => <String>[] is T && <Object?>[] is! T;

  /// The stored value as a [T], or `null` if it has a different type.
  static T? _convert<T>(Object stored) {
    if (T == bool || T == int || T == double || T == String) {
      return stored is T ? stored as T : null;
    }
    if (stored is List && stored.every((e) => e is String)) {
      return List<String>.from(stored) as T;
    }
    return null;
  }
}
