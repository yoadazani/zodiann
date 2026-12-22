// Test only: an in-memory SettingsStore that counts reads and writes and can
// be told to fail, so the language bootstrap is tested without a platform.
import 'dart:async';

import 'package:shared_storage/shared_storage.dart';

class MemorySettingsStore implements SettingsStore {
  MemorySettingsStore([Map<String, Object>? initial]) : values = {...?initial};

  final Map<String, Object> values;
  int reads = 0;
  int writes = 0;
  int clears = 0;

  /// Thrown by [clear] when set.
  Object? clearError;

  /// When set, [write] waits for it before storing (a write held in flight).
  Completer<void>? writeGate;

  /// Thrown by [read] when set (a `StorageException` or any other error).
  Object? readError;

  /// Thrown by [write] when set.
  Object? writeError;

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    reads++;
    // The value is taken before the wait, as a slow real read would: a write
    // made while it waits is not seen by it.
    final v = values[key.name];
    if (readGate != null) await readGate!.future;
    if (readError != null) throw readError!;
    if (v == null) return null;
    if (v is! T) {
      throw StorageException(
        StorageFailureKind.corrupt,
        'Setting "${key.name}" holds a ${v.runtimeType}, expected $T',
      );
    }
    return v as T;
  }

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async {
    writes++;
    if (writeGate != null) await writeGate!.future;
    if (writeError != null) throw writeError!;
    values[key.name] = value as Object;
  }

  @override
  Future<void> remove<T>(SettingsKey<T> key) async => values.remove(key.name);

  @override
  Future<void> clear() async {
    clears++;
    if (clearError != null) throw clearError!;
    values.clear();
  }

  /// Thrown by [replaceAll] when set; the stored values are then left as they
  /// were (the real store restores them).
  Object? replaceError;

  /// With [replaceError] set: values left in the store when the replace fails,
  /// as when the real store's restore of the old snapshot failed too.
  Map<String, Object>? replacePartial;

  /// While set, [read] waits for it first.
  Completer<void>? readGate;

  /// While set, [replaceAll] waits for it before storing.
  Completer<void>? replaceGate;

  int replaces = 0;

  @override
  Future<Map<String, Object>> readAll() async {
    if (readError != null) throw readError!;
    return {...values};
  }

  @override
  Future<void> replaceAll(Map<String, Object> next) async {
    replaces++;
    if (replaceGate != null) await replaceGate!.future;
    if (replaceError != null) {
      if (replacePartial != null) values.addAll(replacePartial!);
      throw replaceError!;
    }
    values
      ..clear()
      ..addAll(next);
  }
}
