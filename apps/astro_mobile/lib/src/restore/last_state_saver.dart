import 'dart:async';

import 'package:feature_square/feature_square.dart'
    show SquareState, squareStateProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show WheelState, wheelStateProvider;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

import '../navigation/active_route.dart';
import '../navigation/app_route.dart';
import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';
import 'last_state_codec.dart';
import 'last_state_restore.dart';

/// How long a screen's state must stay unchanged before it is saved (D5): wheel
/// playback changes the moment every 110 ms and must not write each tick.
const Duration lastStateSaveDelay = Duration(milliseconds: 500);

/// Saves the last screen and the last state of the wheel and the square as they
/// change (ZOD-DAT-007; DATA-2). Watched by `ZodiannApp`.
///
/// The screen name is saved as soon as it changes (and at startup). While the
/// active screen is the wheel or the square, the saver listens to that screen's
/// state and saves it after [lastStateSaveDelay] without a change; leaving the
/// screen, and the app going inactive, hidden or paused, save a pending change
/// at once. A record equal to the last one saved is not written again, and a
/// screen's state is not listened to (so not created) while another screen is
/// active, which also keeps "Delete all data" and an import, run from Settings,
/// from seeing a rebuilt state.
///
/// Every write goes through [settingsWriteQueueProvider] (ZOD-DAT-010). With no
/// store bound it does nothing.
///
/// **App-level, not a feature contract.**
final Provider<void> lastStateSaverProvider = Provider<void>((ref) {
  final saver = _Saver(ref);
  ref.onDispose(saver.dispose);
  saver.start();
});

/// One screen's pending save.
final class _Slot<S> {
  _Slot({
    required this.key,
    required this.encode,
    required this.listen,
    required this.exists,
  });

  /// Whether the screen's state has been built (so someone else built it when
  /// the saver starts listening).
  final bool Function() exists;

  final SettingsKey<String> key;
  final String Function(S) encode;
  final ProviderSubscription<S> Function(void Function(S) onChange) listen;
  ProviderSubscription<S>? subscription;

  /// What a relaunch would show for this screen, as far as the saver knows:
  /// the last text written, or the state the screen started from. Null when
  /// unknown. Reset when "Delete all data" or an import resets the screens.
  String? onDisk;
  int generation = 0;
  Timer? timer;
  String? pending;
  String? lastSeen;
}

final class _Saver {
  _Saver(this._ref);

  final Ref _ref;
  late final AppLifecycleListener _lifecycle;
  late final _Slot<WheelState> _wheel;
  late final _Slot<SquareState> _square;
  late AppRoute _savedRoute = _ref.read(lastStateRestoreProvider).savedRoute;
  AppRoute? _active;

  void start() {
    _wheel = _Slot<WheelState>(
      key: lastWheelStateKey,
      encode: encodeWheel,
      exists: () => _ref.read(wheelStateProvider.exists),
      listen: (onChange) =>
          _ref.listen(wheelStateProvider, (_, next) => onChange(next)),
    );
    _square = _Slot<SquareState>(
      key: lastSquareStateKey,
      encode: encodeSquare,
      exists: () => _ref.read(squareStateProvider.exists),
      listen: (onChange) =>
          _ref.listen(squareStateProvider, (_, next) => onChange(next)),
    );
    _lifecycle = AppLifecycleListener(
      onInactive: _flushAll,
      onHide: _flushAll,
      onPause: _flushAll,
    );
    // A wipe or an import that succeeded drops the writes made while it held
    // the queue, which can include this screen's: write where the user is now.
    _removeDroppedListener = _ref.read(settingsWriteQueueProvider).onDropped(
      () {
        final route = _active;
        if (route == null || !_routeChangedWhileHeld) return;
        _routeChangedWhileHeld = false;
        _savedRoute = route;
        _write(lastScreenKey, route.name);
      },
    );
    _ref.listen(
      activeRouteProvider,
      (_, route) => _onRoute(route),
      fireImmediately: true,
    );
  }

  void Function()? _removeDroppedListener;

  /// Whether the last screen was written while the queue was held, so a
  /// discard may have dropped it.
  bool _routeChangedWhileHeld = false;

  void dispose() {
    _removeDroppedListener?.call();
    _lifecycle.dispose();
    for (final slot in [_wheel, _square]) {
      slot.timer?.cancel();
      slot.subscription?.close();
    }
  }

  void _onRoute(AppRoute route) {
    if (route == _active) return;
    _active = route;
    // Leave the previous screen first: save what it still holds, stop listening.
    _leave(_wheel);
    _leave(_square);
    if (route != _savedRoute) {
      _savedRoute = route;
      if (_ref.read(settingsWriteQueueProvider).isHolding) {
        _routeChangedWhileHeld = true;
      }
      _write(lastScreenKey, route.name);
    }
    switch (route) {
      case AppRoute.wheel:
        _enter(_wheel);
      case AppRoute.square:
        _enter(_square);
      case AppRoute.saved || AppRoute.settings || AppRoute.about:
        break;
    }
  }

  void _enter<S>(_Slot<S> slot) {
    // A state built before this visit was changed while the screen was not
    // shown (Open on Saved squares loads the square, then goes to it).
    final builtBefore = slot.exists();
    final generation = _ref.read(lastStateRestoreProvider).generation;
    if (slot.generation != generation) {
      // The screens were reset since: whatever was written no longer counts.
      slot.generation = generation;
      slot.onDisk = null;
    }
    late final ProviderSubscription<S> subscription;
    subscription = slot.listen((state) => _changed(slot, slot.encode(state)));
    slot.subscription = subscription;
    final current = slot.encode(subscription.read());
    slot.lastSeen = current;
    if (builtBefore && current != slot.onDisk) {
      // What is shown is not what a relaunch would show: save it.
      slot.pending = current;
      slot.timer?.cancel();
      slot.timer = Timer(lastStateSaveDelay, () => _flush(slot));
    } else {
      // A state this visit built starts as it is: a first launch writes
      // nothing, and an unchanged state is not pinned.
      slot.onDisk ??= current;
    }
  }

  void _leave<S>(_Slot<S> slot) {
    if (slot.subscription == null) return;
    _flush(slot);
    slot.subscription!.close();
    slot.subscription = null;
  }

  void _changed<S>(_Slot<S> slot, String text) {
    if (text == slot.lastSeen) return;
    slot.lastSeen = text;
    slot.pending = text;
    slot.timer?.cancel();
    slot.timer = Timer(lastStateSaveDelay, () => _flush(slot));
  }

  void _flush<S>(_Slot<S> slot) {
    slot.timer?.cancel();
    slot.timer = null;
    final text = slot.pending;
    if (text == null) return;
    slot.pending = null;
    slot.onDisk = text;
    _write(slot.key, text);
  }

  void _flushAll() {
    _flush(_wheel);
    _flush(_square);
  }

  void _write(SettingsKey<String> key, String text) {
    final store = _ref.read(settingsStoreProvider);
    if (store == null) return;
    // The shared queue keeps the order and lets "Delete all data" hold writes.
    _ref.read(settingsWriteQueueProvider).enqueue(() => store.write(key, text));
  }
}
