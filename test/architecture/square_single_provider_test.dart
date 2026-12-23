// ZOD-SQR-001 (ARCH-3): the Square screen's state lives in exactly one
// Riverpod provider, the screen adds no scope of its own, and its derived
// values are pure (no riverpod in square_derived.dart). Runs from the
// workspace root. The scanner is the wheel's (wheel_single_provider.dart).
import 'dart:io';

import 'package:test/test.dart';

import 'wheel_single_provider.dart';

/// The dependency-injection providers `feature_square` may declare besides the
/// one screen-state provider (ZOD-SQR-002, owner decision), each with its
/// reason. They hold no screen state: they are inputs the state reads, which
/// the app or a test may bind.
const Map<String, String> squareInjectionProviders = {
  'squareClockProvider': 'the current instant, so tests fix the time (D3)',
  'squareTimeZoneProvider':
      'the device zone rule, so tests inject a fake zone (D3)',
  'squareRestoreProvider':
      'the saved state the app restores on relaunch, read once per build; a '
      'read-only input, not screen state (ZOD-DAT-007, D7)',
  'squareDefaultsProvider':
      'the factory or saved defaults a fresh state is seeded from; a '
      'read-only input, not screen state',
};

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

  group('the injection allowlist (ZOD-SQR-002, D3)', () {
    // The count of screen-state providers: every declaration except the
    // named injection providers.
    int screenState(String source) =>
        countProviderDeclarations(source) -
        providerDeclarationNames(source)
            .where(squareInjectionProviders.containsKey)
            .length;

    test('an allowlisted provider is not screen state', () {
      expect(
        screenState(
          'final squareClockProvider = Provider<int>((r) => 1);\n'
          'final squareTimeZoneProvider = Provider<int>((r) => 2);',
        ),
        0,
      );
    });

    test('a non-allowlisted extra provider still counts', () {
      expect(
        screenState(
          'final squareStateProvider = NotifierProvider<X, Y>(X.new);\n'
          'final extraProvider = Provider<int>((r) => 1);',
        ),
        2,
      );
    });

    test('every allowlist entry says why', () {
      for (final reason in squareInjectionProviders.values) {
        expect(reason.trim(), isNotEmpty);
      }
    });

    test('exactly one screen-state provider, squareStateProvider', () {
      final names = [
        for (final f in files)
          ...providerDeclarationNames(f.readAsStringSync()),
      ];
      expect(names.where((n) => !squareInjectionProviders.containsKey(n)), [
        'squareStateProvider',
      ]);
    });

    test('and no code-generated provider either', () {
      final count = files
          .map((f) => screenState(f.readAsStringSync()))
          .fold<int>(0, (a, b) => a + b);
      expect(count, 1, reason: 'expected 1 screen-state provider, got $count');
    });

    test('each allowlisted injection provider is declared exactly once', () {
      final names = [
        for (final f in files)
          ...providerDeclarationNames(f.readAsStringSync()),
      ];
      for (final name in squareInjectionProviders.keys) {
        expect(names.where((n) => n == name), hasLength(1), reason: name);
      }
    });
  });

  test('no ProviderScope or ProviderContainer in feature_square/lib', () {
    final bad = [
      for (final f in files)
        if (countScopes(f.readAsStringSync()) > 0) f.path,
    ];
    expect(bad, isEmpty);
  });

  for (final name in const [
    'square_derived.dart',
    'square_anchor.dart',
    'square_anchor_text.dart',
  ]) {
    test('$name exists and does not mention riverpod', () {
      final pure = files.where(
        (f) => f.path.replaceAll(r'\', '/').endsWith('/state/$name'),
      );
      expect(pure, hasLength(1));
      expect(mentionsRiverpod(pure.single.readAsStringSync()), isFalse);
    });
  }
}
