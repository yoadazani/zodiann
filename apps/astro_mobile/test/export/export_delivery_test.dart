// ZOD-XLS-010: the delivery seam and its placeholder default (real saving and
// sharing are ZOD-XLS-011).
import 'dart:typed_data';

import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final file = ExportFile(name: 'a.xlsx', bytes: Uint8List.fromList([1, 2]));

  test('an export file keeps its name and bytes', () {
    expect(file.name, 'a.xlsx');
    expect(file.bytes, [1, 2]);
  });

  test('the placeholder saves nothing and reports saved', () async {
    expect(
      await const PendingExportDelivery().save(file),
      ExportSaveOutcome.saved,
    );
  });

  test(
    'the placeholder shares nothing and reports the sheet dismissed',
    () async {
      expect(
        await const PendingExportDelivery().share(file),
        ExportShareOutcome.dismissed,
      );
    },
  );

  test('the default provider is the placeholder', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(exportDeliveryProvider),
      isA<PendingExportDelivery>(),
    );
  });
}
