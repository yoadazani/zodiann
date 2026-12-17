// ZOD-NFR-014: a storage failure while main() reads the saved language is
// kept and replayed to the banner once the app exists; a later one too.
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

/// A [MemorySettingsStore] that reports a failure before it throws it, as the
/// real stores do.
class _ReportingStore extends MemorySettingsStore {
  _ReportingStore(this.reporter);

  final StorageFailureReporter reporter;

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    try {
      return await super.read(key);
    } on StorageException catch (e) {
      reporter.report(e);
      rethrow;
    }
  }

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async {
    try {
      await super.write(key, value);
    } on StorageException catch (e) {
      reporter.report(e);
      rethrow;
    }
  }
}

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test failure');

Future<ProviderContainer> _bootstrap(
  _ReportingStore store,
  StorageFailureReporter reporter,
) async {
  final overrides = await bootstrapOverrides(
    store: store,
    reporter: reporter,
    deviceLocales: const [Locale('he')],
    ephemeris: FakeEphemerisDependencies().dependencies,
  );
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test(
    'a failure during the bootstrap read is replayed to the banner',
    () async {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final store = _ReportingStore(reporter)
        ..readError = _failure(StorageFailureKind.unavailable)
        ..writeError = _failure(StorageFailureKind.unavailable);
      final container = await _bootstrap(store, reporter);
      expect(
        container.read(storageBannerProvider),
        StorageBannerKind.unavailable,
      );
    },
  );

  test('a healthy bootstrap shows no banner', () async {
    final reporter = StorageFailureReporter();
    addTearDown(reporter.dispose);
    final container = await _bootstrap(_ReportingStore(reporter), reporter);
    expect(container.read(storageBannerProvider), isNull);
  });

  test('a corrupt read that is then repaired shows no banner', () async {
    final reporter = StorageFailureReporter();
    addTearDown(reporter.dispose);
    final store = _ReportingStore(reporter)
      ..readError = _failure(StorageFailureKind.corrupt);
    final container = await _bootstrap(store, reporter);
    expect(container.read(storageBannerProvider), isNull);
  });

  test(
    'a failure after bootstrap but before the first read is shown',
    () async {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final container = await _bootstrap(_ReportingStore(reporter), reporter);
      reporter.report(_failure(StorageFailureKind.full));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(storageBannerProvider), StorageBannerKind.full);
    },
  );

  test('a failure after the first read is shown too', () async {
    final reporter = StorageFailureReporter();
    addTearDown(reporter.dispose);
    final container = await _bootstrap(_ReportingStore(reporter), reporter);
    expect(container.read(storageBannerProvider), isNull);
    reporter.report(_failure(StorageFailureKind.unavailable));
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(storageBannerProvider),
      StorageBannerKind.unavailable,
    );
  });
}
