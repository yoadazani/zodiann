import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_storage/src/database/app_database.dart';
import 'package:shared_storage/src/drift_square_store.dart';
import 'package:shared_storage/src/duplicate_square_id_exception.dart';
import 'package:shared_storage/src/saved_squares_full_exception.dart';
import 'package:shared_storage/src/square_store.dart' show maxSavedSquares;
import 'package:shared_storage/src/storage_exception.dart';
import 'package:shared_storage/src/storage_failure_reporter.dart';

DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

SquareConfig _config(
  String id, {
  String name = 'Square',
  SquareMode mode = SquareMode.dates,
  int updated = 2000,
  int created = 1000,
  int size = 9,
  int stepHours = 4,
  List<HighlightRule>? highlights,
}) {
  return SquareConfig(
    id: id,
    name: name,
    mode: mode,
    anchor: mode == SquareMode.numbers
        ? null
        : OffsetDateTime(DateTime.utc(2026, 3, 29, 1, 30), 120),
    stepHours: stepHours,
    size: size,
    spiralStart: SpiralStart.up,
    spiralRotation: SpiralRotation.ccw,
    highlights: highlights,
    createdAt: _utc(created),
    updatedAt: _utc(updated),
  );
}

/// Fails chosen operations with a SQLite error.
class _Failing extends QueryInterceptor {
  int? writeCode;
  int? openCode;

  void _write() {
    final code = writeCode;
    if (code != null) {
      throw SqliteException(extendedResultCode: code, message: 'injected');
    }
  }

  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) {
    final code = openCode;
    if (code != null) {
      throw SqliteException(extendedResultCode: code, message: 'injected');
    }
    return super.ensureOpen(executor, user);
  }

  @override
  Future<int> runInsert(QueryExecutor e, String s, List<Object?> a) {
    _write();
    return super.runInsert(e, s, a);
  }

  @override
  Future<int> runUpdate(QueryExecutor e, String s, List<Object?> a) {
    _write();
    return super.runUpdate(e, s, a);
  }

  @override
  Future<int> runDelete(QueryExecutor e, String s, List<Object?> a) {
    _write();
    return super.runDelete(e, s, a);
  }
}

Matcher _kind(StorageFailureKind kind) =>
    throwsA(isA<StorageException>().having((e) => e.kind, 'kind', kind));

void main() {
  // Several short-lived databases per file is deliberate in these tests.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DriftSquareStore store;
  late StorageFailureReporter reporter;
  late List<StorageException> reported;

  setUp(() {
    reporter = StorageFailureReporter();
    reported = [];
    reporter.failures.listen(reported.add);
    db = AppDatabase(NativeDatabase.memory());
    store = DriftSquareStore(db, reporter: reporter);
  });
  tearDown(() async {
    await store.close();
    reporter.dispose();
  });

  group('round trip', () {
    test('round-trips a SquareConfig with all fields', () async {
      for (final mode in SquareMode.values) {
        final config = _config(
          'id-${mode.name}',
          mode: mode,
          stepHours: 6,
          size: 15,
          highlights: [
            HighlightRule(
              id: 'a',
              label: 'Angles',
              match: AnglesMatch([10.5, 90]),
              colorToken: 'axis',
              priority: 4,
            ),
            HighlightRule(
              id: 'm',
              label: 'שלום',
              match: MultipleOfMatch(7.5),
              colorToken: 'eighth',
              priority: 1,
            ),
          ],
        );
        await store.save(config);
        final read = await store.get(config.id);
        expect(read, config);
        expect(read!.anchor?.offsetMinutes, config.anchor?.offsetMinutes);
      }
    });

    test('the default highlight rules round-trip', () async {
      await store.save(_config('d'));
      expect((await store.get('d'))!.highlights, defaultHighlightRules);
    });

    test('a negative offset survives', () async {
      final config = SquareConfig(
        id: 'neg',
        name: 'West',
        mode: SquareMode.datetime,
        anchor: OffsetDateTime(DateTime.utc(2026, 11, 1, 5), -300),
        size: 9,
        createdAt: _utc(1),
        updatedAt: _utc(2),
      );
      await store.save(config);
      expect((await store.get('neg'))!.anchor!.offsetMinutes, -300);
    });

    test('table columns agree with the JSON', () async {
      final config = _config('c', name: 'Named', created: 1234, updated: 5678);
      await store.save(config);
      final row = await db.select(db.savedSquares).getSingle();
      expect(row.id, 'c');
      expect(row.name, 'Named');
      expect(row.createdAt, 1234);
      expect(row.updatedAt, 5678);
    });
  });

  group('list, get, save, delete', () {
    test('save with an existing id replaces the row', () async {
      await store.save(_config('x', name: 'One'));
      await store.save(_config('x', name: 'Two', updated: 3000));
      final all = await store.list();
      expect(all, hasLength(1));
      expect(all.single.name, 'Two');
    });

    test('list is ordered by updatedAt descending, then id', () async {
      await store.save(_config('b', updated: 2000));
      await store.save(_config('a', updated: 2000));
      await store.save(_config('c', updated: 9000));
      expect([for (final s in await store.list()) s.id], ['c', 'a', 'b']);
    });

    test('two squares updated one millisecond apart order correctly', () async {
      await store.save(_config('early', updated: 5000));
      await store.save(_config('late', updated: 5001));
      expect([for (final s in await store.list()) s.id], ['late', 'early']);
    });

    test('get of an unknown id is null', () async {
      expect(await store.get('nope'), isNull);
    });

    test('delete removes only that row', () async {
      await store.save(_config('a'));
      await store.save(_config('b'));
      await store.delete('a');
      expect([for (final s in await store.list()) s.id], ['b']);
    });

    test('deleteAll removes every row', () async {
      await store.save(_config('a'));
      await store.save(_config('b'));
      await store.deleteAll();
      expect(await store.list(), isEmpty);
    });
  });

  group('cap and count (ZOD-DAT-006)', () {
    Future<void> fill(int n) async {
      for (var i = 0; i < n; i++) {
        await store.save(_config('s$i'));
      }
    }

    Future<void> insertBad(String id) => db
        .into(db.savedSquares)
        .insert(
          SavedSquaresCompanion.insert(
            id: id,
            name: 'bad',
            configJson: '{not json',
            createdAt: 1,
            updatedAt: 99999,
          ),
        );

    final full = throwsA(isA<SavedSquaresFullException>());

    test('the cap is 100', () => expect(maxSavedSquares, 100));

    test('count follows save, replace, delete and deleteAll', () async {
      expect(await store.count(), 0);
      await store.save(_config('a'));
      await store.save(_config('b'));
      expect(await store.count(), 2);
      await store.save(_config('a', name: 'Renamed'));
      expect(await store.count(), 2);
      await store.delete('a');
      expect(await store.count(), 1);
      await store.deleteAll();
      expect(await store.count(), 0);
    });

    test('count includes a row that list skips', () async {
      await store.save(_config('good'));
      await insertBad('bad');
      expect(await store.list(), hasLength(1));
      expect(await store.count(), 2);
    });

    test(
      '100 new squares save, the 101st is refused and nothing changes',
      () async {
        await fill(maxSavedSquares);
        expect(await store.count(), maxSavedSquares);
        await expectLater(store.save(_config('extra')), full);
        expect(await store.count(), maxSavedSquares);
        expect(await store.get('extra'), isNull);
      },
    );

    test('a refusal is not a StorageException and is not reported', () async {
      await fill(maxSavedSquares);
      Object? error;
      try {
        await store.save(_config('extra'));
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<SavedSquaresFullException>());
      expect(error, isNot(isA<StorageException>()));
      await Future<void>.delayed(Duration.zero);
      expect(reported, isEmpty);
    });

    test('at 100 an existing id can still be replaced', () async {
      await fill(maxSavedSquares);
      await store.save(_config('s7', name: 'Renamed', updated: 9000));
      expect(await store.count(), maxSavedSquares);
      expect((await store.get('s7'))!.name, 'Renamed');
    });

    test('a damaged row takes a slot but can be replaced', () async {
      await fill(maxSavedSquares - 1);
      await insertBad('bad');
      await expectLater(store.save(_config('extra')), full);
      await store.save(_config('bad', name: 'Fixed'));
      expect(await store.count(), maxSavedSquares);
      expect((await store.get('bad'))!.name, 'Fixed');
    });

    test('after a delete a new square fits again', () async {
      await fill(maxSavedSquares);
      await store.delete('s0');
      await store.save(_config('extra'));
      expect(await store.count(), maxSavedSquares);
    });

    test('two concurrent saves at 99 leave exactly 100', () async {
      await fill(maxSavedSquares - 1);
      final results = await Future.wait([
        store.save(_config('x')).then((_) => true, onError: (_) => false),
        store.save(_config('y')).then((_) => true, onError: (_) => false),
      ]);
      expect(results.where((ok) => ok), hasLength(1));
      expect(await store.count(), maxSavedSquares);
    });
  });

  group('addAll (ZOD-DAT-008)', () {
    Future<void> fill(int n) async {
      for (var i = 0; i < n; i++) {
        await store.save(_config('s$i'));
      }
    }

    Future<void> insertBad(String id) => db
        .into(db.savedSquares)
        .insert(
          SavedSquaresCompanion.insert(
            id: id,
            name: 'bad',
            configJson: '{not json',
            createdAt: 1,
            updatedAt: 99999,
          ),
        );

    test('stores every square, as one step', () async {
      await store.addAll([_config('a'), _config('b', name: 'עברית')]);
      expect(await store.count(), 2);
      expect((await store.get('b'))!.name, 'עברית');
    });

    test('an empty list does nothing', () async {
      await store.addAll(const []);
      expect(await store.count(), 0);
    });

    test('3 into 97 fits exactly; 4 into 97 stores none', () async {
      await fill(97);
      await expectLater(
        store.addAll([
          _config('x1'),
          _config('x2'),
          _config('x3'),
          _config('x4'),
        ]),
        throwsA(isA<SavedSquaresFullException>()),
      );
      expect(await store.count(), 97);
      await store.addAll([_config('y1'), _config('y2'), _config('y3')]);
      expect(await store.count(), 100);
      expect(reported, isEmpty);
    });

    test(
      'an existing id is refused, naming it, and nothing is stored',
      () async {
        await store.save(_config('keep', name: 'Old'));
        await expectLater(
          store.addAll([_config('new'), _config('keep', name: 'New')]),
          throwsA(
            isA<DuplicateSquareIdException>().having((e) => e.ids, 'ids', {
              'keep',
            }),
          ),
        );
        expect(await store.count(), 1);
        expect((await store.get('keep'))!.name, 'Old');
        expect(reported, isEmpty, reason: 'a clash is not a storage failure');
      },
    );

    test('an id repeated in the list is refused', () async {
      await expectLater(
        store.addAll([_config('r'), _config('r')]),
        throwsA(
          isA<DuplicateSquareIdException>().having((e) => e.ids, 'ids', {'r'}),
        ),
      );
      expect(await store.count(), 0);
    });

    test('the id of a row that cannot be read still clashes', () async {
      await insertBad('bad1');
      await expectLater(
        store.addAll([_config('bad1')]),
        throwsA(isA<DuplicateSquareIdException>()),
      );
      expect(await store.count(), 1);
    });

    test('a full cap wins over a clash', () async {
      await fill(100);
      await expectLater(
        store.addAll([_config('s0')]),
        throwsA(isA<SavedSquaresFullException>()),
      );
    });

    test('a failing insert stores none and reports once', () async {
      await db.customStatement(
        'CREATE TRIGGER boom BEFORE INSERT ON saved_squares '
        "WHEN NEW.id = 'z3' BEGIN SELECT RAISE(ABORT, 'injected'); END",
      );
      await expectLater(
        store.addAll([_config('z1'), _config('z2'), _config('z3')]),
        throwsA(isA<StorageException>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(await store.count(), 0);
      expect(reported, hasLength(1));
    });
  });

  group('corrupt rows', () {
    Future<void> insertBad(String id) => db
        .into(db.savedSquares)
        .insert(
          SavedSquaresCompanion.insert(
            id: id,
            name: 'bad',
            configJson: '{not json',
            createdAt: 1,
            updatedAt: 99999,
          ),
        );

    test('a corrupt config_json is skipped by list and reported', () async {
      await store.save(_config('good'));
      await insertBad('bad');
      final all = await store.list();
      expect([for (final s in all) s.id], ['good']);
      await Future<void>.delayed(Duration.zero);
      expect(reported.single.kind, StorageFailureKind.corrupt);
    });

    test('get of a corrupt row throws corrupt', () async {
      await insertBad('bad');
      await expectLater(store.get('bad'), _kind(StorageFailureKind.corrupt));
    });

    test('a corrupt id is reported once per store lifetime', () async {
      await insertBad('bad');
      await store.list();
      await store.list();
      await Future<void>.delayed(Duration.zero);
      expect(reported, hasLength(1));
    });
  });

  group('anchor offset (ZOD-DAT-009, DATA-4)', () {
    SquareConfig at(String id, OffsetDateTime anchor) => SquareConfig(
      id: id,
      name: id,
      mode: SquareMode.datetime,
      anchor: anchor,
      size: 9,
      createdAt: _utc(1),
      updatedAt: _utc(2),
    );

    Future<String> storedAnchor(String id) async {
      final row = await (db.select(
        db.savedSquares,
      )..where((t) => t.id.equals(id))).getSingle();
      return (jsonDecode(row.configJson) as Map<String, Object?>)['anchor']!
          as String;
    }

    test('the stored anchor is text with an explicit offset', () async {
      await store.save(
        at('ist', OffsetDateTime(DateTime.utc(2026, 4, 14, 22), 330)),
      );
      await store.save(at('utc', OffsetDateTime(DateTime.utc(2026, 4, 14), 0)));
      expect(await storedAnchor('ist'), endsWith('+05:30'));
      expect(await storedAnchor('ist'), startsWith('2026-04-15T03:30:00'));
      expect(await storedAnchor('utc'), endsWith('Z'));
    });

    test('the repeated hour keeps its two moments apart', () async {
      // 23:30 happens twice when the clock goes back: at +180, then at +120.
      final first = OffsetDateTime(DateTime.utc(2026, 10, 24, 20, 30), 180);
      final second = OffsetDateTime(DateTime.utc(2026, 10, 24, 21, 30), 120);
      expect(first.wallClock, second.wallClock);
      await store.save(at('first', first));
      await store.save(at('second', second));
      final a = (await store.get('first'))!.anchor!;
      final b = (await store.get('second'))!.anchor!;
      expect(a, first);
      expect(b, second);
      expect(b.instant.difference(a.instant), const Duration(hours: 1));
      expect([a.offsetMinutes, b.offsetMinutes], [180, 120]);
    });

    test('extreme and 45-minute offsets round-trip', () async {
      for (final minutes in [-1080, 1080, 345, -210]) {
        final anchor = OffsetDateTime(DateTime.utc(2026, 6, 1, 12), minutes);
        await store.save(at('o$minutes', anchor));
        final read = (await store.get('o$minutes'))!.anchor!;
        expect(read, anchor, reason: 'offset $minutes');
        expect(read.offsetMinutes, minutes);
      }
    });

    test('a stored anchor without an offset is refused, not guessed', () async {
      final map = at(
        'x',
        OffsetDateTime(DateTime.utc(2026, 4, 14, 22), 330),
      ).toJson();
      map['anchor'] = '2026-04-15T03:30:00';
      await store.save(_config('good'));
      await db
          .into(db.savedSquares)
          .insert(
            SavedSquaresCompanion.insert(
              id: 'x',
              name: 'x',
              configJson: jsonEncode(map),
              createdAt: 1,
              updatedAt: 99999,
            ),
          );
      await expectLater(store.get('x'), _kind(StorageFailureKind.corrupt));
      expect([for (final s in await store.list()) s.id], ['good']);
      await Future<void>.delayed(Duration.zero);
      expect(reported, isNotEmpty);
      expect(reported.map((e) => e.kind).toSet(), {StorageFailureKind.corrupt});
    });
  });

  group('failures', () {
    late _Failing failing;
    setUp(() async {
      await store.close();
      failing = _Failing();
      db = AppDatabase(NativeDatabase.memory().interceptWith(failing));
      store = DriftSquareStore(db, reporter: reporter);
    });

    test(
      'a full disk throws full, reports it and keeps the old rows',
      () async {
        await store.save(_config('keep', name: 'Old'));
        failing.writeCode = 13;
        await expectLater(
          store.save(_config('keep', name: 'New', updated: 7000)),
          _kind(StorageFailureKind.full),
        );
        await expectLater(
          store.save(_config('other')),
          _kind(StorageFailureKind.full),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          reported.map((e) => e.kind),
          everyElement(StorageFailureKind.full),
        );
        expect(reported, hasLength(2));
        failing.writeCode = null;
        final all = await store.list();
        expect(all, hasLength(1));
        expect(all.single.name, 'Old');
      },
    );

    test('a failing delete keeps the row', () async {
      await store.save(_config('keep'));
      failing.writeCode = 8;
      await expectLater(
        store.delete('keep'),
        _kind(StorageFailureKind.unavailable),
      );
      failing.writeCode = null;
      expect(await store.get('keep'), isNotNull);
    });

    test('blocked storage on open throws unavailable', () async {
      await store.close();
      failing.openCode = 14;
      db = AppDatabase(NativeDatabase.memory().interceptWith(failing));
      store = DriftSquareStore(db, reporter: reporter);
      await expectLater(store.list(), _kind(StorageFailureKind.unavailable));
    });
  });

  group('files', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('zod_fnd006_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a reopened file returns the saved rows', () async {
      final file = File('${dir.path}/squares.sqlite');
      final first = await openSquareStore(file);
      await first.save(_config('kept', name: 'Persisted'));
      await first.close();

      final second = await openSquareStore(file);
      addTearDown(second.close);
      final all = await second.list();
      expect(all.single.name, 'Persisted');
      // Saving again after a reopen still works (no second creation).
      await second.save(_config('more'));
      expect(await second.list(), hasLength(2));
    });

    test(
      'two concurrent saves at 99 leave exactly 100 (background isolate)',
      () async {
        final file = File('${dir.path}/cap.sqlite');
        final s = await openSquareStore(file);
        addTearDown(s.close);
        for (var i = 0; i < maxSavedSquares - 1; i++) {
          await s.save(_config('s$i'));
        }
        final results = await Future.wait([
          s.save(_config('x')).then((_) => true, onError: (_) => false),
          s.save(_config('y')).then((_) => true, onError: (_) => false),
        ]);
        expect(results.where((ok) => ok), hasLength(1));
        expect(await s.count(), maxSavedSquares);
        await expectLater(
          s.save(_config('z')),
          throwsA(isA<SavedSquaresFullException>()),
        );
      },
    );

    test('a file of garbage bytes throws StorageException corrupt', () async {
      final file = File('${dir.path}/garbage.sqlite')
        ..writeAsBytesSync(List<int>.generate(4096, (i) => (i * 37) & 0xFF));
      await expectLater(
        openSquareStore(file, reporter: reporter),
        _kind(StorageFailureKind.corrupt),
      );
      await Future<void>.delayed(Duration.zero);
      expect(reported.last.kind, StorageFailureKind.corrupt);
    });

    test('a path that cannot be opened throws unavailable', () async {
      // The directory itself is not a database file.
      await expectLater(
        openSquareStore(File(dir.path)),
        _kind(StorageFailureKind.unavailable),
      );
    });
  });
}
