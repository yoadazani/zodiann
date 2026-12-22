import 'dart:convert';

import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/backup_gateways.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Matcher _problem(BackupProblem p) => throwsA(
  isA<BackupFormatException>().having((e) => e.problem, 'problem', p),
);

void main() {
  test('the providers resolve without touching a platform channel', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(shareBackupProvider), isNotNull);
    expect(container.read(pickBackupProvider), isNotNull);
  });

  group('readBackupText', () {
    test('decodes UTF-8 including Hebrew', () async {
      final bytes = utf8.encode('{"שלום": 1}');
      expect(
        await readBackupText(bytes.length, () async => bytes),
        '{"שלום": 1}',
      );
    });

    test('a file longer than the limit is never read', () async {
      var read = false;
      await expectLater(
        readBackupText(BackupFile.maxBytes + 1, () async {
          read = true;
          return const [];
        }),
        _problem(BackupProblem.tooLarge),
      );
      expect(read, isFalse);
    });

    test('an unknown length is checked after reading', () async {
      await expectLater(
        readBackupText(
          null,
          () async => List.filled(BackupFile.maxBytes + 1, 32),
        ),
        _problem(BackupProblem.tooLarge),
      );
    });

    test('invalid UTF-8 is notJson', () async {
      await expectLater(
        readBackupText(2, () async => [0xff, 0xfe]),
        _problem(BackupProblem.notJson),
      );
    });

    test('a UTF-8 BOM is dropped by the UTF-8 decoder', () async {
      final bytes = [0xef, 0xbb, 0xbf, ...utf8.encode('{}')];
      expect(await readBackupText(bytes.length, () async => bytes), '{}');
    });
  });
}
