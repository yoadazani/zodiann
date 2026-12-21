import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The device's languages in the order the user listed them, read when asked
/// (not when the app started), so a wipe after the user changed the device
/// language detects the current one (ZOD-DAT-010; L-2).
///
/// **App-level, not a feature contract.** Tests override it.
final Provider<List<Locale>> deviceLocalesProvider = Provider<List<Locale>>(
  (ref) => WidgetsBinding.instance.platformDispatcher.locales,
);
