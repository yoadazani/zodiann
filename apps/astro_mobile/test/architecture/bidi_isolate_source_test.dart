// ZOD-L10-006 (L-7): the direction isolates have one home. Every mark
// (U+2060, U+2066 to U+2069) in the app's and the packages' `lib/` sits in
// `bidi_isolate.dart`, so no widget grows a private wrapper again, and none of
// them reaches the ARB files or the localization source data.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _escaped = RegExp(r'\\u206[6-9]|\\u2060|0x206[6-9]|0x2060');
final _literal = RegExp('[\u2060\u2066-\u2069]');

/// Whether [source] writes a mark, as an escape, a code point or the
/// character itself.
bool holdsMark(String source) =>
    _literal.hasMatch(source) || _escaped.hasMatch(source);

/// The files under [roots] with the [extension] that hold a mark, skipping the
/// generated localization sources when [skipGenerated] is set.
List<String> marked(
  Iterable<String> roots,
  String extension, {
  bool skipGenerated = true,
}) {
  final out = <String>[];
  for (final root in roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll('\\', '/');
      if (!path.endsWith(extension)) continue;
      if (skipGenerated && path.contains('/lib/l10n/')) continue;
      if (path.contains('/.dart_tool/')) continue;
      if (holdsMark(f.readAsStringSync())) out.add(path);
    }
  }
  return out;
}

void main() {
  const libs = [
    '../../apps/astro_mobile/lib',
    '../../packages/feature_square/lib',
    '../../packages/feature_wheel/lib',
    '../../packages/shared_ui/lib',
    '../../packages/shared_storage/lib',
    '../../packages/shared_export_xlsx/lib',
    '../../packages/gann_core/lib',
    '../../packages/astro_core/lib',
  ];

  test('the marks are written in bidi_isolate.dart and nowhere else', () {
    final files = marked(libs, '.dart');
    expect(files.map((p) => p.split('/').last).toList(), ['bidi_isolate.dart']);
  });

  test('no ARB file holds an isolate mark', () {
    expect(
      marked(
        ['../../packages/shared_ui/lib/l10n'],
        '.arb',
        skipGenerated: false,
      ),
      isEmpty,
    );
  });

  test('the scan sees each form (control)', () {
    expect(holdsMark(r"const a = '\u2066';"), isTrue);
    expect(holdsMark('const b = 0x2069;'), isTrue);
    expect(holdsMark('const c = 0x2060;'), isTrue);
    expect(holdsMark("const d = '\u2068';"), isTrue);
    expect(holdsMark("const e = 'plain';"), isFalse);
  });
}
