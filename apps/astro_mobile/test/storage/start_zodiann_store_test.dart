// ZOD-DAT-002: startZodiann opens the saved-squares store through its opener,
// binds it, and hands the opener the reporter the storage banner listens to.
import 'package:astro_mobile/main.dart' as app;
import 'package:astro_mobile/src/navigation/app_shell.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_storage/shared_storage.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../saved/fake_square_store.dart';

Future<ProviderContainer> _start(
  WidgetTester tester, {
  Future<SquareStore?> Function(StorageFailureReporter)? opener,
}) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  tester.platformDispatcher.localesTestValue = const [Locale('en')];
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.runAsync(
    () => opener == null
        ? app.startZodiann(ephemeris: FakeEphemerisDependencies().dependencies)
        : app.startZodiann(
            ephemeris: FakeEphemerisDependencies().dependencies,
            openSquareStore: opener,
          ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(AppShell)),
    listen: false,
  );
}

void main() {
  testWidgets(
    'the opener binds squareStoreProvider and gets the app reporter',
    (tester) async {
      final fake = FakeSquareStore([]);
      StorageFailureReporter? given;
      final container = await _start(
        tester,
        opener: (reporter) async {
          given = reporter;
          return fake;
        },
      );
      expect(container.read(squareStoreProvider), same(fake));
      expect(container.read(storageFailureReporterProvider), same(given));
    },
  );

  testWidgets(
    'the default opener gives no store under test and the app starts',
    (tester) async {
      final container = await _start(tester);
      expect(container.read(squareStoreProvider), isNull);
      expect(find.byType(AppShell), findsOneWidget);
    },
  );
}
