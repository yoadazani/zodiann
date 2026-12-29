// ZOD-XLS-010: what an export failure is called for the user (EX-6).
import 'package:astro_mobile/src/export/export_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_storage/shared_storage.dart';

void main() {
  group('exportFailureOf', () {
    test('a delivery failure keeps its own cause', () {
      for (final f in ExportFailure.values) {
        expect(exportFailureOf(ExportDeliveryException(f)), f);
      }
    });

    test('a full store is storageFull', () {
      expect(
        exportFailureOf(StorageException(StorageFailureKind.full, 'full')),
        ExportFailure.storageFull,
      );
    });

    test('another storage failure is unexpected', () {
      expect(
        exportFailureOf(StorageException(StorageFailureKind.corrupt, 'bad')),
        ExportFailure.unexpected,
      );
    });

    test('an anchor before 1900 has its own failure (ZOD-XLS-017)', () {
      expect(
        exportFailureOf(
          const XlsxExportException(XlsxExportProblem.anchorBefore1900, 'x'),
        ),
        ExportFailure.anchorBeforeExcelStart,
      );
    });

    test('any other value the file cannot hold is unsupported', () {
      for (final p in XlsxExportProblem.values) {
        if (p == XlsxExportProblem.anchorBefore1900) continue;
        expect(
          exportFailureOf(XlsxExportException(p, 'x')),
          ExportFailure.unsupported,
        );
      }
    });

    test('anything else, an ArgumentError included, is unexpected', () {
      expect(exportFailureOf(ArgumentError('x')), ExportFailure.unexpected);
      expect(exportFailureOf(StateError('x')), ExportFailure.unexpected);
      expect(exportFailureOf(Exception('x')), ExportFailure.unexpected);
    });
  });
}
