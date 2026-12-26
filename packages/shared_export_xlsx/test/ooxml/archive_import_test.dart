// Guards the pre-audit in docs/privacy/dependency-audit.md: the export code
// uses the in-memory ZIP codec only. `archive_io.dart` reaches `posix` and
// through it `dart:ffi`; nothing in `lib/` may import them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// A whole directive, which may span lines and carry `if (...)` configurations
// with further URIs: every quoted URI inside it counts.
final _directive = RegExp(r'(?:^|\n)\s*(?:import|export)\s[^;]*;');
final _quoted = RegExp('''['"]([^'"]+)['"]''');

bool _forbidden(String uri) =>
    uri.startsWith('package:archive/') &&
        uri != 'package:archive/archive.dart' ||
    uri.startsWith('package:posix/') ||
    uri.startsWith('package:ffi/') ||
    uri == 'dart:ffi' ||
    uri == 'dart:io' ||
    uri == 'dart:html';

/// The imports of [source] that the export code must not use.
List<String> forbiddenImports(String source) => [
  for (final d in _directive.allMatches(source))
    for (final q in _quoted.allMatches(d.group(0)!))
      if (_forbidden(q.group(1)!)) q.group(1)!,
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

    test('flags a multi-line or conditional import', () {
      const bad = '''
import 'package:archive/archive.dart'
    if (dart.library.io) 'package:archive/archive_io.dart';
export
  'dart:ffi';
''';
      expect(forbiddenImports(bad), [
        'package:archive/archive_io.dart',
        'dart:ffi',
      ]);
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
