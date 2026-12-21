// ZOD-SET-004: main() reads the saved Square defaults before the first frame
// and hands them to feature_square, so a new Square screen state starts with
// them; a later change never alters a state that exists.
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

Future<ProviderContainer> _bootstrap(MemorySettingsStore store) async {
  final overrides = await bootstrapOverrides(
    store: store,
    deviceLocales: const [Locale('en')],
    ephemeris: FakeEphemerisDependencies().dependencies,
  );
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('saved defaults seed the real square state', () async {
    final container = await _bootstrap(
      MemorySettingsStore({
        'language': 'en',
        'squareDefaultMode': 'numbers',
        'squareDefaultSize': 13,
        'squareDefaultStepHours': 8,
      }),
    );
    final s = container.read(squareStateProvider);
    expect(s.mode, SquareMode.numbers);
    expect(s.size, 13);
    expect(s.stepHours, 8);
    expect(
      container.read(squareDefaultsProvider),
      const SquareDefaults(mode: SquareMode.numbers, size: 13, stepHours: 8),
    );
  });

  test('nothing saved is the factory state and writes no default', () async {
    final store = MemorySettingsStore({'language': 'en'});
    final container = await _bootstrap(store);
    final s = container.read(squareStateProvider);
    expect(s.mode, SquareMode.dates);
    expect(s.size, 17);
    expect(s.stepHours, 4);
    expect(store.values.keys, ['language']);
  });

  test('a change reaches new states only, and is saved', () async {
    final store = MemorySettingsStore({'language': 'en'});
    final container = await _bootstrap(store);
    final existing = container.read(squareStateProvider);

    container.read(squareDefaultsSettingProvider.notifier)
      ..setMode(SquareMode.datetime)
      ..setSize(9)
      ..setStepHours(6);
    await _flush();

    expect(container.read(squareDefaultsProvider).stepHours, 6);
    expect(container.read(squareStateProvider), same(existing));
    expect(store.values['squareDefaultMode'], 'datetime');
    expect(store.values['squareDefaultSize'], 9);
    expect(store.values['squareDefaultStepHours'], 6);

    // A new state (a new session) starts with the new defaults.
    container.invalidate(squareStateProvider);
    final fresh = container.read(squareStateProvider);
    expect(fresh.mode, SquareMode.datetime);
    expect(fresh.size, 9);
    expect(fresh.stepHours, 6);
  });
}
