import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// The router over the blank [ScreenStub] on every route, for tests that pump
/// `ZodiannApp` without binding what the real wheel screen needs (the position
/// source, the crossing search). The app's own default router shows the wheel
/// screen at `/wheel` (ZOD-WHL-025).
final Override stubRouter = appRouterProvider.overrideWith((ref) {
  final router = buildAppRouter();
  ref.onDispose(router.dispose);
  return router;
});
