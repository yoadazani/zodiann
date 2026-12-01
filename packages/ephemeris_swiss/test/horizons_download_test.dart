// ZOD-TST-001, ZOD-TST-005: the shared download code
// (tool/horizons/download.dart). Nothing here reaches the network: the HTTP GET
// is a fake, opening a connection fails, and every file is written into a
// temporary directory.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../tool/horizons/download.dart';

/// A test during which opening a connection fails.
void _offlineTest(String name, Future<void> Function() body) {
  test(
    name,
    () => HttpOverrides.runZoned(
      body,
      createHttpClient: (_) =>
          throw StateError('a test tried to open a connection'),
    ),
  );
}

void main() {
  late Directory scratch;

  setUp(() {
    scratch = Directory.systemTemp.createTempSync('zod_tst_005_download');
  });
  tearDown(() => scratch.deleteSync(recursive: true));

  String inScratch(String name) => '${scratch.path}/$name';

  test('the covered instants of the shared date set are the 61', () {
    final dates =
        ((jsonDecode(
                  File('../astro_core/test/fixtures/reference_dates.json')
                      .readAsStringSync(),
                ) as Map<String, Object?>)['dates']!
                as List<Object?>)
            .cast<String>();
    final covered = backupInstants(dates);

    expect(covered, hasLength(61));
    expect(covered.first, '1899-12-31T12:00:00Z');
    expect(covered.last, '2100-01-01T12:00:00Z');
    expect(dates.toSet().difference(covered.toSet()), {
      '2100-07-01T00:00:00Z',
      '2100-12-31T00:00:00Z',
      '2100-12-31T23:59:59Z',
    });
  });

  test('backupInstants sorts and keeps both boundaries', () {
    expect(
      backupInstants([
        '2100-01-01T12:00:01Z',
        '2100-01-01T12:00:00Z',
        '1899-12-31T11:59:59Z',
        '1899-12-31T12:00:00Z',
      ]),
      ['1899-12-31T12:00:00Z', '2100-01-01T12:00:00Z'],
    );
  });

  group('downloadHorizonsAnswer', () {
    _offlineTest('saves the bytes and returns them decoded', () async {
      final text = await downloadHorizonsAnswer(
        scratch,
        'a',
        Uri.parse('https://example.invalid/'),
        (_) async => (statusCode: 200, bytes: 'answer\n'.codeUnits),
      );
      expect(text, 'answer\n');
      expect(File(inScratch('a.txt')).readAsStringSync(), 'answer\n');
    });

    _offlineTest('saves a non-200 body and throws', () async {
      await expectLater(
        downloadHorizonsAnswer(
          scratch,
          'a',
          Uri.parse('https://example.invalid/'),
          (_) async => (statusCode: 503, bytes: 'busy\n'.codeUnits),
        ),
        throwsA(isA<HttpException>()),
      );
      expect(File(inScratch('a.http503.txt')).readAsStringSync(), 'busy\n');
      expect(File(inScratch('a.txt')).existsSync(), isFalse);
    });
  });
}
