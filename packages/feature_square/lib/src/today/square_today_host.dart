import 'dart:async' show Timer;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;

import '../state/square_clock.dart';
import '../state/square_state.dart';
import '../state/square_today.dart';

/// Keeps today's cell current for the widgets below it (ZOD-SQR-009, SQ-7).
///
/// Mount one per Square screen, above everything that shows today. Read the
/// value with [of] and a `ValueListenableBuilder` around only the widget that
/// shows it: the host never rebuilds its [child], and the listenable notifies
/// only when the number changes.
///
/// It recalculates when the mode or anchor changes, at each whole minute, and
/// when the app is shown again. The one timer stops while the app is hidden, in
/// numbers mode, and when the host leaves the tree. It is not screen state, so
/// no provider holds it (ARCH-3).
class SquareTodayHost extends ConsumerStatefulWidget {
  /// A host over [child].
  const SquareTodayHost({super.key, required this.child});

  /// The screen below the host.
  final Widget child;

  /// Today's cell number, or null when there is none to show (numbers mode, or
  /// an anchor after now). It may be beyond the current square.
  static ValueListenable<int?> of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_SquareTodayScope>();
    assert(scope != null, 'no SquareTodayHost above this context');
    return scope!.today;
  }

  /// How many times the app has come back from hidden while this host was
  /// mounted. A widget whose text depends on the device time zone rebuilds on
  /// it (ZOD-SQR-020): `DeviceTimeZone` instances are all equal, so nothing
  /// else tells it that the zone changed.
  static ValueListenable<int> resumesOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_SquareTodayScope>();
    assert(scope != null, 'no SquareTodayHost above this context');
    return scope!.resumes;
  }

  @override
  ConsumerState<SquareTodayHost> createState() => _SquareTodayHostState();
}

class _SquareTodayHostState extends ConsumerState<SquareTodayHost> {
  final ValueNotifier<int?> _today = ValueNotifier<int?>(null);
  final ValueNotifier<int> _resumes = ValueNotifier<int>(0);
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _hidden = switch (WidgetsBinding.instance.lifecycleState) {
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => true,
      AppLifecycleState.resumed || AppLifecycleState.inactive || null => false,
    };
    // Resume as well as show: from detached the app resumes without a show.
    _lifecycle = AppLifecycleListener(
      onHide: _hide,
      onShow: _show,
      onResume: _show,
    );
    ref.listenManual(
      squareStateProvider.select((s) => (s.mode, s.anchor, s.stepHours)),
      (_, _) => _refresh(),
    );
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _today.dispose();
    _resumes.dispose();
    super.dispose();
  }

  void _hide() {
    _hidden = true;
    _timer?.cancel();
    _timer = null;
  }

  void _show() {
    if (!_hidden) return;
    _hidden = false;
    _resumes.value++;
    _refresh();
  }

  /// Recalculates and, unless there is nothing to wait for, schedules the one
  /// next tick. Setting an unchanged value notifies nobody.
  void _refresh() {
    _timer?.cancel();
    _timer = null;
    final s = ref.read(squareStateProvider);
    if (s.mode == SquareMode.numbers) {
      _today.value = null;
      return;
    }
    final now = ref.read(squareClockProvider)();
    _today.value = squareTodayCell(
      mode: s.mode,
      anchor: s.anchor,
      nowUtc: now,
      zone: ref.read(squareTimeZoneProvider),
      stepHours: s.stepHours,
    );
    if (!_hidden) _timer = Timer(squareDelayToNextMinute(now), _refresh);
  }

  @override
  Widget build(BuildContext context) =>
      _SquareTodayScope(today: _today, resumes: _resumes, child: widget.child);
}

class _SquareTodayScope extends InheritedWidget {
  const _SquareTodayScope({
    required this.today,
    required this.resumes,
    required super.child,
  });

  final ValueListenable<int?> today;
  final ValueListenable<int> resumes;

  @override
  bool updateShouldNotify(_SquareTodayScope oldWidget) =>
      !identical(oldWidget.today, today) ||
      !identical(oldWidget.resumes, resumes);
}
