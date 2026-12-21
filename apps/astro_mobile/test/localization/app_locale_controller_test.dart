// ZOD-DAT-010: the app language can be reset in place.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';

void main() {
  test('starts from the initial language', () {
    final container = ProviderContainer.test(
      overrides: [
        initialAppLocaleProvider.overrideWithValue(const Locale('he')),
      ],
    );
    expect(container.read(appLocaleProvider), const Locale('he'));
  });

  test('set changes the language in place', () {
    final container = ProviderContainer.test(
      overrides: [
        initialAppLocaleProvider.overrideWithValue(const Locale('he')),
      ],
    );
    container.read(appLocaleProvider.notifier).set(const Locale('en'));
    expect(container.read(appLocaleProvider), const Locale('en'));
  });

  test('without an override the language is null (follows the device)', () {
    final container = ProviderContainer.test();
    expect(container.read(appLocaleProvider), isNull);
  });

  testWidgets('the device locales are the binding\'s, read when asked', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final container = ProviderContainer.test();
    expect(container.read(deviceLocalesProvider), const [Locale('fr')]);
  });
}
