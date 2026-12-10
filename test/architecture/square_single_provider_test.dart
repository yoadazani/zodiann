// ZOD-SQR-001 (ARCH-3): the Square screen's state lives in exactly one
// Riverpod provider, the screen adds no scope of its own, and its derived
// values are pure (no riverpod in square_derived.dart). Runs from the
// workspace root. The scanner is the wheel's (wheel_single_provider.dart).
import 'dart:io';

import 'package:test/test.dart';

import 'wheel_single_provider.dart';

List<File> _dartFiles(String dir) => Directory(dir).existsSync()
    ? Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
    : [];

void main() {
  const lib = 'packages/feature_square/lib';
  final files = _dartFiles(lib);

  group('the scanner (controls)', () {
    test('two providers are two, and a scope is found', () {
      expect(
        providerDeclarationNames(
          'final aProvider = Provider((r) => 1);\n'
          'final bProvider = NotifierProvider<X, Y>(X.new);',
        ),
        ['aProvider', 'bProvider'],
      );
      expect(countProviderDeclarations('@riverpod\nint x(Ref r) => 1;'), 1);
      expect(
        countProviderDeclarations('@Riverpod(keepAlive: true)\nint x() => 1;'),
        1,
      );
      expect(countScopes('ProviderScope(child: x)'), 1);
      expect(
        countScopes('UncontrolledProviderScope(container: c, child: x)'),
        1,
      );
      expect(
        mentionsRiverpod("import 'package:flutter_riverpod/x.dart';"),
        isTrue,
      );
      expect(mentionsRiverpod('final x = 1;'), isFalse);
    });
  });

  test('the walk finds the square package sources', () {
    expect(files, isNotEmpty);
  });

  test('exactly one provider, squareStateProvider, in feature_square/lib', () {
    final names = [
      for (final f in files) ...providerDeclarationNames(f.readAsStringSync()),
    ];
    expect(names, ['squareStateProvider']);
  });

  test('and no code-generated provider either', () {
    final count = files
        .map((f) => countProviderDeclarations(f.readAsStringSync()))
        .fold<int>(0, (a, b) => a + b);
    expect(count, 1, reason: 'expected 1 provider declaration, found $count');
  });

  test('no ProviderScope or ProviderContainer in feature_square/lib', () {
    final bad = [
      for (final f in files)
        if (countScopes(f.readAsStringSync()) > 0) f.path,
    ];
    expect(bad, isEmpty);
  });

  test('square_derived.dart exists and does not mention riverpod', () {
    final derived = files.where(
      (f) =>
          f.path.replaceAll(r'\', '/').endsWith('/state/square_derived.dart'),
    );
    expect(derived, hasLength(1));
    expect(mentionsRiverpod(derived.single.readAsStringSync()), isFalse);
  });
}
