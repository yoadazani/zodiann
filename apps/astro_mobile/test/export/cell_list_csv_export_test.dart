// ZOD-XLS-014: the Square cell-list CSV export run: the file, its name and the
// toast flow it shares with the Excel and degree-crossings exports (EX-6).
import 'dart:async';
import 'dart:convert';

import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/shared_ui.dart';

final _now = DateTime.utc(2026, 12, 28, 10, 30);
final _zone = FixedOffsetTimeZone(120);
final _l = lookupZodiannLocalizations(const Locale('en'));
final _lHe = lookupZodiannLocalizations(const Locale('he'));

class _Builds {
  final inputs = <SquareSheetInput>[];
  final texts = <CellListText>[];
  Completer<Uint8List>? gate;

  Future<Uint8List> call(SquareSheetInput input, {required CellListText text}) {
    inputs.add(input);
    texts.add(text);
    return gate?.future ?? Future.value(Uint8List.fromList([1, 2, 3]));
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
  _Setup({
    SquareMode mode = SquareMode.dates,
    int size = 17,
    bool realBuilder = false,
  }) {
    container = ProviderContainer(
      overrides: [
        squareClockProvider.overrideWithValue(() => _now),
        squareTimeZoneProvider.overrideWithValue(_zone),
        if (!realBuilder)
          cellListCsvBuilderProvider.overrideWithValue(builds.call),
        exportBuilderProvider.overrideWithValue(
          (input, {required exportedAt, required text}) async => Uint8List(1),
        ),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
    );
    container.read(squareStateProvider.notifier)
      ..setMode(mode)
      ..setSize(size);
  }

  late final ProviderContainer container;
  final builds = _Builds();
  final delivery = _Delivery();

  Future<void> run([ZodiannLocalizations? l]) =>
      container.read(exportControllerProvider.notifier).runCellListCsv(l ?? _l);

  ZodiannToastSpec get toast =>
      container.read(toastControllerProvider).entries.single.spec;
}

_Setup _setup({
  SquareMode mode = SquareMode.dates,
  int size = 17,
  bool realBuilder = false,
}) {
  final s = _Setup(mode: mode, size: size, realBuilder: realBuilder);
  addTearDown(s.container.dispose);
  return s;
}

void main() {
  test('the headers follow the language of the tap (ZOD-XLS-016)', () async {
    final he = _setup();
    await he.run(_lHe);
    expect(he.builds.texts.single.headerNumber, _lHe.xlsHeaderNumber);
    expect(he.builds.texts.single.weekdays.first, _lHe.xlsWeekdaySunday);

    final en = _setup();
    await en.run();
    expect(en.builds.texts.single.headerNumber, 'Number');
  });

  test('a Hebrew file has a Hebrew header row', () async {
    final s = _setup(mode: SquareMode.numbers, size: 3, realBuilder: true);
    await s.run(_lHe);
    final text = utf8.decode(s.delivery.saved.single.bytes);
    expect(text, contains(_lHe.xlsHeaderNumber));
    expect(text, contains(_lHe.squareDetailsRing));
    expect(text, isNot(contains('Number')));
  });

  test('hands a .csv named for the mode and size to the delivery', () async {
    final s = _setup(mode: SquareMode.dates, size: 17);
    await s.run();
    expect(
      s.delivery.saved.single.name,
      ['gann-square-of-nine_dates_17x17_cell-list.csv'].single,
    );
    expect(s.delivery.saved.single.bytes, [1, 2, 3]);
  });

  test('every mode and size gives its own name', () async {
    final names = <String>[];
    for (final (mode, size) in [
      (SquareMode.numbers, 9),
      (SquareMode.datetime, 61),
    ]) {
      final s = _setup(mode: mode, size: size);
      await s.run();
      names.add(s.delivery.saved.single.name);
    }
    expect(names, [
      'gann-square-of-nine_numbers_9x9_cell-list.csv',
      'gann-square-of-nine_datetime_61x61_cell-list.csv',
    ]);
  });

  test('the builder gets the current square as its input', () async {
    final s = _setup(mode: SquareMode.numbers, size: 9);
    await s.run();
    final input = s.builds.inputs.single;
    expect(input.mode, SquareMode.numbers);
    expect(input.size, 9);
    expect(input.anchor, 1);
  });

  test('the toast goes preparing, then saved with Share', () async {
    final s = _setup();
    s.builds.gate = Completer();
    final done = s.run();
    await pumpEventQueue();

    expect(s.toast.kind, ZodiannToastKind.progress);
    expect(
      s.toast.message,
      'Preparing gann-square-of-nine_dates_17x17_cell-list.csv',
    );
    expect(s.container.read(exportControllerProvider), isTrue);

    s.builds.gate!.complete(Uint8List(1));
    await done;

    expect(s.toast.kind, ZodiannToastKind.saved);
    expect(s.container.read(exportControllerProvider), isFalse);
  });

  test('a refused input shows the existing error toast and frees it', () async {
    final s = _setup();
    // The anchor is before 1900-01-01: the same refusal as the Excel export.
    s.container
        .read(squareStateProvider.notifier)
        .setAnchor(OffsetDateTime(DateTime.utc(1850), 0));
    await s.run();

    expect(s.builds.inputs, isEmpty);
    expect(s.delivery.saved, isEmpty);
    expect(s.toast.kind, ZodiannToastKind.error);
    expect(s.toast.message, _l.exportErrorAnchorBefore1900);
    expect(s.container.read(exportControllerProvider), isFalse);
  });

  test('a failing build shows the unexpected error and is reported', () async {
    final s = _setup();
    s.builds.gate = Completer();
    final reported = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = old);
    final done = s.run();
    await pumpEventQueue();
    s.builds.gate!.completeError(StateError('boom'));
    await done;

    expect(s.toast.message, _l.exportErrorUnexpected);
    expect(reported.single.exception, isA<StateError>());
    expect(s.container.read(exportControllerProvider), isFalse);
  });

  test(
    'a second export while one runs does nothing, across all three',
    () async {
      final s = _setup();
      s.builds.gate = Completer();
      final first = s.run();
      await pumpEventQueue();
      final notifier = s.container.read(exportControllerProvider.notifier);
      await notifier.run(_l);
      await s.run();

      expect(s.builds.inputs, hasLength(1));
      expect(s.delivery.saved, isEmpty);
      s.builds.gate!.complete(Uint8List(1));
      await first;
      expect(s.delivery.saved, hasLength(1));
    },
  );

  test('the Excel export still runs through its own builder', () async {
    final s = _setup();
    await s.container.read(exportControllerProvider.notifier).run(_l);
    expect(s.delivery.saved.single.name, endsWith('.xlsx'));
    expect(s.builds.inputs, isEmpty);
  });

  test(
    'the real builder gives a BOM and size squared plus one lines',
    () async {
      final s = _setup(mode: SquareMode.datetime, size: 9, realBuilder: true);
      await s.run();
      final bytes = s.delivery.saved.single.bytes;
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
      final lines = utf8.decode(bytes.sublist(3)).split('\r\n')..removeLast();
      expect(lines, hasLength(9 * 9 + 1));
      expect(lines.first, startsWith('Number,Date,Day,Time,Ring,'));
    },
  );
}
