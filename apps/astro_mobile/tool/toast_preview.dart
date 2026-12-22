// A device preview of the toasts (ZOD-UI-011; EX-6, EX-7).
//
// It starts the real app (the real `bootstrapOverrides`, `ZodiannApp`, router
// and `ToastLayer`) over an in-memory settings store and posts the five toast
// states through the real `toastControllerProvider`: preparing, a computing
// toast that counts up and whose Stop ends it as canceled, saved, canceled and
// error. No real storage and no export is touched, so no app data is touched.
// Build it only as a side-by-side test app, never over the installed one:
//
//   flutter build apk --debug -PzodiannDeviceTest=true -t tool/toast_preview.dart
//
// The strings are English literals for the preview only; the real callers pass
// localized strings. Dismissing a result removes it; a progress toast cannot
// be dismissed, and the computing one ends only through its Stop.
import 'dart:async';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

/// An in-memory store: nothing is read from or written to the device.
final class _MemoryStore implements SettingsStore {
  final Map<String, Object> _values = {};

  @override
  Future<T?> read<T>(SettingsKey<T> key) async => _values[key.name] as T?;

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async =>
      _values[key.name] = value as Object;

  @override
  Future<void> remove<T>(SettingsKey<T> key) async => _values.remove(key.name);

  @override
  Future<Map<String, Object>> readAll() async => {..._values};

  @override
  Future<void> replaceAll(Map<String, Object> values) async {
    _values
      ..clear()
      ..addAll(values);
  }

  @override
  Future<void> clear() async => _values.clear();
}

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final overrides = await bootstrapOverrides(
    store: _MemoryStore(),
    reporter: StorageFailureReporter(),
    deviceLocales: binding.platformDispatcher.locales,
    ephemeris: productionEphemerisDependencies(),
  );
  final container = ProviderContainer(overrides: overrides);
  runApp(
    UncontrolledProviderScope(container: container, child: const ZodiannApp()),
  );
  _post(container.read(toastControllerProvider));
}

void _post(ZodiannToastController toasts) {
  toasts.show(
    const ZodiannToastSpec.preparing(
      message: 'Preparing the file',
      progress: 0.4,
    ),
  );

  late final ZodiannToastHandle computing;
  var done = 0.0;
  Timer? tick;
  computing = toasts.show(
    _computing(done, () => tick?.cancel(), () => computing),
  );
  tick = Timer.periodic(const Duration(milliseconds: 400), (t) {
    done = (done + 0.02).clamp(0.0, 1.0);
    if (!computing.isActive) {
      t.cancel();
      return;
    }
    if (done >= 1) {
      t.cancel();
      computing.update(
        ZodiannToastSpec.saved(
          message: 'Computation finished',
          shareLabel: 'Share',
          onShare: () {},
          dismissLabel: 'Dismiss',
        ),
      );
      return;
    }
    computing.update(_computing(done, t.cancel, () => computing));
  });

  toasts.show(
    ZodiannToastSpec.saved(
      message: 'Saved crossings.xlsx',
      shareLabel: 'Share',
      onShare: () {},
      dismissLabel: 'Dismiss',
    ),
  );
  toasts.show(
    const ZodiannToastSpec.canceled(
      message: 'Export canceled',
      dismissLabel: 'Dismiss',
    ),
  );
  toasts.show(
    const ZodiannToastSpec.error(
      message: 'The file could not be saved. Free some space and try again.',
      dismissLabel: 'Dismiss',
    ),
  );
}

ZodiannToastSpec _computing(
  double done,
  VoidCallback stopTicking,
  ZodiannToastHandle Function() handle,
) => ZodiannToastSpec.computing(
  message: 'Computing crossings ${(done * 100).round()}%',
  progress: done,
  stopLabel: 'Stop',
  onStop: () {
    stopTicking();
    handle().update(
      const ZodiannToastSpec.canceled(
        message: 'Computation stopped',
        dismissLabel: 'Dismiss',
      ),
    );
  },
);
