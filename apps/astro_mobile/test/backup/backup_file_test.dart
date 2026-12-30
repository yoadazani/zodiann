import 'dart:convert';

import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';

SquareConfig _square(String id, {String name = 'Square'}) => SquareConfig(
  id: id,
  name: name,
  mode: SquareMode.dates,
  anchor: OffsetDateTime(DateTime.utc(2026, 3, 29, 1, 30), 120),
  stepHours: 4,
  size: 9,
  spiralStart: SpiralStart.up,
  spiralRotation: SpiralRotation.ccw,
  highlights: [
    HighlightRule(
      id: 'r1',
      label: 'Cardinal',
      match: AnglesMatch([0, 90, 180, 270]),
      colorToken: 'accent',
      priority: 1,
    ),
  ],
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 2),
);

Map<String, Object?> _valid({
  Object? version = 1,
  Object? settings = const <String, Object?>{},
  Object? squares = const <Object?>[],
  Object? format = 'zodiann-backup',
}) => {
  'format': format,
  'version': ?version,
  'settings': settings,
  'squares': squares,
};

BackupProblem _problem(String text) {
  try {
    BackupFile.decode(text);
  } on BackupFormatException catch (e) {
    return e.problem;
  }
  fail('decode accepted: $text');
}

BackupProblem _problemOf(Object? json) => _problem(jsonEncode(json));

void main() {
  test('round trip keeps every setting type and every square', () {
    final file = BackupFile(
      exportedAt: DateTime.utc(2026, 12, 22, 8),
      settings: const {
        'b': true,
        'i': 7,
        'd': 1.0,
        's': 'שלום',
        'l': ['a', 'ב'],
      },
      squares: [
        _square('a'),
        _square('b', name: 'עברית'),
      ],
    );
    final back = BackupFile.decode(file.encode());
    expect(back.exportedAt, file.exportedAt);
    expect(back.settings, file.settings);
    expect(back.settings['d'], isA<double>());
    expect(back.squares, file.squares);
    expect(back.squares.first.anchor!.offsetMinutes, 120);
  });

  test('an empty backup round-trips', () {
    final back = BackupFile.decode(
      BackupFile(
        exportedAt: null,
        settings: const {},
        squares: const [],
      ).encode(),
    );
    expect(back.settings, isEmpty);
    expect(back.squares, isEmpty);
    expect(back.exportedAt, isNull);
  });

  test('encoding is stable', () {
    BackupFile make() => BackupFile(
      exportedAt: DateTime.utc(2026),
      settings: const {'b': 1, 'a': 2},
      squares: [_square('x')],
    );
    expect(make().encode(), make().encode());
  });

  test('encode refuses a non-finite double', () {
    expect(
      () => BackupFile(
        exportedAt: null,
        settings: {'d': double.nan},
        squares: const [],
      ).encode(),
      throwsArgumentError,
    );
  });

  test('the repeated hour and a 45-minute offset survive a backup file', () {
    SquareConfig at(String id, OffsetDateTime anchor) => SquareConfig(
      id: id,
      name: id,
      mode: SquareMode.datetime,
      anchor: anchor,
      size: 9,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    // 23:30 twice when the clock goes back: at +180, then at +120.
    final first = OffsetDateTime(DateTime.utc(2026, 10, 24, 20, 30), 180);
    final second = OffsetDateTime(DateTime.utc(2026, 10, 24, 21, 30), 120);
    final nepal = OffsetDateTime(DateTime.utc(2026, 6, 1, 6, 15), 345);
    final back = BackupFile.decode(
      BackupFile(
        exportedAt: null,
        settings: const {},
        squares: [at('a', first), at('b', second), at('c', nepal)],
      ).encode(),
    );
    expect([for (final s in back.squares) s.anchor], [first, second, nepal]);
    expect(
      [for (final s in back.squares) s.anchor!.offsetMinutes],
      [180, 120, 345],
    );
  });

  test('an anchor without an offset is an invalid file, not a guess', () {
    final square = _square('x').toJson()..['anchor'] = '2026-03-29T03:30:00';
    expect(_problemOf(_valid(squares: [square])), BackupProblem.invalid);
  });

  group('rejections', () {
    test('not JSON', () => expect(_problem('nope'), BackupProblem.notJson));
    test('empty text', () => expect(_problem(''), BackupProblem.notJson));
    test(
      'not an object',
      () => expect(_problem('[]'), BackupProblem.notABackup),
    );
    test(
      'another format',
      () =>
          expect(_problemOf(_valid(format: 'other')), BackupProblem.notABackup),
    );
    test(
      'no format',
      () => expect(_problemOf({'version': 1}), BackupProblem.notABackup),
    );
    test(
      'no version',
      () => expect(_problemOf(_valid(version: null)), BackupProblem.noVersion),
    );
    test(
      'a string version',
      () => expect(_problemOf(_valid(version: '1')), BackupProblem.noVersion),
    );
    test(
      'a fractional version',
      () => expect(_problemOf(_valid(version: 1.5)), BackupProblem.noVersion),
    );
    test(
      'a newer version',
      () => expect(_problemOf(_valid(version: 2)), BackupProblem.newerVersion),
    );
    test(
      'version 0',
      () => expect(_problemOf(_valid(version: 0)), BackupProblem.invalid),
    );
    test(
      'a square missing a field',
      () => expect(
        _problemOf(
          _valid(
            squares: [
              {..._square('a').toJson()}..remove('size'),
            ],
          ),
        ),
        BackupProblem.invalid,
      ),
    );
    test(
      'settings of the wrong JSON type',
      () => expect(_problemOf(_valid(settings: [])), BackupProblem.invalid),
    );
    test(
      'squares of the wrong JSON type',
      () => expect(_problemOf(_valid(squares: {})), BackupProblem.invalid),
    );
    test(
      'an empty setting key',
      () =>
          expect(_problemOf(_valid(settings: {'': 1})), BackupProblem.invalid),
    );
    test(
      'a null setting',
      () => expect(
        _problemOf(_valid(settings: {'k': null})),
        BackupProblem.invalid,
      ),
    );
    test(
      'a list of numbers',
      () => expect(
        _problemOf(
          _valid(
            settings: {
              'k': [1, 2],
            },
          ),
        ),
        BackupProblem.invalid,
      ),
    );
    test(
      'an owned key of the wrong type',
      () => expect(
        _problemOf(_valid(settings: {'theme': 5})),
        BackupProblem.invalid,
      ),
    );
    test(
      'an owned int key holding text',
      () => expect(
        _problemOf(_valid(settings: {'squareDefaultSize': '17'})),
        BackupProblem.invalid,
      ),
    );
    test(
      'language and dateOrder are owned keys: system and mdy are accepted',
      () {
        final file = BackupFile(
          exportedAt: DateTime.utc(2026),
          settings: const {'language': 'system', 'dateOrder': 'mdy'},
          squares: const [],
        );
        expect(BackupFile.decode(file.encode()).settings, file.settings);
      },
    );
    test(
      'an owned dateOrder holding a number',
      () => expect(
        _problemOf(_valid(settings: {'dateOrder': 3})),
        BackupProblem.invalid,
      ),
    );
    test('more than 100 squares', () {
      final squares = [for (var i = 0; i < 101; i++) _square('s$i').toJson()];
      expect(
        _problemOf(_valid(squares: squares)),
        BackupProblem.tooManySquares,
      );
    });
    test('over the size limit', () {
      final text = ' ' * (BackupFile.maxBytes + 1);
      expect(_problem(text), BackupProblem.tooLarge);
    });
    test('the size limit counts bytes, not characters', () {
      // 'ש' is two bytes in UTF-8.
      final text = 'ש' * (BackupFile.maxBytes ~/ 2 + 1);
      expect(_problem(text), BackupProblem.tooLarge);
    });
  });

  test('unknown setting keys are kept', () {
    final back = BackupFile.decode(
      jsonEncode(_valid(settings: {'future.key': 'x'})),
    );
    expect(back.settings, {'future.key': 'x'});
  });

  test('exportedAt is optional', () {
    expect(BackupFile.decode(jsonEncode(_valid())).exportedAt, isNull);
  });

  test('a leading BOM is accepted', () {
    expect(BackupFile.decode('﻿${jsonEncode(_valid())}').squares, isEmpty);
  });
}
