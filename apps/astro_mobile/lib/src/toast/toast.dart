import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart';

/// The app's one toast controller (ZOD-UI-011 D13). Any code that holds the
/// container or a `Ref` shows a toast through it and keeps the returned
/// [ZodiannToastHandle] for the life of its operation; no widget is needed, so
/// a background export can report after its screen is gone.
///
/// Feature packages cannot import the app: they take a [ZodiannToastController]
/// (or a function that shows a toast) by injection from here.
final toastControllerProvider = Provider<ZodiannToastController>((ref) {
  final controller = ZodiannToastController();
  ref.onDispose(controller.dispose);
  return controller;
});

/// Draws the app's toasts bottom-centre above [child]. It sits in `AppShell`
/// around the screen body, so every screen has it and none is resized by it.
class ToastLayer extends ConsumerWidget {
  const ToastLayer({super.key, required this.child});

  /// The screen body.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ZodiannToastHost(
    controller: ref.watch(toastControllerProvider),
    child: child,
  );
}
