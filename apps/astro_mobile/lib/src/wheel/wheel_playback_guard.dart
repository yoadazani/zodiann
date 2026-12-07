import 'package:feature_wheel/feature_wheel.dart' show wheelStateProvider;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../navigation/active_route.dart';
import '../navigation/app_route.dart';

/// Pauses the wheel's playback when the user leaves the wheel screen (WH-12)
/// or the app is hidden (ZOD-WHL-017). It never starts it again.
///
/// It lives in the app layer because `feature_wheel` never imports it, and the
/// wheel's state outlives its screen. An open drawer is not a screen change,
/// and `inactive` alone (a pulled notification shade) is not hidden.
class WheelPlaybackGuard extends ConsumerStatefulWidget {
  /// A guard over [child].
  const WheelPlaybackGuard({super.key, required this.child});

  /// The app.
  final Widget child;

  @override
  ConsumerState<WheelPlaybackGuard> createState() => _WheelPlaybackGuardState();
}

class _WheelPlaybackGuardState extends ConsumerState<WheelPlaybackGuard> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _pause);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Never creates the wheel's state: that would fix its "now" before the
  /// wheel was ever shown.
  void _pause() {
    if (!ref.read(wheelStateProvider.exists)) return;
    ref.read(wheelStateProvider.notifier).pause();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeRouteProvider, (_, next) {
      if (next != AppRoute.wheel) _pause();
    });
    return widget.child;
  }
}
