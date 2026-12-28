// ZOD-XLS-011: the real file delivery under the export controller, with only
// the share sheet faked (EX-6, EX-7): a dismissed or unknown share sheet is not
// an error and arms the Share action again.
import 'dart:io';
import 'dart:typed_data';

import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export_files/export_directory.dart';
import 'package:astro_mobile/src/export_files/export_gateways.dart';
import 'package:astro_mobile/src/export_files/file_export_delivery.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:share_plus/share_plus.dart' show ShareResultStatus;
import 'package:shared_ui/shared_ui.dart';

final _l = lookupZodiannLocalizations(const Locale('en'));

void main() {
  late Directory temp;
  late ProviderContainer container;
  final shared = <File>[];
  late Future<ExportShareOutcome> Function(File) onShare;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('zod_xls011_');
    shared.clear();
    onShare = (file) async => ExportShareOutcome.dismissed;
    container = ProviderContainer(
      overrides: [
        squareClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 28, 10),
        ),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        exportBuilderProvider.overrideWithValue(
          (input, {required exportedAt}) async =>
              Uint8List.fromList([0x50, 0x4B, 3, 4]),
        ),
        exportDirectoryProvider.overrideWithValue(
          () async => Directory('${temp.path}${Platform.pathSeparator}e'),
        ),
        shareExportFileProvider.overrideWithValue((file) {
          shared.add(file);
          return onShare(file);
        }),
        exportDeliveryProvider.overrideWith(
          (ref) => ref.watch(fileExportDeliveryProvider),
        ),
      ],
    );
    addTearDown(container.dispose);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue);
  }

  Future<ZodiannToastController> exportAndShare() async {
    await container.read(exportControllerProvider.notifier).run(_l);
    final toast = container.read(toastControllerProvider);
    expect(toast.entries.single.spec.kind, ZodiannToastKind.saved);
    toast.fireAction(toast.entries.single.id);
    await until(() => shared.isNotEmpty);
    return toast;
  }

  test('the file is written and handed to the sheet, which closes: no '
      'error, and Share is armed again', () async {
    final toast = await exportAndShare();
    await until(() => !toast.entries.single.actionSpent);
    expect(toast.entries.single.spec.kind, ZodiannToastKind.saved);
    expect(shared.single.readAsBytesSync(), [0x50, 0x4B, 3, 4]);
    expect(
      shared.single.uri.pathSegments.last,
      startsWith('gann-square-of-nine_'),
    );
  });

  test('a target chosen leaves the action spent', () async {
    onShare = (file) async => ExportShareOutcome.shared;
    final toast = await exportAndShare();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(toast.entries.single.actionSpent, isTrue);
  });

  test('a share_plus result the platform cannot report is not an error', () {
    expect(
      shareOutcomeOf(ShareResultStatus.unavailable),
      ExportShareOutcome.dismissed,
    );
  });

  test('a share that throws arms the action again and is reported', () async {
    onShare = (file) async => throw StateError('no sheet');
    final reported = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = old);
    final toast = await exportAndShare();
    await until(() => !toast.entries.single.actionSpent);
    expect(reported, hasLength(1));
    expect(toast.entries.single.spec.kind, ZodiannToastKind.saved);
  });
}
