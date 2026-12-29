// ZOD-DAT-008 (D12): "Delete all data" also removes the app's own temporary
// export file, and nothing else.
import 'dart:io';

import 'package:astro_mobile/src/backup/backup_directory.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;

/// The leftover is removed in the background (the wipe does not wait for it).
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('zod_wipe_'));
  tearDown(() => temp.deleteSync(recursive: true));

  ProviderContainer make(Future<Directory> Function() directory) {
    final container = ProviderContainer.test(
      overrides: [
        backupDirectoryProvider.overrideWithValue(directory),
        deviceLocalesProvider.overrideWithValue(const [Locale('en')]),
      ],
    );
    return container;
  }

  test('the export folder is deleted, and a file outside it is not', () async {
    final folder = Directory('${temp.path}/zodiann-backup')..createSync();
    File('${folder.path}/zodiann-backup-2026-12-22.json')
        .writeAsStringSync('x');
    final saved = File('${temp.path}/my-saved-copy.json')
      ..writeAsStringSync('keep');
    await make(() async => folder).read(deleteAllDataProvider)();
    await _until(() => !folder.existsSync());
    expect(folder.existsSync(), isFalse);
    expect(saved.existsSync(), isTrue, reason: 'a copy the user saved stays');
  });

  test('a missing folder is fine', () async {
    final folder = Directory('${temp.path}/none');
    await make(() async => folder).read(deleteAllDataProvider)();
    await _until(() => !folder.existsSync());
    expect(folder.existsSync(), isFalse);
  });

  test('a folder that cannot be found never fails the wipe', () async {
    await make(() async => throw const FileSystemException('no temp dir'))
        .read(deleteAllDataProvider)();
  });

  test('share_plus keeps its own copy of a shared file: it goes too', () async {
    final folder = Directory('${temp.path}/zodiann-backup')..createSync();
    final shareCache = Directory('${temp.path}/share_plus')..createSync();
    final copy = File('${shareCache.path}/zodiann-backup-2026-12-22.json')
      ..writeAsStringSync('x');
    final other = File('${shareCache.path}/zodiann-export.xlsx')
      ..writeAsStringSync('y');
    await make(() async => folder).read(deleteAllDataProvider)();
    await _until(() => !copy.existsSync());
    expect(copy.existsSync(), isFalse);
    expect(other.existsSync(), isTrue, reason: 'only our backup files go');
  });

  group('the Excel export files (ZOD-XLS-011)', exportWipeTests);

  test(
    'a wipe that is busy (an import holds the queue) deletes nothing',
    () async {
      final folder = Directory('${temp.path}/zodiann-backup')..createSync();
      final file = File('${folder.path}/zodiann-backup-2026-12-22.json')
        ..writeAsStringSync('x');
      final container = make(() async => folder);
      final queue = container.read(settingsWriteQueueProvider);
      await queue.hold();
      expect(
        await container.read(deleteAllDataProvider)(),
        DeleteAllResult.busy,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(file.existsSync(), isTrue);
      queue.release(discard: false);
    },
  );
}

// ZOD-XLS-011: the wipe also removes the Excel export files.
void exportWipeTests() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('zod_wipe_x_'));
  tearDown(() => temp.deleteSync(recursive: true));

  ProviderContainer make(Directory exports, ExportShareTracker tracker) =>
      ProviderContainer.test(
        overrides: [
          backupDirectoryProvider.overrideWithValue(
            () async => Directory('${temp.path}/zodiann-backup'),
          ),
          exportDirectoryProvider.overrideWithValue(() async => exports),
          exportShareTrackerProvider.overrideWithValue(tracker),
          deviceLocalesProvider.overrideWithValue(const [Locale('en')]),
        ],
      );

  test('the export folders and the share_plus export copy go, and the '
      'backup cleanup still removes its own copy', () async {
    final exports = Directory('${temp.path}/zodiann-export')..createSync();
    final file = File('${exports.path}/123/gann-square-of-nine_a.xlsx')
      ..createSync(recursive: true);
    final shareCache = Directory('${temp.path}/share_plus')..createSync();
    final exportCopy = File('${shareCache.path}/gann-square-of-nine_a.xlsx')
      ..writeAsStringSync('x');
    final backupCopy = File('${shareCache.path}/zodiann-backup-2026-12-22.json')
      ..writeAsStringSync('y');
    await make(exports, ExportShareTracker()).read(deleteAllDataProvider)();
    await _until(() => !exportCopy.existsSync() && !file.existsSync());
    expect(file.existsSync(), isFalse);
    expect(exportCopy.existsSync(), isFalse);
    // The backup cleanup removes its own copy, not this one's concern.
    await _until(() => !backupCopy.existsSync());
    expect(backupCopy.existsSync(), isFalse);
  });

  test('a backup export leaves the Excel copy alone', () async {
    final folder = Directory('${temp.path}/zodiann-backup')..createSync();
    final shareCache = Directory('${temp.path}/share_plus')..createSync();
    final exportCopy = File('${shareCache.path}/gann-square-of-nine_a.xlsx')
      ..writeAsStringSync('x');
    await deleteBackupLeftovers(folder);
    expect(exportCopy.existsSync(), isTrue);
  });

  test('an export being shared stays, the others go at once', () async {
    final exports = Directory('${temp.path}/zodiann-export')..createSync();
    final sep = Platform.pathSeparator;
    final open = File(
      '${exports.path}${sep}123${sep}gann-square-of-nine_a.xlsx',
    )..createSync(recursive: true);
    final other = File('${exports.path}/456/gann-square-of-nine_b.xlsx')
      ..createSync(recursive: true);
    final tracker = ExportShareTracker();
    final end = tracker.begin(open.parent.path);
    await make(exports, tracker).read(deleteAllDataProvider)();
    await _until(() => !other.existsSync());
    expect(open.existsSync(), isTrue);
    end();
    // Just ended: still inside its grace period.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(open.existsSync(), isTrue);
  });
}
