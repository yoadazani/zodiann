import 'dart:async';

import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/backup_gateways.dart';
import 'package:astro_mobile/src/backup/import_backup.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/saved/save_current_square.dart';
import 'package:astro_mobile/src/saved/saved_squares_provider.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart' show SquareDefaults;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';
import '../saved/fake_square_store.dart';

final _down = StorageException(StorageFailureKind.unavailable, 'down');

class _Rig {
  _Rig({
    Map<String, Object>? settings,
    List<SquareConfig>? squares,
    this.pickText,
  }) : settings = MemorySettingsStore(
         settings ?? {'theme': 'dark', 'language': 'en'},
       ),
       squares = FakeSquareStore(squares ?? []) {
    container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(this.settings),
        squareStoreProvider.overrideWithValue(this.squares),
        deviceLocalesProvider.overrideWithValue(const [Locale('en')]),
        initialAppLocaleProvider.overrideWithValue(const Locale('en')),
        initialThemeModeProvider.overrideWithValue(ThemeMode.dark),
        squareIdGeneratorProvider.overrideWithValue(() => 'fresh${++_ids}'),
        pickBackupProvider.overrideWithValue(() async => pickText),
      ],
    );
    container
        .read(storageFailureReporterProvider)
        .failures
        .listen(reported.add);
  }

  final MemorySettingsStore settings;
  final FakeSquareStore squares;
  String? pickText;
  late final ProviderContainer container;
  final List<StorageException> reported = [];
  int _ids = 0;

  ImportSession session() => container.read(importBackupProvider)();
  ThemeMode get theme => container.read(themeModeProvider);
  SquareDefaults get defaults => container.read(squareDefaultsSettingProvider);
  Locale? get locale => container.read(appLocaleProvider);
  void dispose() => container.dispose();
}

String _backup({
  Map<String, Object> settings = const {},
  List<SquareConfig> squares = const [],
}) => BackupFile(
  exportedAt: DateTime.utc(2026),
  settings: settings,
  squares: squares,
).encode();

/// Runs [body] and returns the bugs it reported to the zone (a bug is reported,
/// not thrown, when the user must still be told what did happen).
Future<List<Object>> _bugsReportedBy(Future<void> Function() body) async {
  final bugs = <Object>[];
  await runZonedGuarded(body, (error, _) => bugs.add(error));
  return bugs;
}

void main() {
  late _Rig rig;
  tearDown(() => rig.dispose());

  test(
    'a round trip into an empty app reproduces settings and squares',
    () async {
      final a = fakeSquare('Alpha');
      final b = fakeSquare('עברית', day: 2);
      rig = _Rig(
        settings: {'theme': 'light'},
        squares: [],
        pickText: _backup(
          settings: {
            'theme': 'dark',
            'language': 'he',
            'squareDefaultSize': 13,
          },
          squares: [a, b],
        ),
      );
      final session = rig.session();
      final preview = await session.pick();
      expect(preview!.squaresToAdd, 2);
      expect(preview.stored, 0);
      expect(preview.settingCount, 3);
      expect(await session.apply(), ImportResult.done);
      expect(rig.squares.squares, containsAll([a, b]));
      expect(rig.settings.values, {
        'theme': 'dark',
        'language': 'he',
        'squareDefaultSize': 13,
      });
      expect(rig.theme, ThemeMode.dark);
      expect(rig.locale, const Locale('he'));
      expect(rig.defaults.size, 13);
    },
  );

  test(
    'settings the file lacks are removed, and nothing is written twice',
    () async {
      rig = _Rig(
        settings: {'theme': 'light', 'stale': 'x'},
        pickText: _backup(settings: {'language': 'he'}),
      );
      final session = rig.session();
      await session.pick();
      await session.apply();
      expect(rig.settings.values, {'language': 'he'});
      expect(
        rig.theme,
        ThemeMode.system,
        reason: 'no theme saved: follow the system',
      );
      expect(
        rig.settings.writes,
        0,
        reason: 'the notifiers only follow the disk',
      );
    },
  );

  test('the same squares are added as copies, never overwritten', () async {
    final a = fakeSquare('Alpha');
    final b = fakeSquare('Beta', day: 2);
    rig = _Rig(
      squares: [a],
      pickText: _backup(squares: [a, b]),
    );
    final session = rig.session();
    await session.pick();
    expect(await session.apply(), ImportResult.done);
    final ids = rig.squares.squares.map((s) => s.id).toList();
    expect(ids, hasLength(3));
    expect(ids.toSet(), hasLength(3));
    expect(
      rig.squares.squares.contains(a),
      isTrue,
      reason: 'the old row is untouched',
    );
    final copy = rig.squares.squares.firstWhere((s) => s.id == 'fresh1');
    expect(copy.name, 'Alpha');
    expect(copy.highlights, a.highlights);
    expect(copy.createdAt, a.createdAt);
    expect(rig.squares.squares.any((s) => s.id == b.id), isTrue);
  });

  test(
    'an id repeated inside the file gets a fresh id for the repeat',
    () async {
      final a = fakeSquare('Alpha');
      rig = _Rig(pickText: _backup(squares: [a, a]));
      final session = rig.session();
      await session.pick();
      expect(await session.apply(), ImportResult.done);
      expect(rig.squares.squares.map((s) => s.id).toSet(), hasLength(2));
    },
  );

  test(
    'an id that clashes with a row that cannot be read gets a fresh id',
    () async {
      final a = fakeSquare('Alpha');
      rig = _Rig(pickText: _backup(squares: [a]));
      rig.squares
        ..unreadable = 1
        ..unreadableIds.add(a.id);
      final session = rig.session();
      await session.pick();
      expect(await session.apply(), ImportResult.done);
      expect(rig.squares.squares.single.id, 'fresh1');
      expect(rig.squares.squares.single.highlights, a.highlights);
    },
  );

  test('a retry that finds the store full gives full', () async {
    final a = fakeSquare('Alpha');
    rig = _Rig(
      pickText: _backup(settings: {'language': 'he'}, squares: [a]),
    );
    rig.squares
      ..addAllErrorOnce = const DuplicateSquareIdException({'x'})
      ..addAllError = const SavedSquaresFullException();
    final session = rig.session();
    await session.pick();
    expect(await session.apply(), ImportResult.full);
    expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
  });

  test('a retry that clashes again gives failed and writes nothing', () async {
    final a = fakeSquare('Alpha');
    rig = _Rig(
      pickText: _backup(settings: {'language': 'he'}, squares: [a]),
    );
    rig.squares.addAllError = const DuplicateSquareIdException({'x'});
    final session = rig.session();
    await session.pick();
    expect(await session.apply(), ImportResult.failed);
    expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
  });

  group('the cap', () {
    test('99 stored and 2 in the file is refused whole', () async {
      final existing = [for (var i = 0; i < 99; i++) fakeSquare('s$i')];
      rig = _Rig(
        squares: existing,
        pickText: _backup(
          settings: {'language': 'he'},
          squares: [fakeSquare('x1'), fakeSquare('x2')],
        ),
      );
      await expectLater(
        rig.session().pick(),
        throwsA(
          isA<BackupTooManySquaresException>()
              .having((e) => e.stored, 'stored', 99)
              .having((e) => e.inFile, 'inFile', 2),
        ),
      );
      expect(rig.squares.squares, hasLength(99));
      expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
      expect(rig.theme, ThemeMode.dark);
    });

    test('unreadable rows count toward the cap', () async {
      rig = _Rig(
        squares: [for (var i = 0; i < 98; i++) fakeSquare('s$i')],
        pickText: _backup(squares: [fakeSquare('x1'), fakeSquare('x2')]),
      );
      rig.squares.unreadable = 1;
      await expectLater(
        rig.session().pick(),
        throwsA(isA<BackupTooManySquaresException>()),
      );
    });

    test(
      'more than 100 in the file is refused even into an empty store',
      () async {
        rig = _Rig(
          pickText: _backup(
            squares: [for (var i = 0; i < 101; i++) fakeSquare('s$i')],
          ),
        );
        await expectLater(
          rig.session().pick(),
          throwsA(
            isA<BackupFormatException>().having(
              (e) => e.problem,
              'problem',
              BackupProblem.tooManySquares,
            ),
          ),
        );
      },
    );

    test('a square saved between pick and apply gives full', () async {
      rig = _Rig(
        squares: [for (var i = 0; i < 98; i++) fakeSquare('s$i')],
        pickText: _backup(
          settings: {'language': 'he'},
          squares: [fakeSquare('x1'), fakeSquare('x2')],
        ),
      );
      final session = rig.session();
      await session.pick();
      rig.squares.squares.add(fakeSquare('late'));
      expect(await session.apply(), ImportResult.full);
      expect(rig.squares.squares, hasLength(99));
      expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
      expect(rig.locale, const Locale('en'));
    });
  });

  group('rejections', () {
    test(
      'a file with a wrongly typed owned setting is refused at pick',
      () async {
        rig = _Rig(
          pickText: '{"format":"zodiann-backup","version":1,"settings":{"theme":5},"squares":[]}',
        );
        await expectLater(
          rig.session().pick(),
          throwsA(isA<BackupFormatException>()),
        );
        expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
      },
    );

    test('a cancelled picker returns null and touches nothing', () async {
      rig = _Rig(pickText: null);
      expect(await rig.session().pick(), isNull);
      expect(rig.settings.replaces, 0);
      expect(rig.squares.added, isEmpty);
    });

    test('apply before pick is a bug', () async {
      rig = _Rig();
      expect(rig.session().apply(), throwsStateError);
    });
  });

  group('failures', () {
    test(
      'a storage failure adding the squares gives failed and changes nothing',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'language': 'he'},
            squares: [fakeSquare('a')],
          ),
        );
        rig.squares.addAllError = _down;
        final session = rig.session();
        await session.pick();
        expect(await session.apply(), ImportResult.failed);
        await Future<void>.delayed(Duration.zero);
        expect(rig.reported, hasLength(1));
        expect(rig.settings.values, {'theme': 'dark', 'language': 'en'});
        expect(rig.locale, const Locale('en'));
      },
    );

    test(
      'settings failing after the squares were added is reported honestly',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'theme': 'light'},
            squares: [fakeSquare('a')],
          ),
        );
        rig.settings.replaceError = _down;
        final session = rig.session();
        await session.pick();
        expect(await session.apply(), ImportResult.squaresAddedSettingsFailed);
        await Future<void>.delayed(Duration.zero);
        expect(rig.reported, hasLength(1));
        expect(rig.squares.squares, hasLength(1));
        expect(
          rig.theme,
          ThemeMode.dark,
          reason: 'the screen follows the disk',
        );
      },
    );

    test('settings failing with no squares to add gives failed', () async {
      rig = _Rig(pickText: _backup(settings: {'theme': 'light'}));
      rig.settings.replaceError = _down;
      final session = rig.session();
      await session.pick();
      expect(await session.apply(), ImportResult.failed);
    });

    test('a bug is rethrown and the queue is released', () async {
      rig = _Rig(pickText: _backup(squares: [fakeSquare('a')]));
      rig.squares.addAllError = StateError('bug');
      final session = rig.session();
      await session.pick();
      await expectLater(session.apply(), throwsStateError);
      // The queue is free again: a hold now works.
      await rig.container.read(settingsWriteQueueProvider).hold();
    });
  });

  group('a failed settings replace (M1)', () {
    Future<ImportSession> start(Map<String, Object> disk) async {
      rig = _Rig(
        settings: disk,
        pickText: _backup(
          settings: {'theme': 'light', 'language': 'he'},
          squares: [fakeSquare('a')],
        ),
      );
      rig.settings
        ..replaceError = _down
        ..replaceGate = Completer<void>();
      final session = rig.session();
      await session.pick();
      return session;
    }

    test(
      'a setting changed meanwhile stays on screen and reaches disk',
      () async {
        final session = await start({'theme': 'dark', 'language': 'en'});
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);
        rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
        rig.settings.replaceGate!.complete();
        expect(await done, ImportResult.squaresAddedSettingsFailed);
        final queue = rig.container.read(settingsWriteQueueProvider);
        await queue.idle();
        expect(rig.settings.values['theme'], 'light');
        expect(
          rig.theme,
          ThemeMode.light,
          reason: 'the tap is not overwritten',
        );
        expect(rig.locale, const Locale('en'));
        // Released exactly once: the queue is free for the next operation.
        await queue.hold();
        queue.release(discard: false);
      },
    );

    test(
      'the same when the old settings could not be restored either',
      () async {
        final session = await start({'theme': 'dark', 'language': 'en'});
        rig.settings.replacePartial = {'language': 'he'};
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);
        rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
        rig.settings.replaceGate!.complete();
        expect(await done, ImportResult.squaresAddedSettingsFailed);
        await rig.container.read(settingsWriteQueueProvider).idle();
        expect(rig.settings.values, {'theme': 'light', 'language': 'he'});
        expect(rig.theme, ThemeMode.light);
        expect(
          rig.locale,
          const Locale('he'),
          reason: 'the screen follows the disk',
        );
      },
    );

    test(
      'a tap while the screen is refreshed cannot split screen and disk',
      () async {
        final session = await start({'theme': 'dark', 'language': 'en'});
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);
        rig.settings.readGate = Completer<void>();
        rig.settings.replaceGate!.complete();
        await Future<void>.delayed(Duration.zero);
        // The import is now reading the settings back to show them.
        rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
        rig.settings.readGate!.complete();
        expect(await done, ImportResult.squaresAddedSettingsFailed);
        await rig.container.read(settingsWriteQueueProvider).idle();
        expect(
          rig.theme.name,
          rig.settings.values['theme'],
          reason: 'one truth',
        );
      },
    );

    test(
      'a held write that fails to save leaves the screen on the disk',
      () async {
        final session = await start({'theme': 'dark', 'language': 'en'});
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);
        rig.settings.writeError = _down;
        rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
        rig.settings.replaceGate!.complete();
        expect(await done, ImportResult.squaresAddedSettingsFailed);
        await rig.container.read(settingsWriteQueueProvider).idle();
        expect(rig.settings.values['theme'], 'dark');
        expect(rig.theme, ThemeMode.dark);
      },
    );
  });

  group('a bug after the squares were added (M3)', () {
    Future<void> watchSaved() async {
      final keep = rig.container.listen(savedSquaresProvider, (_, _) {});
      addTearDown(keep.close);
      expect(await rig.container.read(savedSquaresProvider.future), isEmpty);
    }

    Future<List<String>> savedIds() async => [
      for (final s in await rig.container.read(savedSquaresProvider.future))
        s.id,
    ];

    test(
      'a bug replacing the settings still says the squares were added',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'theme': 'light'},
            squares: [fakeSquare('a')],
          ),
        );
        rig.settings.replaceError = StateError('bug');
        await watchSaved();
        final session = rig.session();
        await session.pick();
        late ImportResult result;
        final bugs = await _bugsReportedBy(
          () async => result = await session.apply(),
        );
        expect(result, ImportResult.squaresAddedSettingsFailed);
        expect(bugs.single, isA<StateError>(), reason: 'the bug is not lost');
        expect(await savedIds(), [
          'a',
        ], reason: 'the list shows what was added');
        expect(rig.theme, ThemeMode.dark);
        await rig.container.read(settingsWriteQueueProvider).hold();
      },
    );

    test(
      'a bug replacing the settings with no squares is still rethrown',
      () async {
        rig = _Rig(pickText: _backup(settings: {'theme': 'light'}));
        rig.settings.replaceError = StateError('bug');
        final session = rig.session();
        await session.pick();
        await expectLater(session.apply(), throwsStateError);
        await rig.container.read(settingsWriteQueueProvider).hold();
      },
    );

    test(
      'a bug after the squares were stored still refreshes the list',
      () async {
        rig = _Rig(pickText: _backup(squares: [fakeSquare('a')]));
        rig.squares.addAllErrorAfterStoring = StateError('bug');
        await watchSaved();
        final session = rig.session();
        await session.pick();
        await expectLater(session.apply(), throwsStateError);
        expect(await savedIds(), ['a']);
        await rig.container.read(settingsWriteQueueProvider).hold();
      },
    );

    test(
      'a bug showing the new settings keeps screen and disk together',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'theme': 'dark'},
            squares: [fakeSquare('a')],
          ),
        );
        rig.settings.replaceGate = Completer<void>();
        final session = rig.session();
        await session.pick();
        late ImportResult result;
        final bugs = await _bugsReportedBy(() async {
          final done = session.apply();
          await Future<void>.delayed(Duration.zero);
          rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
          rig.settings.readError = StateError('show');
          rig.settings.replaceGate!.complete();
          result = await done;
        });
        expect(result, ImportResult.done);
        expect(bugs, hasLength(1));
        await rig.container.read(settingsWriteQueueProvider).idle();
        // The screen was never refreshed, so it still shows the tap: the disk
        // must hold it too.
        expect(rig.theme, ThemeMode.light);
        expect(rig.settings.values['theme'], 'light');
      },
    );

    test('a bug showing the new settings does not hide the result', () async {
      rig = _Rig(
        pickText: _backup(
          settings: {'theme': 'light'},
          squares: [fakeSquare('a')],
        ),
      );
      await watchSaved();
      final session = rig.session();
      await session.pick();
      // Armed after the import has read the saved screen state it keeps
      // (ZOD-DAT-007) and before the settings are shown again.
      rig.settings.replaceGate = Completer<void>();
      late ImportResult result;
      final bugs = await _bugsReportedBy(() async {
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);
        rig.settings.readError = StateError('show');
        rig.settings.replaceGate!.complete();
        result = await done;
      });
      expect(result, ImportResult.done, reason: 'the settings were replaced');
      expect(bugs.single, isA<StateError>());
      expect(rig.settings.values['theme'], 'light');
      expect(await savedIds(), ['a']);
    });
  });

  group('the write queue', () {
    test('a setting changed during a successful import is discarded', () async {
      rig = _Rig(
        pickText: _backup(settings: {'theme': 'light', 'language': 'en'}),
      );
      rig.settings.replaceGate = Completer<void>();
      final session = rig.session();
      await session.pick();
      final done = session.apply();
      await Future<void>.delayed(Duration.zero);
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.system);
      rig.settings.replaceGate!.complete();
      expect(await done, ImportResult.done);
      await rig.container.read(settingsWriteQueueProvider).idle();
      expect(rig.settings.values['theme'], 'light');
      expect(
        rig.settings.writes,
        0,
        reason: 'the held write was dropped, not run',
      );
    });

    test('a setting changed during a failed import still lands', () async {
      rig = _Rig(
        pickText: _backup(
          settings: {'language': 'he'},
          squares: [fakeSquare('a')],
        ),
      );
      rig.squares.addAllError = _down;
      rig.squares.addAllGate = Completer<void>();
      final session = rig.session();
      await session.pick();
      final done = session.apply();
      await Future<void>.delayed(Duration.zero);
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
      rig.squares.addAllGate!.complete();
      expect(await done, ImportResult.failed);
      await rig.container.read(settingsWriteQueueProvider).idle();
      expect(rig.settings.values['theme'], 'light');
    });

    test(
      'an import started while the queue is held fails without writing',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'language': 'he'},
            squares: [fakeSquare('a')],
          ),
        );
        final queue = rig.container.read(settingsWriteQueueProvider);
        await queue.hold();
        final session = rig.session();
        await session.pick();
        expect(await session.apply(), ImportResult.failed);
        expect(rig.squares.added, isEmpty);
        expect(rig.settings.replaces, 0);
        queue.release(discard: false);
      },
    );

    test(
      'a wipe started during an import is busy and the import finishes',
      () async {
        rig = _Rig(
          pickText: _backup(
            settings: {'theme': 'light'},
            squares: [fakeSquare('a')],
          ),
        );
        rig.settings.replaceGate = Completer<void>();
        final session = rig.session();
        await session.pick();
        final done = session.apply();
        await Future<void>.delayed(Duration.zero);

        final wipe = rig.container.read(deleteAllDataProvider);
        expect(await wipe(), DeleteAllResult.busy);
        expect(rig.squares.deleteAllCalls, 0);
        expect(rig.settings.clears, 0);

        rig.settings.replaceGate!.complete();
        expect(await done, ImportResult.done);
        expect(rig.squares.squares.map((s) => s.id), ['a']);
        expect(rig.settings.values['theme'], 'light');

        expect(await wipe(), DeleteAllResult.done);
        expect(rig.squares.squares, isEmpty);
      },
    );

    test('a second apply joins the running one', () async {
      rig = _Rig(pickText: _backup(squares: [fakeSquare('a')]));
      rig.squares.addAllGate = Completer<void>();
      final session = rig.session();
      await session.pick();
      final first = session.apply();
      final second = session.apply();
      rig.squares.addAllGate!.complete();
      expect(await first, ImportResult.done);
      expect(await second, ImportResult.done);
      expect(rig.squares.added, hasLength(1));
    });
  });
}
