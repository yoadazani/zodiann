// NFR-R1 (ZOD-NFR-014): a failure in local storage (blocked) does not break
// the app. It keeps working without saving and shows a message. These drive
// the real startup (`startZodiann`) over a preferences platform that throws.
//
// `full` cannot come from the preferences path (it classifies only a SQLite
// code 13 as full); it is proved by `bannerKindFor` and the shell tests in
// this folder, and by `drift_square_store_test.dart` ("a full disk throws
// full, reports it and keeps the old rows") in `shared_storage`.
import 'package:astro_mobile/main.dart' as app;
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:feature_wheel/feature_wheel.dart' show WheelScreen;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../di/support/fake_ephemeris_dependencies.dart';

/// A platform that is blocked: every call throws, as a read-only or
/// permission-denied preferences file does.
base class _BlockedPlatform extends SharedPreferencesAsyncPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('storage is blocked: ${invocation.memberName}');
}

Future<void> _start(WidgetTester tester) async {
  tester.platformDispatcher.localesTestValue = const [Locale('en')];
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.runAsync(
    () => app.startZodiann(ephemeris: FakeEphemerisDependencies().dependencies),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(WheelScreen)),
  listen: false,
);

void main() {
  testWidgets('blocked storage: the app starts, shows the banner and keeps '
      'working on every screen', (tester) async {
    SharedPreferencesAsyncPlatform.instance = _BlockedPlatform();
    await _start(tester);

    expect(tester.takeException(), isNull);
    expect(find.byType(WheelScreen), findsOneWidget);
    final banner = tester.widget<ZodiannBanner>(_dangerBanner);
    expect(banner.variant, ZodiannBannerVariant.danger);
    expect(
      banner.message,
      ZodiannLocalizations.of(tester.element(find.byType(WheelScreen)))
          .storageUnavailableBanner,
    );

    final router = GoRouter.of(tester.element(find.byType(WheelScreen)));
    for (final route in AppRoute.values) {
      router.go(route.path);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route.path);
      expect(_dangerBanner, findsOneWidget, reason: route.path);
    }
  });

  testWidgets('healthy storage: no banner', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await _start(tester);
    expect(find.byType(WheelScreen), findsOneWidget);
    expect(_dangerBanner, findsNothing);
  });

  testWidgets('a write that fails after startup shows the banner without a '
      'restart, and the store throws a typed failure', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await _start(tester);
    expect(_dangerBanner, findsNothing);

    // A later store, as a settings screen will build one, over the reporter
    // the app listens to.
    final reporter = _container(tester).read(storageFailureReporterProvider);
    SharedPreferencesAsyncPlatform.instance = _BlockedPlatform();
    final store = PrefsSettingsStore(
      SharedPreferencesAsync(),
      reporter: reporter,
    );
    await tester.runAsync(() async {
      await expectLater(
        store.write(const SettingsKey<String>('language'), 'he'),
        throwsA(
          isA<StorageException>().having(
            (e) => e.kind,
            'kind',
            StorageFailureKind.unavailable,
          ),
        ),
      );
    });
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_dangerBanner, findsOneWidget);
    expect(find.byType(WheelScreen), findsOneWidget);
  });
}

/// The red storage banner; the wheel's neutral notices are other banners.
final Finder _dangerBanner = find.byWidgetPredicate(
  (w) => w is ZodiannBanner && w.variant == ZodiannBannerVariant.danger,
);
