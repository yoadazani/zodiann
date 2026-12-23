// ZOD-DAT-007: the saved screen state and "Delete all data" and backups (D2,
// D4): a wipe or an import never brings the old record back, and a backup
// never carries or overwrites it.
import 'dart:io';

import 'package:astro_mobile/src/backup/backup_directory.dart';
import 'package:astro_mobile/src/backup/backup_file.dart';
import 'package:astro_mobile/src/backup/backup_gateways.dart';
import 'package:astro_mobile/src/backup/export_backup.dart';
import 'package:astro_mobile/src/backup/import_backup.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show Locale;

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

final _moment = DateTime.utc(2024, 3, 9, 14, 30);

String _wheelRecord() => encodeWheel(
  WheelState(moment: _moment, dragMode: WheelDragMode.changeDate),
);

String _squareRecord() => encodeSquare(
  SquareState(
    anchor: OffsetDateTime(DateTime.utc(2025, 3, 2, 4, 30), 330),
    mode: SquareMode.datetime,
    size: 21,
  ),
);

Map<String, Object> _saved() => {
  'theme': 'dark',
  lastScreenKey.name: 'settings',
  lastWheelStateKey.name: _wheelRecord(),
  lastSquareStateKey.name: _squareRecord(),
};

/// The app's startup bindings over [store], without building any screen state.
Future<ProviderContainer> _start(
  MemorySettingsStore store, {
  String? pick,
  Directory? directory,
  Future<void> Function(File)? share,
}) async {
  final overrides = await bootstrapOverrides(
    store: store,
    deviceLocales: const [Locale('en')],
    ephemeris: FakeEphemerisDependencies().dependencies,
    resolveDeviceZoneName: () async => null,
  );
  final container = ProviderContainer(
    overrides: [
      ...overrides,
      pickBackupProvider.overrideWithValue(() async => pick),
      if (directory != null)
        backupDirectoryProvider.overrideWithValue(() async => directory),
      if (share != null) shareBackupProvider.overrideWithValue(share),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Delete all data', () {
    test(
      'clears the three keys and the screens return to first launch',
      () async {
        final store = MemorySettingsStore(_saved());
        final c = await _start(store);
        // The wheel was built (the restore was taken), the square was not.
        expect(c.read(wheelStateProvider).moment, _moment);
        await c.read(deleteAllDataProvider)();
        expect(
          store.values.keys.toSet().intersection(lastStateKeyNames),
          isEmpty,
        );
        expect(c.read(wheelStateProvider).moment.isAfter(_moment), isTrue);
        expect(c.read(squareStateProvider).size, 17);
      },
    );

    test(
      'started with the screens never built, a first visit is fresh',
      () async {
        final store = MemorySettingsStore(_saved());
        final c = await _start(store);
        await c.read(deleteAllDataProvider)();
        expect(c.read(wheelStateProvider).moment.isAfter(_moment), isTrue);
        expect(c.read(wheelStateProvider).dragMode, WheelDragMode.rotateWheel);
        expect(c.read(squareStateProvider).size, 17);
        expect(c.read(squareStateProvider).mode, isNot(SquareMode.datetime));
      },
    );
  });

  group('backup', () {
    test('export leaves the three keys out', () async {
      final store = MemorySettingsStore(_saved());
      final temp = Directory.systemTemp.createTempSync('zod_dat7_');
      addTearDown(() => temp.deleteSync(recursive: true));
      String? text;
      final c = await _start(
        store,
        directory: Directory('${temp.path}/zodiann-backup'),
        share: (file) async => text = file.readAsStringSync(),
      );
      await c.read(exportBackupProvider)();
      final file = BackupFile.decode(text!);
      expect(file.settings.keys, contains('theme'));
      expect(
        file.settings.keys.toSet().intersection(lastStateKeyNames),
        isEmpty,
      );
    });

    test(
      'import keeps the three keys on disk and ignores the file\'s',
      () async {
        final store = MemorySettingsStore(_saved());
        final file = BackupFile(
          exportedAt: DateTime.utc(2026),
          settings: {
            'theme': 'light',
            lastScreenKey.name: 'about',
            lastWheelStateKey.name: 'other',
            lastSquareStateKey.name: 'other',
          },
          squares: const [],
        ).encode();
        final c = await _start(store, pick: file);
        final session = c.read(importBackupProvider)();
        final preview = (await session.pick())!;
        expect(
          preview.settingCount,
          1,
          reason: 'the three keys are not counted',
        );
        expect(await session.apply(), ImportResult.done);
        expect(store.values['theme'], 'light');
        expect(store.values[lastScreenKey.name], 'settings');
        // The import resets the screens, so their saved state goes with it;
        // the last screen stays.
        expect(store.values.containsKey(lastWheelStateKey.name), isFalse);
        expect(store.values.containsKey(lastSquareStateKey.name), isFalse);
      },
    );

    test('a file carrying the three keys writes none of them when none is '
        'saved', () async {
      final store = MemorySettingsStore({'theme': 'dark'});
      final file = BackupFile(
        exportedAt: DateTime.utc(2026),
        settings: {
          'theme': 'light',
          lastScreenKey.name: 'about',
          lastWheelStateKey.name: _wheelRecord(),
          lastSquareStateKey.name: _squareRecord(),
        },
        squares: const [],
      ).encode();
      final c = await _start(store, pick: file);
      final session = c.read(importBackupProvider)();
      await session.pick();
      await session.apply();
      expect(store.values['theme'], 'light');
      expect(
        store.values.keys.toSet().intersection(lastStateKeyNames),
        isEmpty,
      );
    });

    test('an import that replaced the settings does not bring the startup '
        'record back', () async {
      final store = MemorySettingsStore(_saved());
      final file = BackupFile(
        exportedAt: DateTime.utc(2026),
        settings: {'theme': 'light'},
        squares: const [],
      ).encode();
      final c = await _start(store, pick: file);
      final session = c.read(importBackupProvider)();
      await session.pick();
      await session.apply();
      expect(c.read(wheelStateProvider).moment.isAfter(_moment), isTrue);
      expect(c.read(squareStateProvider).size, 17);
    });

    test(
      'a wrong-typed local value is not copied; the import still works',
      () async {
        final store = MemorySettingsStore({..._saved(), lastScreenKey.name: 7});
        final file = BackupFile(
          exportedAt: DateTime.utc(2026),
          settings: {'theme': 'light'},
          squares: const [],
        ).encode();
        final c = await _start(store, pick: file);
        final session = c.read(importBackupProvider)();
        await session.pick();
        expect(await session.apply(), ImportResult.done);
        expect(store.values['theme'], 'light');
        expect(store.values.containsKey(lastScreenKey.name), isFalse);
      },
    );
  });
}
