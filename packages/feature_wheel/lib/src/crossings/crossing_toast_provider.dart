import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart';

/// Where the wheel shows its toasts (ZOD-NFR-001): the progress toast of a long
/// crossing search. The app binds it to its one toast controller, which a
/// feature package cannot import.
///
/// Unbound it throws. It is one of the named injection providers in the ARCH-3
/// guard.
final Provider<ZodiannToastController> wheelToastControllerProvider =
    Provider<ZodiannToastController>(
      (ref) => throw StateError(
        'No toast controller is bound for the wheel. appOverrides '
        '(apps/astro_mobile/lib/src/di/app_overrides.dart) binds '
        'wheelToastControllerProvider.',
      ),
    );
