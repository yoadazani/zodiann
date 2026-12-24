// ZOD-ABT-007: the real startup registers the bundled fonts' OFL texts with
// the licence registry (ZOD-FND-007 note). Its own file: the registry is
// process-wide and the registration idempotent, so any earlier registration in
// the same isolate would hide a missing call in startZodiann.
import 'package:astro_mobile/main.dart' as app;
import 'package:astro_mobile/src/about/about_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../di/support/fake_ephemeris_dependencies.dart';

void main() {
  testWidgets('startZodiann registers the five font licences', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.runAsync(
      () =>
          app.startZodiann(ephemeris: FakeEphemerisDependencies().dependencies),
    );
    await tester.pump();

    final names = await tester.runAsync(
      () => LicenseRegistry.licenses
          .where((e) => e.packages.any(kBundledFontFamilies.contains))
          .expand((e) => e.packages)
          .toSet()
          .then((s) => s),
    );
    expect(names, kBundledFontFamilies.toSet());
  });
}
