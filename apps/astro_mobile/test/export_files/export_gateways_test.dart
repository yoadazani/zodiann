import 'dart:ui' show Rect, Size;

import 'package:astro_mobile/src/backup/backup_gateways.dart'
    show windowCentreOf;
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export_files/export_gateways.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart' show ShareResultStatus;

void main() {
  group('shareOutcomeOf (EX-7: closing the sheet is not an error)', () {
    test('a completed share is shared', () {
      expect(
        shareOutcomeOf(ShareResultStatus.success),
        ExportShareOutcome.shared,
      );
    });

    test('a dismissed sheet is dismissed', () {
      expect(
        shareOutcomeOf(ShareResultStatus.dismissed),
        ExportShareOutcome.dismissed,
      );
    });

    test('an unknown result is dismissed, so Share is armed again', () {
      expect(
        shareOutcomeOf(ShareResultStatus.unavailable),
        ExportShareOutcome.dismissed,
      );
    });
  });

  group('exportMimeType', () {
    test('an xlsx file', () {
      expect(
        exportMimeType('/t/gann-degree-crossings_20260101_20261231.xlsx'),
        xlsxMimeType,
      );
    });

    test('a png and a pdf file', () {
      expect(
        exportMimeType('/t/gann-zodiac-wheel_20261229-0905_dark.png'),
        'image/png',
      );
      expect(
        exportMimeType('/t/gann-square-of-nine_dates_9x9_light.PDF'),
        'application/pdf',
      );
    });

    test('a csv file', () {
      expect(
        exportMimeType('/t/gann-degree-crossings_20260101_20261231.CSV'),
        'text/csv',
      );
    });
  });

  test('the provider resolves without touching a platform channel', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(shareExportFileProvider), isNotNull);
  });

  group('windowCentreOf', () {
    test('no window gives no anchor', () {
      expect(windowCentreOf(null), isNull);
    });

    test('the anchor is a point at the middle of the window', () {
      expect(
        windowCentreOf(const Size(400, 800)),
        const Rect.fromLTWH(200, 400, 1, 1),
      );
    });
  });
}
