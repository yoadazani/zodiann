// ZOD-SET-002 Task 2: the English date order is saved under `dateOrder`,
// loaded at startup and written through the settings store (L-12).
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/support/memory_settings_store.dart';

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ProviderContainer _container({SettingsStore? store, DateOrder? initial}) {
  final c = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      if (initial != null) initialDateOrderProvider.overrideWithValue(initial),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test failure');

void main() {
  group('names', () {
    test('the saved names are dmy and mdy and round-trip', () {
      expect(dateOrderName(DateOrder.dayMonthYear), 'dmy');
      expect(dateOrderName(DateOrder.monthDayYear), 'mdy');
      for (final o in DateOrder.values) {
        expect(dateOrderFromName(dateOrderName(o)), o);
      }
    });

    test('anything else is day/month/year', () {
      for (final bad in [null, '', 'DMY', 'ymd', ' mdy']) {
        expect(dateOrderFromName(bad), DateOrder.dayMonthYear, reason: '$bad');
      }
    });
  });

  group('loadDateOrder', () {
    test('an empty store is day/month/year and writes nothing', () async {
      final store = MemorySettingsStore();
      expect(await loadDateOrder(store), DateOrder.dayMonthYear);
      expect(store.writes, 0);
    });

    test('a saved mdy loads', () async {
      final store = MemorySettingsStore({'dateOrder': 'mdy'});
      expect(await loadDateOrder(store), DateOrder.monthDayYear);
    });

    test(
      'an unknown or wrong-typed value is day/month/year, no write',
      () async {
        for (final bad in <Object>['zzz', 3]) {
          final store = MemorySettingsStore({'dateOrder': bad});
          expect(await loadDateOrder(store), DateOrder.dayMonthYear);
          expect(store.writes, 0);
        }
      },
    );

    test('an unreadable store is day/month/year', () async {
      final store = MemorySettingsStore()
        ..readError = _failure(StorageFailureKind.unavailable);
      expect(await loadDateOrder(store), DateOrder.dayMonthYear);
    });
  });

  group('DateOrderController', () {
    test('set shows the order and writes only that key', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
      expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
      await _flush();
      expect(store.values, {'dateOrder': 'mdy'});
    });

    test('setting the current order writes nothing', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(dateOrderProvider.notifier).set(DateOrder.dayMonthYear);
      await _flush();
      expect(store.writes, 0);
    });

    test('a failed write keeps the new order for the session', () async {
      final store = MemorySettingsStore()
        ..writeError = _failure(StorageFailureKind.full);
      final c = _container(store: store);
      c.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
      await _flush();
      expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
    });

    test('consecutive writes land in order', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      c.read(dateOrderProvider.notifier)
        ..set(DateOrder.monthDayYear)
        ..set(DateOrder.dayMonthYear)
        ..set(DateOrder.monthDayYear);
      await _flush();
      expect(store.values['dateOrder'], 'mdy');
    });

    test('replaceWith and reset write nothing', () async {
      final store = MemorySettingsStore();
      final c = _container(store: store);
      final n = c.read(dateOrderProvider.notifier);
      n.replaceWith(DateOrder.monthDayYear);
      expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
      n.reset();
      expect(c.read(dateOrderProvider), DateOrder.dayMonthYear);
      await _flush();
      expect(store.writes, 0);
    });

    test('starts as the initial value', () {
      final c = _container(initial: DateOrder.monthDayYear);
      expect(c.read(dateOrderProvider), DateOrder.monthDayYear);
    });
  });
}
