import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../backup/backup_gateways.dart' show shareSheetAnchor;
import '../export/export_delivery.dart' show ExportShareOutcome;

/// The MIME type of an `.xlsx` file.
const String xlsxMimeType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// The MIME type of a `.csv` file.
const String csvMimeType = 'text/csv';

/// The MIME type of a `.png` file.
const String pngMimeType = 'image/png';

/// The MIME type of a `.pdf` file.
const String pdfMimeType = 'application/pdf';

/// The MIME type of the export file at [path], from its extension: `.csv` is
/// [csvMimeType], `.png` [pngMimeType], `.pdf` [pdfMimeType], anything else (an
/// `.xlsx`) is [xlsxMimeType].
String exportMimeType(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.csv')) return csvMimeType;
  if (lower.endsWith('.png')) return pngMimeType;
  if (lower.endsWith('.pdf')) return pdfMimeType;
  return xlsxMimeType;
}

/// The outcome the export reports for what `share_plus` [status] says (EX-7).
///
/// None of them is an error. A result the platform cannot report
/// ([ShareResultStatus.unavailable]) counts as dismissed, so the Share action
/// is armed again and the app never claims a share that may not have happened:
/// [ExportShareOutcome.dismissed] can also mean "result unknown".
ExportShareOutcome shareOutcomeOf(ShareResultStatus status) => switch (status) {
  ShareResultStatus.success => ExportShareOutcome.shared,
  ShareResultStatus.dismissed ||
  ShareResultStatus.unavailable => ExportShareOutcome.dismissed,
};

/// Opens the system share sheet for an export file and completes when the sheet
/// is closed (ZOD-XLS-011). The only place the app talks to `share_plus` for
/// exports; tests override it.
final Provider<Future<ExportShareOutcome> Function(File file)>
shareExportFileProvider =
    Provider<Future<ExportShareOutcome> Function(File file)>(
      (ref) => (file) async {
        final result = await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: exportMimeType(file.path))],
            sharePositionOrigin: shareSheetAnchor(),
          ),
        );
        return shareOutcomeOf(result.status);
      },
    );
