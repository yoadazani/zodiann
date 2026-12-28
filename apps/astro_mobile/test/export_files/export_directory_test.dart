import 'dart:async';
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

  group('deleteExportLeftovers without an age limit (the wipe)', () {
    test('deletes the folder and every export in it', () async {
      final a = await exportFile('1');
      final b = await exportFile('2');
      await deleteExportLeftovers(exports);
      expect(a.existsSync(), isFalse);
      expect(b.existsSync(), isFalse);
      expect(exports.existsSync(), isFalse);
    });

    test('deletes the share_plus copy of an export, not of a backup', () async {
      final export = await cacheCopy('gann-square-of-nine_dates_17x17.xlsx');
      final backup = await cacheCopy('zodiann-backup-2026-12-28.json');
      final other = await cacheCopy('notes.txt');
      await deleteExportLeftovers(exports);
      expect(export.existsSync(), isFalse);
      expect(backup.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
    });

    test('a missing folder and no share_plus sibling do not throw', () async {
      await deleteExportLeftovers(exports);
      await deleteExportLeftovers(
        Directory(join([root.path, 'nowhere', 'zodiann-export'])),
      );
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

    test('whenIdle completes only when the last share ends', () async {
      final tracker = ExportShareTracker(now: () => now);
      final end = tracker.begin('/a');
      var done = false;
      unawaited(tracker.whenIdle().then((_) => done = true));
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      end();
      await Future<void>.delayed(Duration.zero);
      expect(done, isTrue);
    });

    test('whenIdle completes at once when nothing is shared', () async {
      await ExportShareTracker(now: () => now).whenIdle();
    });
  });
  group('wipeExportFiles ("Delete all data")', () {
    test('an idle tracker deletes on the first turn', () async {
      final file = await exportFile('a');
      await wipeExportFiles(
        () async => exports,
        ExportShareTracker(now: () => now),
      );
      expect(file.existsSync(), isFalse);
    });

    test('waits for a share in flight, then deletes', () async {
      final file = await exportFile('a');
      final tracker = ExportShareTracker(now: () => now);
      final end = tracker.begin(file.parent.path);
      final wiping = wipeExportFiles(() async => exports, tracker);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(file.existsSync(), isTrue);
      end();
      await wiping;
      expect(file.existsSync(), isFalse);
    });

    test('a share that begins during the wait delays it again', () async {
      final file = await exportFile('a');
      final tracker = ExportShareTracker(now: () => now);
      final first = tracker.begin(file.parent.path);
      final wiping = wipeExportFiles(() async => exports, tracker);
      await Future<void>.delayed(Duration.zero);
      final second = tracker.begin(file.parent.path);
      first();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(file.existsSync(), isTrue);
      second();
      await wiping;
      expect(file.existsSync(), isFalse);
    });

    test('a share that never ends is cut off by the cap', () async {
      final file = await exportFile('a');
      final tracker = ExportShareTracker(now: () => now);
      tracker.begin(file.parent.path);
      await wipeExportFiles(
        () async => exports,
        tracker,
        maxWait: const Duration(milliseconds: 30),
      );
      expect(file.existsSync(), isFalse);
    });

    test('a folder that cannot be found never throws', () async {
      await wipeExportFiles(
        () async => throw const FileSystemException('no temp dir'),
        ExportShareTracker(now: () => now),
      );
    });
  });
}
