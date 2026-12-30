import 'dart:async';
import 'dart:io';

import 'package:astro_mobile/src/backup/backup_directory.dart';
import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/backup_gateways.dart';
import 'package:astro_mobile/src/backup/export_backup.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';
import '../saved/fake_square_store.dart';

void main() {
  late Directory temp;
  late MemorySettingsStore settings;
  late FakeSquareStore squares;
  late List<File> shared;
  late List<String> sharedText;
  late Object? shareError;
  late List<StorageException> reported;

  ProviderContainer make({bool withStores = true}) {
    final container = ProviderContainer(
      overrides: [
        if (withStores) settingsStoreProvider.overrideWithValue(settings),
        if (withStores) squareStoreProvider.overrideWithValue(squares),
        backupDirectoryProvider.overrideWithValue(
          () async => Directory('${temp.path}/zodiann-backup'),
        ),
        backupClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 22, 23, 59),
        ),
        shareBackupProvider.overrideWithValue((file) async {
          shared.add(file);
          sharedText.add(file.readAsStringSync());
          if (shareError != null) throw shareError!;
        }),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(storageFailureReporterProvider)
        .failures
        .listen(reported.add);
    return container;
  }

  setUp(() {
    temp = Directory.systemTemp.createTempSync('zod_export_');
    settings = MemorySettingsStore({'theme': 'dark', 'squareDefaultSize': 13});
    squares = FakeSquareStore([
      fakeSquare('Alpha'),
      fakeSquare('עברית', day: 2),
    ]);
    shared = [];
    sharedText = [];
    shareError = null;
    reported = [];
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('shares a file that decodes to the settings and the squares', () async {
    final result = await make().read(exportBackupProvider)();
    expect(result, isA<ExportShared>());
    final back = BackupFile.decode(sharedText.single);
    expect(back.settings, {'theme': 'dark', 'squareDefaultSize': 13});
    expect(back.squares, squares.squares);
    expect(back.exportedAt, DateTime.utc(2026, 12, 22, 23, 59));
  });

  test('a saved date order is in the file (no key allow-list)', () async {
    settings.values['dateOrder'] = 'mdy';
    await make().read(exportBackupProvider)();
    expect(BackupFile.decode(sharedText.single).settings['dateOrder'], 'mdy');
  });

  test('the file is named with the UTC date', () async {
    await make().read(exportBackupProvider)();
    expect(
      shared.single.uri.pathSegments.last,
      'zodiann-backup-2026-12-22.json',
    );
    expect(shared.single.parent.path.endsWith('zodiann-backup'), isTrue);
  });

  test('the file is still there after a successful share', () async {
    await make().read(exportBackupProvider)();
    expect(shared.single.existsSync(), isTrue);
  });

  test('the file is deleted at once when sharing throws', () async {
    shareError = StateError('no share target');
    await expectLater(
      make().read(exportBackupProvider)(),
      throwsA(isA<StateError>()),
    );
    expect(shared.single.existsSync(), isFalse);
  });

  test('a stale file from an earlier export is removed first', () async {
    final dir = Directory('${temp.path}/zodiann-backup')..createSync();
    final stale = File('${dir.path}/zodiann-backup-2026-01-01.json')
      ..writeAsStringSync('old');
    await make().read(exportBackupProvider)();
    expect(stale.existsSync(), isFalse);
  });

  test('a setting queued before the export is in the file', () async {
    final container = make();
    final queue = container.read(settingsWriteQueueProvider);
    final gate = Completer<void>();
    settings.writeGate = gate;
    queue.enqueue(
      () => settings.write(const SettingsKey<String>('language'), 'he'),
    );
    final run = container.read(exportBackupProvider)();
    gate.complete();
    await run;
    expect(BackupFile.decode(sharedText.single).settings['language'], 'he');
  });

  test('unreadable squares are counted in the result', () async {
    squares.unreadable = 2;
    final result = await make().read(exportBackupProvider)();
    expect(result, isA<ExportSharedWithSkipped>());
    expect((result as ExportSharedWithSkipped).skipped, 2);
  });

  test('a storage failure reports once and returns failed', () async {
    squares.failure = StorageException(StorageFailureKind.unavailable, 'down');
    final result = await make().read(exportBackupProvider)();
    expect(result, isA<ExportFailed>());
    await Future<void>.delayed(Duration.zero);
    expect(reported, hasLength(1));
    expect(shared, isEmpty);
  });

  test('with no store bound the backup is empty but valid', () async {
    await make(withStores: false).read(exportBackupProvider)();
    final back = BackupFile.decode(sharedText.single);
    expect(back.settings, isEmpty);
    expect(back.squares, isEmpty);
  });
}
