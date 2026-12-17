import 'package:feature_wheel/feature_wheel.dart'
    show wheelToastControllerProvider;
import 'package:flutter_riverpod/misc.dart' show Override;

import '../toast/toast.dart';

/// The DI bindings that need no startup work (ARCH-4). `bootstrapOverrides`
/// includes them in the root `ProviderScope`.
///
/// It binds the wheel's toast controller to the app's one (ZOD-NFR-001), so the
/// crossing search can show its progress toast from a feature package.
///
/// A binding that depends on something resolved at startup is made there
/// instead: the position source and the crossing search over it are chosen and
/// bound by `ephemerisOverrides` (`ephemeris_wiring.dart`, ZOD-EPH-002).
///
/// Deliberately not a `const` literal: `ProviderScope`'s default `overrides`
/// is `const <Override>[]`, and a const list here would be the same canonical
/// object, hiding a `main()` that forgets to pass `appOverrides`.
final List<Override> appOverrides = List<Override>.unmodifiable([
  wheelToastControllerProvider.overrideWith(
    (ref) => ref.watch(toastControllerProvider),
  ),
]);
