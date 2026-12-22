// A device preview of the storage failure banner (ZOD-NFR-014; NFR-R1).
//
// It starts the real app (the real `bootstrapOverrides`, `ZodiannApp` and
// router) over an in-memory settings store that fails by simulation and
// reports the failure first, as the real stores do. No real storage is read,
// written or filled, so no app data is touched. Build it only as a side-by-side
// test app, never over the installed one:
//
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t tool/storage_banner_preview.dart --dart-define=STORAGE_FAILURE=full
//
// `STORAGE_FAILURE` is `unavailable` (the default), `full`,
// `unsupportedVersion`, `corrupt` (reads fail as corrupt; writes succeed) or
// `none`. `STORAGE_FAILURE_AFTER_SECONDS` (default 0) delays the failure until
// that many seconds after the first frame, to see a mid-session failure.
import 'dart:async';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

const String _mode = String.fromEnvironment(
  'STORAGE_FAILURE',
  defaultValue: 'unavailable',
);
const int _afterSeconds = int.fromEnvironment('STORAGE_FAILURE_AFTER_SECONDS');

StorageFailureKind? get _kind => switch (_mode) {
  'full' => StorageFailureKind.full,
  'unsupportedVersion' => StorageFailureKind.unsupportedVersion,
  'corrupt' => StorageFailureKind.corrupt,
  'none' => null,
  _ => StorageFailureKind.unavailable,
};

/// An in-memory store. With [kind] set it reports and throws that failure on
/// every read, and on every write unless the failure is `corrupt` (a corrupt
/// value is read as unset and the next write repairs it).
final class _SimulatedStore implements SettingsStore {
  _SimulatedStore(this.reporter, this.kind);

  final StorageFailureReporter reporter;
  final StorageFailureKind? kind;
  final Map<String, Object> _values = {};

  void _failIf({required bool write}) {
    final k = kind;
    if (k == null || (write && k == StorageFailureKind.corrupt)) return;
    final failure = StorageException(k, 'simulated by the preview');
    reporter.report(failure);
    throw failure;
  }

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    _failIf(write: false);
    return _values[key.name] as T?;
  }

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async {
    _failIf(write: true);
    _values[key.name] = value as Object;
  }

  @override
  Future<void> remove<T>(SettingsKey<T> key) async {
    _failIf(write: true);
    _values.remove(key.name);
  }

  @override
  Future<Map<String, Object>> readAll() async {
    _failIf(write: false);
    return {..._values};
  }

  @override
  Future<void> replaceAll(Map<String, Object> values) async {
    _failIf(write: true);
    _values
      ..clear()
      ..addAll(values);
  }

  @override
  Future<void> clear() async {
    _failIf(write: true);
    _values.clear();
  }
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final reporter = StorageFailureReporter();
  final kind = _kind;
  final later = _afterSeconds > 0;
  final overrides = await bootstrapOverrides(
    store: _SimulatedStore(reporter, later ? null : kind),
    reporter: reporter,
    deviceLocales: binding.platformDispatcher.locales,
    ephemeris: productionEphemerisDependencies(),
  );
  runApp(ProviderScope(overrides: overrides, child: const ZodiannApp()));
  if (later && kind != null) {
    Timer(
      const Duration(seconds: _afterSeconds),
      () => reporter.report(
        StorageException(kind, 'simulated by the preview, mid-session'),
      ),
    );
  }
}
