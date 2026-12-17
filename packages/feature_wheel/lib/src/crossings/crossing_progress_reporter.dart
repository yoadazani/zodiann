import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_ui/shared_ui.dart';

/// The progress toast of one long crossing search (ZOD-NFR-001, NFR-P3).
///
/// The toast appears only when a search is still running after [delay], so a
/// quick search shows none; its progress is updated at most once per
/// [throttle]. A toast has no timeout and a progress toast cannot be dismissed
/// by the user, so the caller must end every run with [ended] or [canceled],
/// whatever happens (put the call in a `finally`).
final class CrossingProgressReporter {
  /// A reporter that shows toasts on [toasts].
  CrossingProgressReporter({
    required this.toasts,
    required this.message,
    required this.stopLabel,
    required this.canceledMessage,
    required this.dismissLabel,
    required this.onStop,
    this.delay = const Duration(milliseconds: 600),
    this.throttle = const Duration(milliseconds: 100),
  });

  /// Where the toast is shown.
  final ZodiannToastController toasts;

  /// The toast's text for a percent, 0 to 100. The four texts below change when
  /// the language does; a toast already shown keeps the language it was shown in.
  String Function(int percent) message;

  /// The label of the Stop action.
  String stopLabel;

  /// The text of the canceled toast.
  String canceledMessage;

  /// The label that closes the canceled toast.
  String dismissLabel;

  /// Called when the user taps Stop. It must call [canceled] once the search is
  /// stopped.
  final VoidCallback onStop;

  /// How long a search runs before the toast appears.
  final Duration delay;

  /// The least time between two updates of the toast.
  final Duration throttle;

  ZodiannToastHandle? _handle;
  Timer? _delayTimer;
  Timer? _throttleTimer;
  bool _pending = false;
  double _fraction = 0;

  /// A search started. The toast appears after [delay] if it still runs. While
  /// a toast is shown it is kept and set back to 0%; the reporter never holds
  /// two.
  void started() {
    _fraction = 0;
    _stopThrottle();
    if (_handle != null) {
      _update();
      return;
    }
    _delayTimer?.cancel();
    _delayTimer = Timer(delay, _show);
  }

  /// The search is [fraction] done, 0 to 1.
  void progressed(double fraction) {
    _fraction = fraction.clamp(0, 1).toDouble();
    if (_handle == null) return;
    if (_throttleTimer != null) {
      _pending = true;
      return;
    }
    _update();
    _throttleTimer = Timer(throttle, _throttleElapsed);
  }

  /// The user stopped the search: the toast becomes the canceled toast and
  /// stays until the user dismisses it. Nothing the reporter does later touches
  /// it.
  void canceled() {
    _delayTimer?.cancel();
    _delayTimer = null;
    _stopThrottle();
    final handle = _handle;
    _handle = null;
    handle?.update(
      ZodiannToastSpec.canceled(
        message: canceledMessage,
        dismissLabel: dismissLabel,
      ),
    );
  }

  /// The search finished, failed or was replaced: any toast goes. With
  /// [afterFrame] the toast is dismissed once the current frame is done, which
  /// a widget's `dispose` needs: the toast host redraws when a toast goes, and
  /// a widget tree being torn down cannot be marked for a redraw.
  void ended({bool afterFrame = false}) {
    _delayTimer?.cancel();
    _delayTimer = null;
    _stopThrottle();
    final handle = _handle;
    _handle = null;
    if (handle == null) return;
    if (afterFrame) {
      scheduleMicrotask(handle.dismiss);
    } else {
      handle.dismiss();
    }
  }

  void _show() {
    _delayTimer = null;
    _handle = toasts.show(_spec());
  }

  void _update() => _handle?.update(_spec());

  void _throttleElapsed() {
    _throttleTimer = null;
    if (_pending) {
      _pending = false;
      progressed(_fraction);
    }
  }

  void _stopThrottle() {
    _throttleTimer?.cancel();
    _throttleTimer = null;
    _pending = false;
  }

  ZodiannToastSpec _spec() => ZodiannToastSpec.computing(
    message: message((_fraction * 100).round()),
    progress: _fraction,
    stopLabel: stopLabel,
    onStop: onStop,
  );
}
