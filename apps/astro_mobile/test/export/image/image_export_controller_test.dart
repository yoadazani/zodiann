// ZOD-XLS-015: the image export run: the file name, what the renderer is asked
// for, and the toast flow it shares with the other exports (EX-6).
import 'dart:async';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:feature_square/feature_square.dart'
    show squareClockProvider, squareStateProvider, squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show
        wheelClockProvider,
        wheelEphemerisProvider,
        wheelStateProvider,
        wheelTimeZoneProvider;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';

final _now = DateTime.utc(2026, 12, 29, 7, 5);
final _zone = FixedOffsetTimeZone(120);
final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(EclipticPosition(longitude: 0, speed: 1));

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

class _Renders {
  final calls =
      <
        ({
          ImageExportTarget target,
          ExportImageTheme theme,
          ImageExportFormat format,
          Locale locale,
        })
      >[];
  Completer<Uint8List>? gate;
  Object? error;

  Future<Uint8List> call({
    required ImageExportTarget target,
    required ExportImageTheme theme,
    required ImageExportFormat format,
    required ProviderContainer container,
    required Locale locale,
    required view,
  }) {
    calls.add((target: target, theme: theme, format: format, locale: locale));
    if (error != null) return Future.error(error!);
    return gate?.future ?? Future.value(Uint8List.fromList([9, 8, 7]));
  }
}

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

class _Setup {
  _Setup() {
    container = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => _now),
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelTimeZoneProvider.overrideWithValue(_zone),
        squareClockProvider.overrideWithValue(() => _now),
        squareTimeZoneProvider.overrideWithValue(_zone),
        imageRendererProvider.overrideWithValue(renders.call),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
    );
  }

  late final ProviderContainer container;
  final renders = _Renders();
  final delivery = _Delivery();

  Future<void> run(
    ImageExportTarget target,
    ExportImageTheme theme,
    ImageExportFormat format, {
    ZodiannLocalizations? l,
  }) => container
      .read(exportControllerProvider.notifier)
      .runImage(l ?? _en, target, theme, format);

  ZodiannToastSpec get toast =>
      container.read(toastControllerProvider).entries.single.spec;
}

_Setup _setup() {
  final s = _Setup();
  addTearDown(s.container.dispose);
  return s;
}

void main() {
  test('the wheel image is named for the moment in the screen zone', () async {
    final s = _setup();
    await s.run(
      ImageExportTarget.wheel,
      ExportImageTheme.dark,
      ImageExportFormat.png,
    );
    final moment = s.container.read(wheelStateProvider).moment;
    final expected = wheelImageFileName(
      localWallClock(moment, _zone),
      ExportImageTheme.dark,
      ImageExportFormat.png,
    );
    expect(s.delivery.saved.single.name, expected);
    expect(expected, startsWith('gann-zodiac-wheel_20261229-'));
    expect(s.delivery.saved.single.bytes, [9, 8, 7]);
  });

  test('the square image is named for the mode, size and theme', () async {
    final s = _setup();
    s.container.read(squareStateProvider.notifier)
      ..setMode(SquareMode.dates)
      ..setSize(17);
    await s.run(
      ImageExportTarget.square,
      ExportImageTheme.light,
      ImageExportFormat.pdf,
    );
    expect(
      s.delivery.saved.single.name,
      'gann-square-of-nine_dates_17x17_light.pdf',
    );
  });

  test(
    'the renderer is asked for the chosen target, theme and format',
    () async {
      final s = _setup();
      await s.run(
        ImageExportTarget.square,
        ExportImageTheme.light,
        ImageExportFormat.png,
        l: _he,
      );
      final call = s.renders.calls.single;
      expect(call.target, ImageExportTarget.square);
      expect(call.theme, ExportImageTheme.light);
      expect(call.format, ImageExportFormat.png);
      expect(call.locale.languageCode, 'he');
    },
  );

  test('shows preparing with the name, then saved with Share', () async {
    final s = _setup();
    final gate = s.renders.gate = Completer<Uint8List>();
    final run = s.run(
      ImageExportTarget.wheel,
      ExportImageTheme.dark,
      ImageExportFormat.png,
    );
    await pumpEventQueue();
    expect(s.container.read(exportControllerProvider), isTrue);
    expect(s.toast.message, contains('gann-zodiac-wheel_'));
    gate.complete(Uint8List(1));
    await run;
    expect(s.container.read(exportControllerProvider), isFalse);
    expect(s.toast.message, contains('gann-zodiac-wheel_'));
    expect(s.toast.actionLabel, _en.exportShare);
  });

  test('does nothing while another export runs', () async {
    final s = _setup();
    s.renders.gate = Completer<Uint8List>();
    final first = s.run(
      ImageExportTarget.wheel,
      ExportImageTheme.dark,
      ImageExportFormat.png,
    );
    await pumpEventQueue();
    await s.run(
      ImageExportTarget.square,
      ExportImageTheme.light,
      ImageExportFormat.pdf,
    );
    expect(s.renders.calls, hasLength(1));
    s.renders.gate!.complete(Uint8List(1));
    await first;
  });

  test(
    'a renderer that fails ends as the error toast, with nothing saved',
    () async {
      final s = _setup();
      s.renders.error = StateError('render failed');
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = previous);
      await s.run(
        ImageExportTarget.wheel,
        ExportImageTheme.light,
        ImageExportFormat.pdf,
      );
      expect(s.delivery.saved, isEmpty);
      expect(s.toast.message, _en.exportErrorUnexpected);
      expect(reported, hasLength(1));
      expect(s.container.read(exportControllerProvider), isFalse);
    },
  );
}
