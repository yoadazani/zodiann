// ZOD-NFR-005 investigation: where the time goes in the resize step at the
// tablet breakpoint (680 to 700 dp), where the label font changes. Profile
// build only.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

import 'support/full_load.dart';
import 'support/square_load.dart';
import 'support/vm_profile.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('the 700 dp step', semanticsEnabled: false, (tester) async {
    final base = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: tester.binding.platformDispatcher.locales,
      ephemeris: fullLoadDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: squareOverrides(base: base),
        child: const ZodiannApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await connectProfiler();
    final dpr = tester.view.devicePixelRatio;
    final heightPx = tester.view.physicalSize.height;
    for (final (mode, side) in [
      (SquareMode.numbers, 61),
      (SquareMode.dates, 61),
      (SquareMode.numbers, 21),
    ]) {
      await setUpSquare(tester, mode: mode, side: side);
      tester.view.physicalSize = Size(680 * dpr, heightPx);
      await pause(tester, const Duration(seconds: 2));
      await sampled('resize ${mode.name} $side 680->700', () async {
        tester.view.physicalSize = Size(700 * dpr, heightPx);
        await pause(tester, const Duration(seconds: 2));
      });
      tester.view.resetPhysicalSize();
      await pause(tester, const Duration(seconds: 1));
    }
    // ignore: avoid_print
    print('PROF done');
  });
}
