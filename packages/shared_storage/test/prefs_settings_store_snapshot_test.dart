import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_storage/src/prefs_settings_store.dart';
import 'package:shared_storage/src/settings_store.dart';
import 'package:shared_storage/src/storage_exception.dart';

/// A backing store whose writes fail from the [failFrom]th write on (1-based),
/// for [failCount] writes (`null`: for ever). Counts every write.
base class _Flaky extends InMemorySharedPreferencesAsync {
  _Flaky.withData(super.data) : super.withData();

  int? failFrom;
  int? failCount;
  int writes = 0;

  void _tick() {
    writes++;
    final from = failFrom;
    if (from == null || writes < from) return;
    final count = failCount;
    if (count != null && writes >= from + count) return;
    throw PlatformException(code: 'disk', message: 'no space');
  }

  @override
  Future<bool> setString(String k, String v, SharedPreferencesOptions o) async {
    _tick();
    return super.setString(k, v, o);
  }

  @override
  Future<bool> setInt(String k, int v, SharedPreferencesOptions o) async {
    _tick();
    return super.setInt(k, v, o);
  }

  @override
  Future<bool> setBool(String k, bool v, SharedPreferencesOptions o) async {
    _tick();
    return super.setBool(k, v, o);
  }

  @override
  Future<bool> setDouble(String k, double v, SharedPreferencesOptions o) async {
    _tick();
    return super.setDouble(k, v, o);
  }

  @override
  Future<bool> setStringList(
    String k,
    List<String> v,
    SharedPreferencesOptions o,
  ) async {
    _tick();
    return super.setStringList(k, v, o);
  }
}

PrefsSettingsStore _store(SharedPreferencesAsyncPlatform backing) {
  SharedPreferencesAsyncPlatform.instance = backing;
  return PrefsSettingsStore(SharedPreferencesAsync());
}

const _all = <String, Object>{
  'b': true,
  'i': 7,
  'd': 2.5,
  's': 'שלום',
  'l': ['a', 'b'],
};

void main() {
  group('readAll', () {
    test('is empty when nothing is stored', () async {
      final store = _store(InMemorySharedPreferencesAsync.empty());
      expect(await store.readAll(), isEmpty);
    });

    test('returns every key with its type', () async {
      final store = _store(InMemorySharedPreferencesAsync.empty());
      await store.write(const SettingsKey<bool>('b'), true);
      await store.write(const SettingsKey<int>('i'), 7);
      await store.write(const SettingsKey<double>('d'), 2.5);
      await store.write(const SettingsKey<String>('s'), 'שלום');
      await store.write(const SettingsKey<List<String>>('l'), ['a', 'b']);
      expect(await store.readAll(), _all);
    });
  });

  group('replaceAll', () {
    test('writes the new values and removes the old keys', () async {
      final store = _store(
        InMemorySharedPreferencesAsync.withData({'old': 'x', 'i': 1}),
      );
      await store.replaceAll(_all);
      expect(await store.readAll(), _all);
    });

    test('an empty map leaves nothing', () async {
      final store = _store(InMemorySharedPreferencesAsync.withData({'k': 1}));
      await store.replaceAll(const {});
      expect(await store.readAll(), isEmpty);
    });

    test('an unsupported value or empty key touches nothing', () async {
      final store = _store(InMemorySharedPreferencesAsync.withData({'k': 1}));
      await expectLater(
        store.replaceAll({'k': 2, 'bad': Object()}),
        throwsArgumentError,
      );
      await expectLater(store.replaceAll({'': 1}), throwsArgumentError);
      await expectLater(
        store.replaceAll({
          'k': <Object>[1],
        }),
        throwsArgumentError,
      );
      expect(await store.readAll(), {'k': 1});
    });

    test('a failing write restores the previous snapshot', () async {
      final backing = _Flaky.withData({'old': 'x', 'i': 1});
      final store = _store(backing);
      backing
        ..failFrom = 3
        ..failCount = 1;
      await expectLater(
        store.replaceAll(_all),
        throwsA(isA<StorageException>()),
      );
      expect(await store.readAll(), {'old': 'x', 'i': 1});
    });

    test('when the restore fails too it throws a StorageException', () async {
      final backing = _Flaky.withData({'old': 'x'});
      final store = _store(backing);
      backing.failFrom = 2;
      await expectLater(
        store.replaceAll(_all),
        throwsA(isA<StorageException>()),
      );
      // Whatever is on disk is what readAll says; it never throws a bug.
      expect(await store.readAll(), isA<Map<String, Object>>());
    });
  });
}
