import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

/// The one ordered queue every settings write goes through (ZOD-DAT-010).
///
/// Writes run one after another, so the last choice is the last one stored. The
/// queue can be **held**: "Delete all data" holds it, waits for the writes in
/// flight, clears the store, and then releases it. A write made during the hold
/// is kept, not run, so it can never land after the clear. On release the wipe
/// says what to do with them: **discard** them when the clear succeeded (the
/// screen shows the first-launch values, so the disk must too), or **run** them
/// when it failed (the settings are still saved and the screen still shows what
/// the user chose).
///
/// Failures never break the chain: a `StorageException` is swallowed (the store
/// has already reported it to the banner) and any other error is a bug, which
/// goes to the zone.
///
/// **Every settings writer must use it** (ZOD-L10-003's language, ZOD-DAT-007's
/// saved screen, ...); a write that bypasses it can land after a wipe. The one
/// exception is `loadOrDetectLanguage`, which runs only before the app exists,
/// while the wipe holds this queue, or while an import holds it (ZOD-DAT-008).
final class SettingsWriteQueue {
  Future<void> _tail = Future<void>.value();
  bool _holding = false;
  final List<Future<void> Function()> _held = [];

  /// Queues [write]; with the queue held it waits for [release].
  void enqueue(Future<void> Function() write) {
    if (_holding) {
      _held.add(write);
      return;
    }
    _run(write);
  }

  /// Completes when every write that is not held has finished (writes parked by
  /// a hold do not count). Never throws.
  Future<void> idle() => _tail;

  /// Holds the queue: writes made from now on wait for [release]. Completes
  /// when the writes already queued have finished, so that nothing is in flight
  /// when the caller clears the store. One hold at a time.
  Future<void> hold() {
    if (_holding) throw StateError('The settings write queue is already held.');
    _holding = true;
    return _tail;
  }

  /// Runs what is held so far, in order, and keeps holding: writes made after
  /// this still wait for [release]. For an operation whose own step failed, so
  /// the writes made meanwhile must reach the disk before it reads the settings
  /// back, while nothing may slip in between that read and its release.
  void flushHeld() {
    if (!_holding) throw StateError('The settings write queue is not held.');
    final held = [..._held];
    _held.clear();
    held.forEach(_run);
  }

  /// Ends the hold: [discard] drops what was held, otherwise it runs in order.
  /// When a discard drops at least one write, the listeners added with
  /// [onDropped] are told, after the queue is open again.
  void release({required bool discard}) {
    if (!_holding) throw StateError('The settings write queue is not held.');
    _holding = false;
    final held = [..._held];
    _held.clear();
    if (!discard) {
      held.forEach(_run);
      return;
    }
    if (held.isNotEmpty) {
      for (final listener in [..._droppedListeners]) {
        listener();
      }
    }
  }

  /// Whether the queue is held now.
  bool get isHolding => _holding;

  final List<void Function()> _droppedListeners = [];

  /// Calls [listener] after a [release] with `discard: true` dropped writes
  /// that were made during the hold, so a writer that is still current (the
  /// screen the user is on, ZOD-DAT-007) can write again. Returns the function
  /// that removes it.
  void Function() onDropped(void Function() listener) {
    _droppedListeners.add(listener);
    return () => _droppedListeners.remove(listener);
  }

  void _run(Future<void> Function() write) {
    _tail = _tail.then((_) async {
      try {
        await write();
      } on StorageException {
        // Not saved; reported by the store.
      } catch (error, stack) {
        // A bug: surface it without breaking the chain of later writes.
        Zone.current.handleUncaughtError(error, stack);
      }
    });
  }
}

/// The app's settings write queue (see [SettingsWriteQueue]).
///
/// **App-level, not a feature contract.**
final Provider<SettingsWriteQueue> settingsWriteQueueProvider =
    Provider<SettingsWriteQueue>((ref) => SettingsWriteQueue());
