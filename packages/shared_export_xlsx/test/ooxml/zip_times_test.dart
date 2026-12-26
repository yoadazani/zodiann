import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/zip_times.dart';

import '../support/zip_support.dart';

Uint8List sampleZip() {
  final archive = Archive()
    ..add(ArchiveFile.bytes('a.txt', utf8.encode('hello hello hello hello')))
    ..add(ArchiveFile.bytes('dir/b.txt', utf8.encode('world world world')));
  return ZipEncoder().encodeBytes(
    archive,
    modified: DateTime(2001, 2, 3, 4, 5, 6),
  );
}

void main() {
  test('the fixed fields are 12:00:00 on 2026-01-01', () {
    expect(zipFixedDosTime, (12 << 11) | (0 << 5) | 0);
    expect(zipFixedDosDate, ((2026 - 1980) << 9) | (1 << 5) | 1);
  });

  test('every local and central DOS time and date becomes the constant', () {
    final raw = sampleZip();
    expect(
      readZipTimes(raw).central.first,
      isNot((zipFixedDosTime, zipFixedDosDate)),
    );
    final out = normalizeZipDosTimes(raw);
    final t = readZipTimes(out);
    expect(t.central, [
      (zipFixedDosTime, zipFixedDosDate),
      (zipFixedDosTime, zipFixedDosDate),
    ]);
    expect(t.local, t.central);
  });

  test('zips that differ only in their DOS times normalise to equal bytes', () {
    final a = sampleZip();
    final b = Uint8List.fromList(a);
    scrambleZipTimes(b, 0x1234, 0x4321); // what another time zone would write
    expect(a, isNot(orderedEquals(b)));
    expect(normalizeZipDosTimes(a), orderedEquals(normalizeZipDosTimes(b)));
  });

  test('the content and checksums survive', () {
    final out = ZipDecoder().decodeBytes(
      normalizeZipDosTimes(sampleZip()),
      verify: true,
    );
    expect(
      utf8.decode(out.findFile('a.txt')!.content as List<int>),
      'hello hello hello hello',
    );
    expect(
      utf8.decode(out.findFile('dir/b.txt')!.content as List<int>),
      'world world world',
    );
  });

  test('input is left untouched; a non-zip is rejected', () {
    final raw = sampleZip();
    final copy = Uint8List.fromList(raw);
    normalizeZipDosTimes(raw);
    expect(raw, orderedEquals(copy));
    expect(() => normalizeZipDosTimes(Uint8List(10)), throwsStateError);
    expect(() => normalizeZipDosTimes(Uint8List(40)), throwsStateError);
  });
}
