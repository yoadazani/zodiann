import 'package:flutter/foundation.dart';

import 'zodiann_toast.dart' show ZodiannToastKind;

/// What one toast shows (ZOD-UI-011): its kind, message, progress and action.
///
/// The named constructors fix each Feedback state of the design (MASTER §10)
/// and what it may do. Every string is localized by the caller (L-8).
/// Saved, canceled and error are always user-dismissible and so require a
/// [dismissLabel]; the progress kinds never are.
@immutable
class ZodiannToastSpec {
  /// Export preparing: a progress bar, no action, not dismissible.
  const ZodiannToastSpec.preparing({
    required this.message,
    required double this.progress,
  }) : assert(progress >= 0 && progress <= 1, 'progress is 0 to 1'),
       kind = ZodiannToastKind.progress,
       actionLabel = null,
       onAction = null,
       dismissLabel = null,
       onDismissed = null;

  /// Export preparing when the work reports no fraction (the export build
  /// cannot): an indeterminate bar, no action, not dismissible. Its owner ends
  /// it like any progress toast.
  const ZodiannToastSpec.preparingIndeterminate({required this.message})
    : kind = ZodiannToastKind.progress,
      progress = null,
      actionLabel = null,
      onAction = null,
      dismissLabel = null,
      onDismissed = null;

  /// A long computation: a progress bar and a Stop action, not dismissible.
  const ZodiannToastSpec.computing({
    required this.message,
    required double this.progress,
    required String stopLabel,
    required VoidCallback onStop,
  }) : assert(progress >= 0 && progress <= 1, 'progress is 0 to 1'),
       kind = ZodiannToastKind.progress,
       actionLabel = stopLabel,
       onAction = onStop,
       dismissLabel = null,
       onDismissed = null;

  /// Saved: a Share action, dismissible.
  const ZodiannToastSpec.saved({
    required this.message,
    required String shareLabel,
    required VoidCallback onShare,
    required String this.dismissLabel,
    this.onDismissed,
  }) : kind = ZodiannToastKind.saved,
       progress = null,
       actionLabel = shareLabel,
       onAction = onShare;

  /// Canceled: text only, dismissible.
  const ZodiannToastSpec.canceled({
    required this.message,
    required String this.dismissLabel,
    this.onDismissed,
  }) : kind = ZodiannToastKind.canceled,
       progress = null,
       actionLabel = null,
       onAction = null;

  /// Failed: the message carries the cause and the remedy, dismissible.
  const ZodiannToastSpec.error({
    required this.message,
    required String this.dismissLabel,
    this.onDismissed,
  }) : kind = ZodiannToastKind.error,
       progress = null,
       actionLabel = null,
       onAction = null;

  /// Which toast.
  final ZodiannToastKind kind;

  /// The localized message.
  final String message;

  /// 0 to 1 for the progress kinds, otherwise null.
  final double? progress;

  /// The trailing action's label (Stop, Share), or null.
  final String? actionLabel;

  /// Called when the action is used; null exactly when [actionLabel] is.
  final VoidCallback? onAction;

  /// The dismiss control's spoken hint; null only for the progress kinds.
  final String? dismissLabel;

  /// Called when the **user** dismisses the toast. It is information only: a
  /// dismissal is never an error and never runs the action (EX-7's principle).
  /// It is not called when the owner dismisses the handle.
  final VoidCallback? onDismissed;
}

/// One toast on screen, as the host reads it.
@immutable
final class ZodiannToastEntry {
  const ZodiannToastEntry._(this.id, this.spec, this.actionSpent);

  /// Identifies the toast for the controller's lifetime.
  final int id;

  /// What it shows now.
  final ZodiannToastSpec spec;

  /// Whether its action was used and not yet replaced (D8): the host draws it
  /// disabled.
  final bool actionSpent;
}

/// An operation's handle on its own toast. It can only touch that toast, so
/// independent operations never overwrite or hide one another (ZOD-UI-011 D7).
///
/// An active (preparing or computing) toast has no timeout and the user cannot
/// dismiss it, so the owner must end its handle on **every path**, including
/// exceptions (`try`/`finally`): update it to a terminal toast, or
/// [dismiss] it. Otherwise it stays on every screen for the session.
final class ZodiannToastHandle {
  ZodiannToastHandle._(this._controller, this._id);

  final ZodiannToastController _controller;
  final int _id;

  /// Whether the toast is still on screen.
  bool get isActive => _controller._has(_id);

  /// Replaces what this toast shows, in place, keeping its position. Returns
  /// false, doing nothing, when the toast is gone.
  ///
  /// An action already used stays used while the action is the same (the same
  /// kind and label, as on a progress tick) and is re-armed when it changes:
  /// the callback itself is not compared, so a caller may pass a fresh closure
  /// on every tick. A tapped Stop whose cancellation fails is re-armed by
  /// updating with a different label or kind.
  bool update(ZodiannToastSpec spec) => _controller._update(_id, spec);

  /// Removes this toast (the owner ending it). Does not call `onDismissed`.
  /// Returns false when it is already gone.
  bool dismiss() => _controller._dismiss(_id);

  /// Makes a used action usable again; false if the toast is gone. For a
  /// Share whose system sheet was cancelled, since a result stays until the
  /// user dismisses it and a spent action is otherwise re-armed only by
  /// changing its label or kind.
  bool rearmAction() => _controller._rearm(_id);
}

/// The toasts on screen and their lifecycle (ZOD-UI-011).
///
/// Toasts stack in the order they were shown; an update keeps its place.
/// Nothing is evicted, capped or timed out: a result stays until the user
/// dismisses it and an active toast until its owner ends it (D5, D7).
///
/// A plain `ChangeNotifier`, so it works in a package with no state-management
/// dependency; the app owns one and gives it to `ZodiannToastHost`.
class ZodiannToastController extends ChangeNotifier {
  List<ZodiannToastEntry> _entries = const [];
  int _nextId = 0;
  bool _disposed = false;

  /// The toasts, oldest first; an unmodifiable snapshot.
  List<ZodiannToastEntry> get entries => _entries;

  /// Shows [spec] as a new toast and returns the owner's handle.
  ZodiannToastHandle show(ZodiannToastSpec spec) {
    if (_disposed) return ZodiannToastHandle._(this, -1);
    final id = _nextId++;
    _entries = List.unmodifiable([
      ..._entries,
      ZodiannToastEntry._(id, spec, false),
    ]);
    notifyListeners();
    return ZodiannToastHandle._(this, id);
  }

  /// The host's dismissal by the user. Returns false for a progress toast
  /// (the user cannot dismiss one) and for a toast that is gone; otherwise
  /// removes it and calls its `onDismissed`. A throwing `onDismissed` is
  /// reported through [FlutterError.reportError] and never reaches the caller.
  bool dismissByUser(int id) {
    if (_disposed) return false;
    final i = _indexOf(id);
    if (i < 0) return false;
    final spec = _entries[i].spec;
    if (spec.kind == ZodiannToastKind.progress) return false;
    _remove(i);
    final callback = spec.onDismissed;
    if (callback != null) {
      try {
        callback();
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'zodiann toast',
            context: ErrorDescription('while running a toast onDismissed'),
          ),
        );
      }
    }
    return true;
  }

  /// The host's action activation. Delivers the action once until it is
  /// replaced (D8): it is marked used and the listeners told first, then the
  /// current spec's callback runs, so a throwing callback cannot run twice.
  /// Does nothing for a toast with no action, a used one, or a gone one.
  ///
  /// A tap acts on what the user saw. When the host passes the [kind] and
  /// [actionLabel] it drew and the toast has since been replaced by one with a
  /// different action (a Stop tap landing just after the operation turned the
  /// toast into a saved one), the tap does nothing and the new action stays
  /// usable.
  void fireAction(int id, {ZodiannToastKind? kind, String? actionLabel}) {
    if (_disposed) return;
    final i = _indexOf(id);
    if (i < 0) return;
    final entry = _entries[i];
    final callback = entry.spec.onAction;
    if (callback == null || entry.actionSpent) return;
    if ((kind != null && kind != entry.spec.kind) ||
        (actionLabel != null && actionLabel != entry.spec.actionLabel)) {
      return;
    }
    _replace(i, ZodiannToastEntry._(id, entry.spec, true));
    callback();
  }

  @override
  void dispose() {
    _disposed = true;
    _entries = const [];
    super.dispose();
  }

  bool _rearm(int id) {
    if (_disposed) return false;
    final i = _indexOf(id);
    if (i < 0) return false;
    final e = _entries[i];
    if (e.actionSpent) _replace(i, ZodiannToastEntry._(id, e.spec, false));
    return true;
  }

  bool _has(int id) => !_disposed && _indexOf(id) >= 0;

  int _indexOf(int id) => _entries.indexWhere((e) => e.id == id);

  bool _update(int id, ZodiannToastSpec spec) {
    if (_disposed) return false;
    final i = _indexOf(id);
    if (i < 0) return false;
    final old = _entries[i];
    final spent = old.actionSpent && _sameAction(old.spec, spec);
    _replace(i, ZodiannToastEntry._(id, spec, spent));
    return true;
  }

  bool _dismiss(int id) {
    if (_disposed) return false;
    final i = _indexOf(id);
    if (i < 0) return false;
    _remove(i);
    return true;
  }

  /// The action is the same one while the kind and the label are: the callback
  /// is a fresh closure on every call of a caller that builds it inline.
  static bool _sameAction(ZodiannToastSpec a, ZodiannToastSpec b) =>
      a.kind == b.kind && a.actionLabel == b.actionLabel;

  void _replace(int index, ZodiannToastEntry entry) {
    final next = [..._entries];
    next[index] = entry;
    _entries = List.unmodifiable(next);
    notifyListeners();
  }

  void _remove(int index) {
    final next = [..._entries]..removeAt(index);
    _entries = List.unmodifiable(next);
    notifyListeners();
  }
}
