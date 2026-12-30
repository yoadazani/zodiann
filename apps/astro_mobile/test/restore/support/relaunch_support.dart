// Test only: start the app the way `main()` does, from a settings store.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_storage/shared_storage.dart';

import '../../di/support/fake_ephemeris_dependencies.dart';

/// Pumps [ZodiannApp] on overrides built by [bootstrapOverrides] from [store]
/// and returns its container.
Future<ProviderContainer> startApp(
  WidgetTester tester,
  SettingsStore store, {
  List<Override> extra = const [],
  SquareStore? squareStore,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await tester.runAsync(
    () => bootstrapOverrides(
      store: store,
      squareStore: squareStore,
      deviceLocales: const [Locale('en')],
      ephemeris: FakeEphemerisDependencies().dependencies,
      resolveDeviceZoneName: () async => null,
    ),
  );
  final base = ProviderContainer(overrides: overrides!);
  addTearDown(base.dispose);
  // [extra] replaces a startup binding, which one container cannot do twice.
  final container = extra.isEmpty
      ? base
      : ProviderContainer(parent: base, overrides: extra);
  if (extra.isNotEmpty) addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ZodiannApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

/// The path the router shows.
String locationOf(ProviderContainer c) =>
    c.read(appRouterProvider).routerDelegate.currentConfiguration.uri.path;
