import 'dart:io';

import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:flutter_test/flutter_test.dart';

String join(List<String> parts) => parts.join(Platform.pathSeparator);

void main() {
  late Directory root;
  late Directory exports;
  late Directory shareCache;
  final now = DateTime.utc(2026, 12, 28, 12);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('zodiann_export_dir_');
    exports = Directory(join([root.path, 'zodiann-export']));
    shareCache = Directory(join([root.path, 'share_plus']));
  });
  tearDown(() => root.delete(recursive: true));

  /// An export made [age] before [now]: its folder is named by its creation
  /// time, as the delivery names it.
  Future<File> exportFile(String label, {Duration age = Duration.zero}) async {
    final id = now.subtract(age).microsecondsSinceEpoch;
    final file = File(
      join([exports.path, '$id', 'gann-square-of-nine_$label.xlsx']),
    );
    await file.create(recursive: true);
    await file.writeAsString('x');
    return file;
  }

  Future<File> cacheCopy(String name, {Duration age = Duration.zero}) async {
    final file = File(join([shareCache.path, name]));
    await file.create(recursive: true);
    await file.setLastModified(now.subtract(age));
    return file;
  }

  group('isExportFileName', () {
    test('knows the image files of both screens', () {
      for (final name in [
        'gann-zodiac-wheel_20261229-0905_dark.png',
        'gann-zodiac-wheel_20261229-0905_light.pdf',
        'gann-square-of-nine_dates_43x43_dark.png',
        'gann-square-of-nine_numbers_9x9_light.pdf',
        'gann-square-of-nine_dates_43x43.xlsx',
        'gann-degree-crossings_20260101_20261231.csv',
      ]) {
        expect(isExportFileName(name), isTrue, reason: name);
      }
    });

    test('ignores other files', () {
      for (final name in [
        'gann-zodiac-wheel_20261229-0905_dark.txt',
        'holiday.png',
        'backup.pdf',
      ]) {
        expect(isExportFileName(name), isFalse, reason: name);
      }
    });
  });

  group('deleteExportLeftovers with an age limit (the next export)', () {
    const grace = Duration(hours: 1);

    test('keeps a younger export and deletes an older one', () async {
      final young = await exportFile('young', age: const Duration(minutes: 5));
      final old = await exportFile('old', age: const Duration(hours: 2));
      await deleteExportLeftovers(exports, olderThan: grace, now: () => now);
      expect(young.existsSync(), isTrue);
      expect(old.existsSync(), isFalse);
    });

    test('never deletes a folder a share in flight uses', () async {
      final old = await exportFile('old', age: const Duration(hours: 2));
      final tracker = ExportShareTracker(now: () => now);
      tracker.begin(old.parent.path);
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now,
      );
      expect(old.existsSync(), isTrue);
    });

    test('keeps the share_plus copies while a share is in flight', () async {
      final oldCopy = await cacheCopy(
        'gann-square-of-nine_a.xlsx',
        age: const Duration(hours: 2),
      );
      final tracker = ExportShareTracker(now: () => now);
      final end = tracker.begin('/elsewhere');
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now,
      );
      expect(oldCopy.existsSync(), isTrue);
      end();
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now.add(const Duration(minutes: 61)),
      );
      expect(oldCopy.existsSync(), isFalse);
    });

    test(
      'deletes an old degree-crossings share_plus copy, any format',
      () async {
        final csv = await cacheCopy(
          'gann-degree-crossings_20260101_20261231.csv',
          age: const Duration(hours: 2),
        );
        final xlsx = await cacheCopy(
          'gann-degree-crossings_20260101_20261231.xlsx',
          age: const Duration(hours: 2),
        );
        final young = await cacheCopy(
          'gann-degree-crossings_20270101_20271231.csv',
          age: const Duration(minutes: 1),
        );
        final other = await cacheCopy(
          'gann-degree-crossings_notes.txt',
          age: const Duration(hours: 2),
        );
        await deleteExportLeftovers(exports, olderThan: grace, now: () => now);
        expect(csv.existsSync(), isFalse);
        expect(xlsx.existsSync(), isFalse);
        expect(young.existsSync(), isTrue);
        expect(other.existsSync(), isTrue);
      },
    );

    test(
      'deletes an old cell-list csv share_plus copy, keeps a young one',
      () async {
        final old = await cacheCopy(
          'gann-square-of-nine_dates_43x43_cell-list.csv',
          age: const Duration(hours: 2),
        );
        final young = await cacheCopy(
          'gann-square-of-nine_numbers_9x9_cell-list.csv',
          age: const Duration(minutes: 1),
        );
        await deleteExportLeftovers(exports, olderThan: grace, now: () => now);
        expect(old.existsSync(), isFalse);
        expect(young.existsSync(), isTrue);
      },
    );

    test('keeps an old folder whose share ended just now', () async {
      final old = await exportFile('old', age: const Duration(hours: 2));
      final tracker = ExportShareTracker(now: () => now);
      tracker.begin(old.parent.path)();
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now,
      );
      expect(old.existsSync(), isTrue);
      // Later than the grace period after that share, it goes.
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now.add(const Duration(minutes: 61)),
      );
      expect(old.existsSync(), isFalse);
    });

    test('keeps an old share_plus copy when a share ended just now', () async {
      final copy = await cacheCopy(
        'gann-square-of-nine_a.xlsx',
        age: const Duration(hours: 2),
      );
      final tracker = ExportShareTracker(now: () => now);
      tracker.begin('/elsewhere')();
      await deleteExportLeftovers(
        exports,
        olderThan: grace,
        tracker: tracker,
        now: () => now,
      );
      expect(copy.existsSync(), isTrue);
    });

    test('keeps a young share_plus copy', () async {
      final copy = await cacheCopy(
        'gann-square-of-nine_a.xlsx',
        age: const Duration(minutes: 1),
      );
      await deleteExportLeftovers(exports, olderThan: grace, now: () => now);
      expect(copy.existsSync(), isTrue);
    });
  });

  group('ExportShareTracker', () {
    test('is idle until a share begins and again when the last one ends', () {
      final tracker = ExportShareTracker(now: () => now);
      expect(tracker.isIdle, isTrue);
      final first = tracker.begin('/a');
      final second = tracker.begin('/b');
      expect(tracker.isIdle, isFalse);
      expect(tracker.isActive('/a'), isTrue);
      first();
      expect(tracker.isIdle, isFalse);
      expect(tracker.isActive('/a'), isFalse);
      second();
      expect(tracker.isIdle, isTrue);
    });

    test('ending twice does not free another share', () {
      final tracker = ExportShareTracker(now: () => now);
      final first = tracker.begin('/a');
      tracker.begin('/a');
      first();
      first();
      expect(tracker.isActive('/a'), isTrue);
    });
  });

  group('wipeExportFiles ("Delete all data")', () {
    Future<void> wipe(ExportShareTracker tracker) =>
        wipeExportFiles(() async => exports, tracker, now: () => now);

    test('deletes the folder and every export in it at once', () async {
      final a = await exportFile('1');
      final b = await exportFile('2', age: const Duration(hours: 5));
      await wipe(ExportShareTracker(now: () => now));
      expect(a.existsSync(), isFalse);
      expect(b.existsSync(), isFalse);
      expect(exports.existsSync(), isFalse);
    });

    test('deletes the share_plus copy of an export, not of a backup', () async {
      final export = await cacheCopy('gann-square-of-nine_dates_17x17.xlsx');
      final backup = await cacheCopy('zodiann-backup-2026-12-28.json');
      final other = await cacheCopy('gann-square-of-nine_notes.txt');
      await wipe(ExportShareTracker(now: () => now));
      expect(export.existsSync(), isFalse);
      expect(backup.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
    });

    test('deletes the share_plus copies of degree-crossings exports', () async {
      final csv = await cacheCopy(
        'gann-degree-crossings_20260101_20261231.csv',
      );
      final xlsx = await cacheCopy(
        'gann-degree-crossings_20260101_20261231.xlsx',
      );
      final other = await cacheCopy('gann-degree-crossings_notes.txt');
      final backup = await cacheCopy('zodiann-backup-2026-12-28.json');
      await wipe(ExportShareTracker(now: () => now));
      expect(csv.existsSync(), isFalse);
      expect(xlsx.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      expect(backup.existsSync(), isTrue);
    });

    test('deletes the share_plus copy of a cell-list csv export', () async {
      final csv = await cacheCopy(
        'gann-square-of-nine_dates_43x43_cell-list.csv',
      );
      final backup = await cacheCopy('zodiann-backup-2026-12-28.json');
      await wipe(ExportShareTracker(now: () => now));
      expect(csv.existsSync(), isFalse);
      expect(backup.existsSync(), isTrue);
    });

    test('mixed: protects only the active and the recent share', () async {
      final active = await exportFile(
        'active',
        age: const Duration(minutes: 1),
      );
      final recent = await exportFile('recent', age: const Duration(hours: 3));
      final expired = await exportFile(
        'expired',
        age: const Duration(hours: 4),
      );
      final unshared = await exportFile(
        'unshared',
        age: const Duration(hours: 5),
      );
      final stray = File(join([exports.path, 'notes.txt']))
        ..writeAsStringSync('x');
      final activeCopy = await cacheCopy('gann-square-of-nine_active.xlsx');
      final recentCopy = await cacheCopy('gann-square-of-nine_recent.xlsx');
      final expiredCopy = await cacheCopy('gann-square-of-nine_expired.xlsx');
      final backup = await cacheCopy('zodiann-backup-2026-12-28.json');

      var clock = now.subtract(const Duration(hours: 2));
      final tracker = ExportShareTracker(now: () => clock);
      tracker.begin(expired.parent.path)(); // ended 2 hours ago
      clock = now.subtract(const Duration(minutes: 10));
      tracker.begin(recent.parent.path)(); // ended 10 minutes ago
      tracker.begin(active.parent.path); // still open

      await wipe(tracker);

      expect(active.existsSync(), isTrue);
      expect(recent.existsSync(), isTrue);
      expect(expired.existsSync(), isFalse);
      expect(unshared.existsSync(), isFalse);
      expect(stray.existsSync(), isFalse);
      expect(activeCopy.existsSync(), isTrue);
      expect(recentCopy.existsSync(), isTrue);
      expect(expiredCopy.existsSync(), isFalse);
      expect(backup.existsSync(), isTrue);
    });

    test('a share ended exactly one grace period ago is deleted', () async {
      final file = await exportFile('a');
      var clock = now.subtract(exportCleanupGrace);
      final tracker = ExportShareTracker(now: () => clock);
      tracker.begin(file.parent.path)();
      clock = now;
      await wipe(tracker);
      expect(file.existsSync(), isFalse);
    });

    test(
      'the protected export goes once its grace period has passed',
      () async {
        final file = await exportFile('a');
        final tracker = ExportShareTracker(now: () => now);
        tracker.begin(file.parent.path)();
        await wipe(tracker);
        expect(file.existsSync(), isTrue);
        await wipeExportFiles(
          () async => exports,
          tracker,
          now: () => now.add(exportCleanupGrace),
        );
        expect(file.existsSync(), isFalse);
      },
    );

    test('a share that begins while the folder is looked up stays', () async {
      final file = await exportFile('a', age: const Duration(hours: 1));
      final copy = await cacheCopy('gann-square-of-nine_a.xlsx');
      final other = await cacheCopy('gann-square-of-nine_b.xlsx');
      final tracker = ExportShareTracker(now: () => now);
      await wipeExportFiles(
        () async {
          tracker.begin(file.parent.path);
          return exports;
        },
        tracker,
        now: () => now,
      );
      expect(file.existsSync(), isTrue);
      expect(copy.existsSync(), isTrue);
      expect(other.existsSync(), isFalse);
    });

    test('a stray folder in the export folder goes too', () async {
      final stray = Directory(join([exports.path, 'old-stuff']))
        ..createSync(recursive: true);
      File(join([stray.path, 'x.bin'])).writeAsStringSync('x');
      await wipe(ExportShareTracker(now: () => now));
      expect(stray.existsSync(), isFalse);
      expect(exports.existsSync(), isFalse);
    });

    test('does not wait: it returns while a share is open', () async {
      final file = await exportFile('a');
      final other = await exportFile('b', age: const Duration(hours: 1));
      final tracker = ExportShareTracker(now: () => now);
      tracker.begin(file.parent.path);
      await wipe(tracker);
      expect(file.existsSync(), isTrue);
      expect(other.existsSync(), isFalse);
    });

    test('a folder that cannot be found never throws', () async {
      await wipeExportFiles(
        () async => throw const FileSystemException('no temp dir'),
        ExportShareTracker(now: () => now),
      );
      await wipe(ExportShareTracker(now: () => now));
    });
  });
}
