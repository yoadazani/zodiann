// ZOD-XLS-010: the export run and the toast states it drives (EX-6). The
// builder and the delivery are fakes; the toast controller is the app's own.
import 'dart:async';

import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/export_failure.dart';
import 'package:astro_mobile/src/export/xlsx_export_text.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:shared_ui/l10n/zodiann_localizations_en.dart';
import 'package:shared_ui/l10n/zodiann_localizations_he.dart';
import 'package:shared_ui/shared_ui.dart';

final _now = DateTime.utc(2026, 12, 28, 10, 30);
final _zone = FixedOffsetTimeZone(120);
final _l = lookupZodiannLocalizations(const Locale('en'));
final _lHe = lookupZodiannLocalizations(const Locale('he'));

class _Build {
  final calls = <(SquareSheetInput, DateTime)>[];
  final texts = <XlsxExportText>[];
  Completer<Uint8List>? gate;
  Object? error;

  Future<Uint8List> call(
    SquareSheetInput input, {
    required DateTime exportedAt,
    required XlsxExportText text,
  }) {
    calls.add((input, exportedAt));
    texts.add(text);
    final e = error;
    if (e != null) return Future.error(e);
    return gate?.future ?? Future.value(Uint8List.fromList([0x50, 0x4B, 1]));
  }
}

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];
  final shared = <ExportFile>[];
  Completer<ExportSaveOutcome>? saveGate;
  ExportSaveOutcome saveOutcome = ExportSaveOutcome.saved;
  Object? saveError;
  ExportShareOutcome shareOutcome = ExportShareOutcome.shared;
  Object? shareError;

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    final e = saveError;
    if (e != null) throw e;
    return saveGate?.future ?? saveOutcome;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async {
    shared.add(file);
    final e = shareError;
    if (e != null) throw e;
    return shareOutcome;
  }
}

/// Throws when the saved message is asked for: a failure inside the success
/// handling, after the file was built and saved.
class _SavedThrows extends ZodiannLocalizationsEn {
  _SavedThrows({this.errorTextThrows = false});

  /// Whether the error text throws too, so only the last resort is left.
  final bool errorTextThrows;

  @override
  String exportPreparing(String name) => 'Preparing $name';

  @override
  String exportSaved(String name) => throw StateError('no text');

  @override
  String get exportErrorUnexpected =>
      errorTextThrows ? throw StateError('no text') : 'unexpected';

  @override
  String get toastDismiss => 'Dismiss';
}

/// Records which `xls...` strings are read, to show when the export reads its
/// texts.
class _Spy extends ZodiannLocalizationsHe {
  final xlsReads = <String>[];

  @override
  String get xlsSheetSquare {
    xlsReads.add('xlsSheetSquare');
    return super.xlsSheetSquare;
  }

  @override
  String get xlsSheetCellList {
    xlsReads.add('xlsSheetCellList');
    return super.xlsSheetCellList;
  }
}

({ProviderContainer container, _Build build, _Delivery delivery}) _setup({
  SquareMode mode = SquareMode.dates,
  int size = 17,
  LocalTimeZone? zone,
}) {
  final build = _Build();
  final delivery = _Delivery();
  final container = ProviderContainer(
    overrides: [
      squareClockProvider.overrideWithValue(() => _now),
      squareTimeZoneProvider.overrideWithValue(zone ?? _zone),
      exportBuilderProvider.overrideWithValue(build.call),
      exportDeliveryProvider.overrideWithValue(delivery),
    ],
  );
  addTearDown(container.dispose);
  container.read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setSize(size);
  return (container: container, build: build, delivery: delivery);
}

List<ZodiannToastEntry> _toasts(ProviderContainer c) =>
    c.read(toastControllerProvider).entries;

ZodiannToastSpec _only(ProviderContainer c) => _toasts(c).single.spec;

Future<void> _run(ProviderContainer c, [ZodiannLocalizations? l]) =>
    c.read(exportControllerProvider.notifier).run(l ?? _l);

void main() {
  test(
    'the export is written in the language of the tap (ZOD-XLS-016)',
    () async {
      final he = _setup();
      await _run(he.container, _lHe);
      expect(he.build.texts.single.rightToLeft, isTrue);
      expect(he.build.texts.single.cellListSheetName, _lHe.xlsSheetCellList);
      expect(he.build.texts.single.squareText.hint, _lHe.xlsSquareHint);

      final en = _setup();
      await _run(en.container);
      expect(en.build.texts.single.rightToLeft, isFalse);
      expect(en.build.texts.single.cellListSheetName, 'Cell list');
    },
  );

  test('the texts are read before the first await', () async {
    final s = _setup();
    s.build.gate = Completer();
    final spy = _Spy();
    final done = _run(s.container, spy);
    // Nothing has been awaited yet: the texts are already taken.
    expect(spy.xlsReads, isNotEmpty);
    spy.xlsReads.clear();
    s.build.gate!.complete(Uint8List(1));
    await done;
    expect(spy.xlsReads, isEmpty);
    expect(s.build.texts.single.cellListSheetName, spy.xlsSheetCellList);
  });

  test(
    'a pending build shows the preparing toast with the file name',
    () async {
      final s = _setup();
      s.build.gate = Completer();
      final done = _run(s.container);
      expect(s.container.read(exportControllerProvider), isTrue);
      expect(_only(s.container).kind, ZodiannToastKind.progress);
      expect(_only(s.container).progress, isNull);
      expect(
        _only(s.container).message,
        'Preparing gann-square-of-nine_dates_17x17.xlsx',
      );
      s.build.gate!.complete(Uint8List(1));
      await done;
    },
  );

  test(
    'Hebrew: the toasts say the file name as one left-to-right unit',
    () async {
      final s = _setup();
      s.build.gate = Completer();
      final done = _run(s.container, _lHe);
      const name = 'gann-square-of-nine_dates_17x17.xlsx';
      expect(
        _only(s.container).message,
        _lHe.exportPreparing('\u2066$name\u2069'),
      );
      s.build.gate!.complete(Uint8List(1));
      await done;
      expect(_only(s.container).message, _lHe.exportSaved('\u2066$name\u2069'));
    },
  );

  test(
    'success shows the saved toast with Share and frees the button',
    () async {
      final s = _setup();
      await _run(s.container);
      final spec = _only(s.container);
      expect(spec.kind, ZodiannToastKind.saved);
      expect(spec.message, 'Saved gann-square-of-nine_dates_17x17.xlsx');
      expect(spec.actionLabel, 'Share');
      expect(spec.dismissLabel, 'Dismiss');
      expect(s.container.read(exportControllerProvider), isFalse);
      expect(
        s.delivery.saved.single.name,
        'gann-square-of-nine_dates_17x17.xlsx',
      );
      expect(s.delivery.saved.single.bytes, [0x50, 0x4B, 1]);
    },
  );

  test('a second run while one is pending starts nothing', () async {
    final s = _setup();
    s.build.gate = Completer();
    final first = _run(s.container);
    await _run(s.container);
    expect(s.build.calls, hasLength(1));
    expect(_toasts(s.container), hasLength(1));
    s.build.gate!.complete(Uint8List(1));
    await first;
  });

  for (final (mode, size) in [
    (SquareMode.numbers, 9),
    (SquareMode.dates, 17),
    (SquareMode.datetime, 5),
  ]) {
    test('the input is the one fromConfig gives for ${mode.name}', () async {
      final s = _setup(mode: mode, size: size);
      final state = s.container.read(squareStateProvider);
      await _run(s.container);
      final config = squareConfigFromState(
        state,
        id: 'export',
        name: exportFileName(mode, size),
        nowUtc: _now,
      );
      final expected = SquareSheetInput.fromConfig(config, zone: _zone);
      final (input, exportedAt) = s.build.calls.single;
      expect(input.mode, expected.mode);
      expect(input.size, expected.size);
      expect(input.anchor, expected.anchor);
      expect(input.stepHours, expected.stepHours);
      expect(exportedAt, localWallClock(_now, _zone));
    });
  }

  test('a saved file the user closed shows the canceled toast', () async {
    final s = _setup();
    s.delivery.saveOutcome = ExportSaveOutcome.canceled;
    await _run(s.container);
    final spec = _only(s.container);
    expect(spec.kind, ZodiannToastKind.canceled);
    expect(spec.message, 'Export canceled');
    expect(spec.dismissLabel, 'Dismiss');
    expect(s.container.read(exportControllerProvider), isFalse);
  });

  test(
    'an anchor before 1900 shows its own error, and the others stay generic',
    () async {
      final expected = {
        XlsxExportProblem.anchorBefore1900: _l.exportErrorAnchorBefore1900,
        XlsxExportProblem.rangeBeyondExcelMax: _l.exportErrorUnsupported,
        XlsxExportProblem.crossesFebruary1900: _l.exportErrorUnsupported,
        XlsxExportProblem.stepHoursOutOfRange: _l.exportErrorUnsupported,
      };
      for (final e in expected.entries) {
        final s = _setup();
        s.build.error = XlsxExportException(e.key, 'x');
        await _run(s.container);
        final spec = _only(s.container);
        expect(spec.kind, ZodiannToastKind.error, reason: e.key.name);
        expect(spec.message, e.value, reason: e.key.name);
        expect(spec.dismissLabel, 'Dismiss');
        expect(s.container.read(exportControllerProvider), isFalse);
      }
    },
  );

  group('an anchor before 1900 is refused before any file is built', () {
    ({ProviderContainer container, _Build build, _Delivery delivery}) refused(
      SquareMode mode,
      DateTime anchorInstant, {
      int offset = 0,
      LocalTimeZone? zone,
      int size = 5,
    }) {
      final s = _setup(mode: mode, size: size, zone: zone);
      s.container
          .read(squareStateProvider.notifier)
          .setAnchor(OffsetDateTime(anchorInstant, offset));
      return s;
    }

    for (final mode in [SquareMode.dates, SquareMode.datetime]) {
      test('${mode.name}: 1899-12-31 shows the new toast alone', () async {
        final s = refused(
          mode,
          DateTime.utc(1899, 12, 31),
          zone: FixedOffsetTimeZone(0),
        );
        await _run(s.container);
        final spec = _only(s.container);
        expect(spec.kind, ZodiannToastKind.error);
        expect(spec.message, _l.exportErrorAnchorBefore1900);
        expect(s.build.calls, isEmpty);
        expect(s.delivery.saved, isEmpty);
        expect(s.container.read(exportControllerProvider), isFalse);
        expect(_toasts(s.container), hasLength(1));
      });
    }

    test('dates: 1900-01-01 is not the 1900 refusal', () async {
      final s = refused(SquareMode.dates, DateTime.utc(1900, 1, 1));
      await _run(s.container);
      expect(s.build.calls, hasLength(1));
      expect(_only(s.container).kind, ZodiannToastKind.saved);
    });

    test('date-and-time: the local date decides, not the UTC date', () async {
      // 1900-01-01 00:10 UTC is still 1899-12-31 in a UTC-5 zone.
      final s = refused(
        SquareMode.datetime,
        DateTime.utc(1900, 1, 1, 0, 10),
        zone: FixedOffsetTimeZone(-300),
      );
      await _run(s.container);
      expect(_only(s.container).message, _l.exportErrorAnchorBefore1900);
      expect(s.build.calls, isEmpty);
    });

    test('numbers mode ignores the anchor and exports', () async {
      final s = refused(SquareMode.numbers, DateTime.utc(1850));
      await _run(s.container);
      expect(s.build.calls, hasLength(1));
      expect(_only(s.container).kind, ZodiannToastKind.saved);
    });

    test('the Hebrew toast is the Hebrew text', () async {
      final s = refused(SquareMode.dates, DateTime.utc(1850));
      await _run(s.container, _lHe);
      expect(_only(s.container).message, _lHe.exportErrorAnchorBefore1900);
      expect(
        _lHe.exportErrorAnchorBefore1900,
        isNot(_l.exportErrorAnchorBefore1900),
      );
    });
  });

  test('an unexpected failure shows its text and is reported', () async {
    final s = _setup();
    s.build.error = StateError('boom');
    final reported = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = old);
    await _run(s.container);
    expect(_only(s.container).message, _l.exportErrorUnexpected);
    expect(reported, hasLength(1));
    expect(reported.single.exception, isA<StateError>());
  });

  test('a delivery that names a full device shows the storage text', () async {
    final s = _setup();
    s.delivery.saveError = const ExportDeliveryException(
      ExportFailure.storageFull,
    );
    await _run(s.container);
    expect(_only(s.container).message, _l.exportErrorStorage);
    expect(
      _l.exportErrorStorage,
      'Export failed: not enough storage space. Free some space and try again.',
    );
  });

  test('Share offers the file once; a dismissed sheet arms it again', () async {
    final s = _setup();
    s.delivery.shareOutcome = ExportShareOutcome.dismissed;
    await _run(s.container);
    final toast = s.container.read(toastControllerProvider);
    final id = toast.entries.single.id;
    toast.fireAction(id);
    expect(toast.entries.single.actionSpent, isTrue);
    await pumpEventQueue();
    expect(s.delivery.shared, hasLength(1));
    expect(s.delivery.shared.single.name, s.delivery.saved.single.name);
    expect(toast.entries.single.actionSpent, isFalse);
    expect(toast.entries.single.spec.kind, ZodiannToastKind.saved);
  });

  test('Share leaves the action spent once the user chose a target', () async {
    final s = _setup();
    s.delivery.shareOutcome = ExportShareOutcome.shared;
    await _run(s.container);
    final toast = s.container.read(toastControllerProvider);
    toast.fireAction(toast.entries.single.id);
    await pumpEventQueue();
    expect(toast.entries.single.actionSpent, isTrue);
  });

  test('a share that throws arms the action again and is reported', () async {
    final s = _setup();
    s.delivery.shareError = StateError('no sheet');
    final reported = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = old);
    await _run(s.container);
    final toast = s.container.read(toastControllerProvider);
    toast.fireAction(toast.entries.single.id);
    await pumpEventQueue();
    expect(toast.entries.single.actionSpent, isFalse);
    expect(reported, hasLength(1));
  });

  test(
    'a change to the square while building does not change the file',
    () async {
      final s = _setup();
      s.build.gate = Completer();
      final done = _run(s.container);
      s.container.read(squareStateProvider.notifier).setSize(33);
      s.build.gate!.complete(Uint8List(1));
      await done;
      expect(s.build.calls.single.$1.size, 17);
      expect(
        s.delivery.saved.single.name,
        'gann-square-of-nine_dates_17x17.xlsx',
      );
    },
  );

  test('a container disposed during the build throws nothing and leaves no '
      'toast', () async {
    final build = _Build()..gate = Completer();
    final delivery = _Delivery();
    final container = ProviderContainer(
      overrides: [
        squareClockProvider.overrideWithValue(() => _now),
        squareTimeZoneProvider.overrideWithValue(_zone),
        exportBuilderProvider.overrideWithValue(build.call),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
    );
    final toast = container.read(toastControllerProvider);
    final done = container.read(exportControllerProvider.notifier).run(_l);
    expect(toast.entries, hasLength(1));
    container.dispose();
    build.gate!.complete(Uint8List(1));
    await done;
    expect(toast.entries, isEmpty);
    // Nothing is handed to the save step once the app is gone: a real delivery
    // would leave an orphan file (ZOD-XLS-011).
    expect(delivery.saved, isEmpty);
  });

  test(
    'a failure inside the success handling still ends the preparing toast',
    () async {
      final s = _setup();
      final reported = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = old);
      await _run(s.container, _SavedThrows());
      final spec = _only(s.container);
      expect(spec.kind, ZodiannToastKind.error);
      expect(s.container.read(exportControllerProvider), isFalse);
    },
  );

  test(
    'when even the error text fails the preparing toast is removed',
    () async {
      final s = _setup();
      final old = FlutterError.onError;
      FlutterError.onError = (_) {};
      addTearDown(() => FlutterError.onError = old);
      await _run(s.container, _SavedThrows(errorTextThrows: true));
      expect(_toasts(s.container), isEmpty);
      expect(s.container.read(exportControllerProvider), isFalse);
    },
  );

  test(
    'a saved toast the user dismissed does not block the next export',
    () async {
      final s = _setup();
      await _run(s.container);
      final toast = s.container.read(toastControllerProvider);
      toast.dismissByUser(toast.entries.single.id);
      expect(toast.entries, isEmpty);
      await _run(s.container);
      expect(s.build.calls, hasLength(2));
      expect(_only(s.container).kind, ZodiannToastKind.saved);
    },
  );

  test('no progress toast remains after any path', () async {
    for (final prepare in <void Function(_Build, _Delivery)>[
      (b, d) {},
      (b, d) => d.saveOutcome = ExportSaveOutcome.canceled,
      (b, d) => b.error = StateError('x'),
      (b, d) => d.saveError = StateError('x'),
    ]) {
      final s = _setup();
      prepare(s.build, s.delivery);
      final old = FlutterError.onError;
      FlutterError.onError = (_) {};
      await _run(s.container);
      FlutterError.onError = old;
      expect(
        _toasts(s.container)
            .where((e) => e.spec.kind == ZodiannToastKind.progress),
        isEmpty,
      );
      expect(s.container.read(exportControllerProvider), isFalse);
    }
  });
}
