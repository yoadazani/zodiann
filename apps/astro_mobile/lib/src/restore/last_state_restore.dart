import 'package:feature_square/feature_square.dart' show SquareState;
import 'package:feature_wheel/feature_wheel.dart' show WheelRestore;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

import '../navigation/app_route.dart';
import 'last_state_codec.dart';

/// What was saved of the last screen and its state (ZOD-DAT-007); each part is
/// null when unset or invalid.
final class LastState {
  /// A saved state.
  const LastState({this.route, this.wheel, this.square});

  /// Nothing saved: a first launch.
  static const LastState none = LastState();

  /// The last screen.
  final AppRoute? route;

  /// What to restore on the wheel.
  final WheelRestore? wheel;

  /// What to restore on the square.
  final SquareState? square;
}

Future<String?> _read(SettingsStore store, SettingsKey<String> key) async {
  try {
    return await store.read(key);
  } on StorageException {
    // Unreadable or wrong-typed: that part starts fresh. The store itself
    // reports it to the banner (ZOD-NFR-014).
    return null;
  }
}

/// The saved last screen and screen states. Never throws for storage failures
/// and writes nothing; other errors are bugs and propagate.
Future<LastState> loadLastState(SettingsStore store) async => LastState(
  route: decodeRoute(await _read(store, lastScreenKey)),
  wheel: decodeWheel(await _read(store, lastWheelStateKey)),
  square: decodeSquare(await _read(store, lastSquareStateKey)),
);

/// Hands each screen its saved state **once** (D4): the first build of the
/// wheel's and of the square's state takes it, and every later build (after
/// "Delete all data" or an import) starts fresh. [discard] drops what was not
/// taken yet, because invalidating a state that was never built does not take
/// it.
///
/// **App-level, not a feature contract.**
final class LastStateRestore {
  /// A holder for [state].
  LastStateRestore(LastState state)
    : savedRoute = state.route ?? AppRoute.wheel,
      _wheel = state.wheel,
      _square = state.square;

  /// The screen the app started from: the saved one, or the wheel (no saved
  /// screen means the wheel, NAV-5). The saver writes the first screen only
  /// when it differs (a deep link), so a first launch writes nothing.
  final AppRoute savedRoute;

  WheelRestore? _wheel;
  SquareState? _square;

  /// The wheel's saved state the first time, then null.
  WheelRestore? takeWheel() {
    final taken = _wheel;
    _wheel = null;
    return taken;
  }

  /// The square's saved state the first time, then null.
  SquareState? takeSquare() {
    final taken = _square;
    _square = null;
    return taken;
  }

  /// How many times the screens were reset ([discard]); the saver compares it
  /// to forget what it believes is on disk.
  int get generation => _generation;
  int _generation = 0;

  /// Drops both, taken or not.
  void discard() {
    _generation++;
    _wheel = null;
    _square = null;
  }
}

/// The app's [LastStateRestore]; `bootstrapOverrides` binds the loaded one.
final Provider<LastStateRestore> lastStateRestoreProvider =
    Provider<LastStateRestore>((ref) => LastStateRestore(LastState.none));
