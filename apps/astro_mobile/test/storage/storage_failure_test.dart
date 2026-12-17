import 'dart:async';

import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test');

Future<void> _settle() => Future<void>.delayed(Duration.zero);

ProviderContainer _container(
  StorageFailureReporter reporter, {
  List<StorageException> early = const [],
}) {
  final container = ProviderContainer(
    overrides: [
      storageFailureReporterProvider.overrideWithValue(reporter),
      earlyStorageFailuresProvider.overrideWithValue(early),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('bannerKindFor', () {
    test('maps the failure kinds (D1, D2)', () {
      expect(
        bannerKindFor(StorageFailureKind.unavailable),
        StorageBannerKind.unavailable,
      );
      expect(bannerKindFor(StorageFailureKind.full), StorageBannerKind.full);
      expect(
        bannerKindFor(StorageFailureKind.unsupportedVersion),
        StorageBannerKind.unavailable,
      );
      expect(bannerKindFor(StorageFailureKind.corrupt), isNull);
    });
  });

  group('storageBannerProvider', () {
    test('with no overrides it reads null and does not throw', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(storageBannerProvider), isNull);
    });

    test('starts null and follows reported failures', () async {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final container = _container(reporter);
      expect(container.read(storageBannerProvider), isNull);

      reporter.report(_failure(StorageFailureKind.unavailable));
      await _settle();
      expect(
        container.read(storageBannerProvider),
        StorageBannerKind.unavailable,
      );
    });

    test(
      'full replaces unavailable; unavailable never replaces full',
      () async {
        final reporter = StorageFailureReporter();
        addTearDown(reporter.dispose);
        final container = _container(reporter);
        container.read(storageBannerProvider);

        reporter.report(_failure(StorageFailureKind.unavailable));
        await _settle();
        reporter.report(_failure(StorageFailureKind.full));
        await _settle();
        expect(container.read(storageBannerProvider), StorageBannerKind.full);

        reporter.report(_failure(StorageFailureKind.unavailable));
        await _settle();
        expect(container.read(storageBannerProvider), StorageBannerKind.full);
      },
    );

    test('a corrupt failure changes nothing', () async {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final container = _container(reporter);
      container.read(storageBannerProvider);

      reporter.report(_failure(StorageFailureKind.corrupt));
      await _settle();
      expect(container.read(storageBannerProvider), isNull);

      reporter.report(_failure(StorageFailureKind.unavailable));
      await _settle();
      reporter.report(_failure(StorageFailureKind.corrupt));
      await _settle();
      expect(
        container.read(storageBannerProvider),
        StorageBannerKind.unavailable,
      );
    });

    test('early failures seed the first read, with no event', () {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final container = _container(
        reporter,
        early: [
          _failure(StorageFailureKind.corrupt),
          _failure(StorageFailureKind.unavailable),
        ],
      );
      expect(
        container.read(storageBannerProvider),
        StorageBannerKind.unavailable,
      );
    });

    test('reporting after the container is disposed throws nothing', () async {
      final reporter = StorageFailureReporter();
      addTearDown(reporter.dispose);
      final container = ProviderContainer(
        overrides: [storageFailureReporterProvider.overrideWithValue(reporter)],
      );
      container.read(storageBannerProvider);
      container.dispose();

      reporter.report(_failure(StorageFailureKind.full));
      await _settle();
    });
  });
}
