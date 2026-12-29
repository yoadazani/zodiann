import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/export_failure.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:astro_mobile/src/export_files/file_export_delivery.dart';
import 'package:flutter_test/flutter_test.dart';

String join(List<String> parts) => parts.join(Platform.pathSeparator);

ExportFile exportFile({String name = 'gann-square-of-nine_numbers_9x9.xlsx'}) =>
    ExportFile(name: name, bytes: Uint8List.fromList([0x50, 0x4b, 1, 2, 3]));

void main() {
  late Directory root;
  late Directory exports;
  late ExportShareTracker tracker;
  late DateTime clock;
  final shared = <File>[];
  var outcome = ExportShareOutcome.shared;
  Future<ExportShareOutcome> Function(File)? onShare;

  FileExportDelivery delivery({
    ExportFileWriter? write,
    Duration grace = exportCleanupGrace,
  }) => FileExportDelivery(
    directory: () async => exports,
    shareFile: (file) async {
      shared.add(file);
      return onShare != null ? onShare!(file) : outcome;
    },
    tracker: tracker,
    now: () => clock,
    grace: grace,
    write: write,
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('zodiann_export_delivery_');
    exports = Directory(join([root.path, 'zodiann-export']));
    clock = DateTime.utc(2026, 12, 28, 12);
    tracker = ExportShareTracker(now: () => clock);
    shared.clear();
    outcome = ExportShareOutcome.shared;
    onShare = null;
  });
  tearDown(() => root.delete(recursive: true));

  /// Lets the real file operations run until [condition] holds.
  Future<void> waitUntil(bool Function() condition) async {
    for (var i = 0; i < 200 && !condition(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(condition(), isTrue);
  }

  Matcher storageFull() => throwsA(
    isA<ExportDeliveryException>().having(
      (e) => e.failure,
      'failure',
      ExportFailure.storageFull,
    ),
  );

  group('save', () {
    test(
      'writes exactly the bytes under the export name and is saved',
      () async {
        final file = exportFile();
        expect(await delivery().save(file), ExportSaveOutcome.saved);
        final files = exports
            .listSync(recursive: true)
            .whereType<File>()
            .toList();
        expect(files, hasLength(1));
        expect(files.single.uri.pathSegments.last, file.name);
        expect(files.single.readAsBytesSync(), file.bytes);
      },
    );

    test('is never canceled: there is no save dialog (D1)', () async {
      for (var i = 0; i < 3; i++) {
        clock = clock.add(const Duration(seconds: 1));
        expect(await delivery().save(exportFile()), ExportSaveOutcome.saved);
      }
    });

    test('two saves with a fixed clock get different folders', () async {
      final d = delivery();
      await d.save(exportFile());
      await d.save(exportFile());
      expect(exports.listSync(), hasLength(2));
    });

    test('keeps an earlier export younger than the grace period', () async {
      final d = delivery();
      final first = exportFile();
      await d.save(first);
      clock = clock.add(const Duration(minutes: 5));
      await d.save(exportFile());
      expect(exports.listSync(), hasLength(2));
    });

    test('removes an export older than the grace period', () async {
      final d = delivery();
      await d.save(exportFile());
      clock = clock.add(const Duration(hours: 2));
      await d.save(exportFile());
      expect(exports.listSync(), hasLength(1));
    });

    test('never removes a folder a share in flight uses', () async {
      final d = delivery();
      final first = exportFile();
      await d.save(first);
      final gate = Completer<ExportShareOutcome>();
      onShare = (_) => gate.future;
      final sharing = d.share(first);
      await waitUntil(() => !tracker.isIdle);
      clock = clock.add(const Duration(hours: 2));
      await d.save(exportFile());
      expect(exports.listSync(), hasLength(2));
      gate.complete(ExportShareOutcome.shared);
      await sharing;
    });

    test('keeps a folder whose share ended within the grace period', () async {
      final d = delivery();
      final first = exportFile();
      await d.save(first);
      clock = clock.add(const Duration(minutes: 59));
      await d.share(first);
      clock = clock.add(const Duration(minutes: 10));
      await d.save(exportFile());
      expect(exports.listSync(), hasLength(2));
    });
  });

  group('storage failures (D5)', () {
    for (final code in [28, 112]) {
      test('the out-of-space code $code is the storage-full error', () async {
        final d = delivery(
          write: (target, bytes) async => throw FileSystemException(
            'full',
            target.path,
            OSError('No space left on device', code),
          ),
        );
        await expectLater(d.save(exportFile()), storageFull());
        expect(
          exports.existsSync() ? exports.listSync() : <FileSystemEntity>[],
          isEmpty,
        );
      });
    }

    test('another file error passes through unchanged', () async {
      final error = FileSystemException(
        'denied',
        'x',
        OSError('Permission denied', 13),
      );
      final d = delivery(write: (target, bytes) async => throw error);
      await expectLater(d.save(exportFile()), throwsA(same(error)));
    });

    test('an error with no OS error passes through unchanged', () async {
      const error = FileSystemException('odd');
      final d = delivery(write: (target, bytes) async => throw error);
      await expectLater(d.save(exportFile()), throwsA(same(error)));
    });

    test('a partial file is removed', () async {
      final d = delivery(
        write: (target, bytes) async {
          await target.create(recursive: true);
          await target.writeAsBytes(const [1]);
          throw FileSystemException('full', target.path, OSError('', 28));
        },
      );
      await expectLater(d.save(exportFile()), storageFull());
      expect(exports.listSync(recursive: true).whereType<File>(), isEmpty);
    });

    test(
      'running out of space while creating the folder is storage full',
      () async {
        final d = delivery(
          write: (target, bytes) async => throw FileSystemException(
            'Creation failed',
            target.parent.path,
            OSError('No space left on device', 28),
          ),
        );
        await expectLater(d.save(exportFile()), storageFull());
      },
    );
  });

  group('share', () {
    test('hands the saved file to the sheet and returns its outcome', () async {
      final d = delivery();
      final file = exportFile();
      await d.save(file);
      outcome = ExportShareOutcome.dismissed;
      expect(await d.share(file), ExportShareOutcome.dismissed);
      outcome = ExportShareOutcome.shared;
      expect(await d.share(file), ExportShareOutcome.shared);
      expect(shared.last.readAsBytesSync(), file.bytes);
      expect(shared.last.uri.pathSegments.last, file.name);
    });

    test('uses the folder of its own export, with its own bytes', () async {
      final d = delivery();
      final first = exportFile();
      final second = ExportFile(name: first.name, bytes: Uint8List(7));
      await d.save(first);
      await d.save(second);
      await d.share(first);
      expect(shared.single.readAsBytesSync(), first.bytes);
      await d.share(second);
      expect(shared.last.readAsBytesSync(), second.bytes);
      expect(shared.first.parent.path, isNot(shared.last.parent.path));
    });

    test('rewrites a file that was removed after the save', () async {
      final d = delivery();
      final file = exportFile();
      await d.save(file);
      await exports.delete(recursive: true);
      await d.share(file);
      expect(shared.single.readAsBytesSync(), file.bytes);
    });

    test('a file that was never saved gets a folder of its own', () async {
      final file = exportFile();
      await delivery().share(file);
      expect(shared.single.readAsBytesSync(), file.bytes);
      expect(shared.single.path, startsWith(exports.path));
    });

    test(
      'a share error propagates, keeps the file and frees the tracker',
      () async {
        final d = delivery();
        final file = exportFile();
        await d.save(file);
        onShare = (_) async => throw StateError('no sheet');
        await expectLater(d.share(file), throwsStateError);
        expect(shared.single.existsSync(), isTrue);
        expect(tracker.isIdle, isTrue);
      },
    );

    test('the folder is in use while the sheet is open', () async {
      final d = delivery();
      final file = exportFile();
      await d.save(file);
      final gate = Completer<ExportShareOutcome>();
      onShare = (_) => gate.future;
      final sharing = d.share(file);
      await waitUntil(() => !tracker.isIdle);
      expect(tracker.isIdle, isFalse);
      gate.complete(ExportShareOutcome.dismissed);
      await sharing;
      expect(tracker.isIdle, isTrue);
    });
  });
}
