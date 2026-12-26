// Guards the pre-audit in docs/privacy/dependency-audit.md: the export code
// uses the in-memory ZIP codec only. `archive_io.dart` reaches `posix` and
// through it `dart:ffi`; nothing in `lib/` may import them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

/// The imports of [source] that the export code must not use.
List<String> forbiddenImports(String source) => [
  for (final line in source.split('\n'))
    if (_import.firstMatch(line)?.group(1) case final uri?)
      if (uri.startsWith('package:archive/') &&
              uri != 'package:archive/archive.dart' ||
          uri.startsWith('package:posix/') ||
          uri.startsWith('package:ffi/') ||
          uri == 'dart:ffi' ||
          uri == 'dart:io' ||
          uri == 'dart:html')
        uri,
];

void main() {
  group('forbiddenImports', () {
    test('flags the disk entry point, posix, ffi and dart:io', () {
      const bad = '''
import 'package:archive/archive_io.dart';
import "package:posix/posix.dart";
export 'package:ffi/ffi.dart';
import 'dart:ffi';
import 'dart:io';
''';
      expect(forbiddenImports(bad), hasLength(5));
    });

    test('accepts the in-memory codec and plain Dart libraries', () {
      const good = '''
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'xml_text.dart';
''';
      expect(forbiddenImports(good), isEmpty);
    });
  });

  test('no file under lib/ imports a forbidden library', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    final hits = {
      for (final f in files)
        if (forbiddenImports(f.readAsStringSync()) case final h
            when h.isNotEmpty)
          f.path: h,
    };
    expect(hits, isEmpty);
  });
}
