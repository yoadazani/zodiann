// ZOD-DAT-002: the app opens the saved-squares database at startup and binds
// squareStoreProvider; a failure leaves the app running with no store.
import 'dart:io';

import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/storage/open_app_square_store.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';
import '../saved/fake_square_store.dart';

Future<ProviderContainer> _bootstrap({SquareStore? squareStore}) async {
  final overrides = await bootstrapOverrides(
    store: MemorySettingsStore(),
    deviceLocales: const [Locale('en')],
    ephemeris: FakeEphemerisDependencies().dependencies,
    squareStore: squareStore,
  );
  final c = ProviderContainer(overrides: overrides);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('bootstrapOverrides', () {
    test('binds the square store it is given', () async {
      final store = FakeSquareStore([]);
      final c = await _bootstrap(squareStore: store);
      expect(c.read(squareStoreProvider), same(store));
    });

    test('binds none when none is given', () async {
      final c = await _bootstrap();
      expect(c.read(squareStoreProvider), isNull);
    });
  });

  group('openAppSquareStore', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('zod_dat002_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('opens a working store on the given file', () async {
      final reporter = StorageFailureReporter();
      final store = await openAppSquareStore(
        file: () async => File('${dir.path}/zodiann.db'),
        reporter: reporter,
      );
      expect(store, isNotNull);
      expect(await store!.list(), isEmpty);
      await store.close();
    });

    test('a file that cannot be opened gives null and is reported', () async {
      final reporter = StorageFailureReporter();
      final heard = <StorageException>[];
      reporter.failures.listen(heard.add);
      // A directory is not a database file.
      final store = await openAppSquareStore(
        file: () async => File(dir.path),
        reporter: reporter,
      );
      await Future<void>.delayed(Duration.zero);
      expect(store, isNull);
      expect(heard, isNotEmpty);
    });

    test('a directory lookup that throws gives null and is reported', () async {
      final reporter = StorageFailureReporter();
      final heard = <StorageException>[];
      reporter.failures.listen(heard.add);
      final store = await openAppSquareStore(
        file: () async => throw const FileSystemException('no directory'),
        reporter: reporter,
      );
      await Future<void>.delayed(Duration.zero);
      expect(store, isNull);
      expect(heard.single.kind, StorageFailureKind.unavailable);
    });

    test('no platform plugin (a test run) gives null and no report', () async {
      final reporter = StorageFailureReporter();
      final heard = <StorageException>[];
      reporter.failures.listen(heard.add);
      final store = await openAppSquareStore(
        file: () async => throw MissingPluginException('no path_provider'),
        reporter: reporter,
      );
      await Future<void>.delayed(Duration.zero);
      expect(store, isNull);
      expect(heard, isEmpty);
    });
  });
}
