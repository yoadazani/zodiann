// ZOD-XLS-011: the app binds the real export delivery; the default stays the
// placeholder for tests.
import 'package:astro_mobile/src/di/app_overrides.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export_files/file_export_delivery.dart';
import 'package:feature_wheel/feature_wheel.dart'
    show wheelCrossingExportProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('appOverrides makes the export deliver files', () {
    final container = ProviderContainer.test(overrides: appOverrides);
    expect(container.read(exportDeliveryProvider), isA<FileExportDelivery>());
  });

  test('appOverrides binds the crossings export, busy with the controller', () {
    final container = ProviderContainer.test(overrides: appOverrides);
    final export = container.read(wheelCrossingExportProvider);
    expect(export, isNotNull);
    expect(container.read(export!.busy), isFalse);
  });

  test('unbound, the crossings export is null: no Export button', () {
    final container = ProviderContainer.test();
    expect(container.read(wheelCrossingExportProvider), isNull);
  });

  test('without them the placeholder is the default', () {
    final container = ProviderContainer.test();
    expect(
      container.read(exportDeliveryProvider),
      isA<PendingExportDelivery>(),
    );
  });
}
