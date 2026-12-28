// ZOD-XLS-009: the export bytes are built on a background isolate (ARCH-1,
// EX-5) and are exactly the bytes the synchronous builders give.
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

final _exportedAt = DateTime.utc(2026, 12, 30, 12);

SquareSheetInput _input(SquareMode mode, int size) => SquareSheetInput(
  mode: mode,
  size: size,
  anchor: switch (mode) {
    SquareMode.numbers => 1,
    SquareMode.dates => 46383,
    SquareMode.datetime => 46383.25,
  },
);

/// Equal lengths and no differing byte; on a difference it names the first
/// index instead of printing 100 KB.
void _expectSameBytes(Uint8List actual, Uint8List expected) {
  expect(actual.length, expected.length, reason: 'length');
  for (var i = 0; i < actual.length; i++) {
    if (actual[i] != expected[i]) {
      fail('first difference at byte $i: ${actual[i]} against ${expected[i]}');
    }
  }
}

void main() {
  group('bytes equal the synchronous build', () {
    for (final mode in SquareMode.values) {
      for (final size in [9, 61]) {
        test('${mode.name} at ${size}x$size', () async {
          final input = _input(mode, size);
          final async = await buildExportBytes(input, exportedAt: _exportedAt);
          final sync = buildExportWorkbook(
            input,
            exportedAt: _exportedAt,
          ).build();
          _expectSameBytes(async, sync);
        });
      }
    }
  });

  test('texts, sheet names and direction cross the isolate', () async {
    final input = _input(SquareMode.datetime, 9);
    const square = SquareSheetText(modeLabel: 'מצב', sizeLabel: 'גודל');
    const details = DetailsSheetText(labelMode: 'מצב', labelSize: 'גודל');
    final list = CellListText(headerNumber: 'מספר', headerSquare: 'ריבוע');
    final async = await buildExportBytes(
      input,
      exportedAt: _exportedAt,
      squareText: square,
      cellListText: list,
      detailsText: details,
      squareSheetName: 'ריבוע',
      cellListSheetName: 'רשימה',
      detailsSheetName: 'פרטים',
      rightToLeft: true,
    );
    final sync = buildExportWorkbook(
      input,
      exportedAt: _exportedAt,
      squareText: square,
      cellListText: list,
      detailsText: details,
      squareSheetName: 'ריבוע',
      cellListSheetName: 'רשימה',
      detailsSheetName: 'פרטים',
      rightToLeft: true,
    ).build();
    _expectSameBytes(async, sync);
    // The texts really reached the file (not the defaults).
    final defaults = buildExportWorkbook(
      input,
      exportedAt: _exportedAt,
    ).build();
    final same =
        async.length == defaults.length &&
        Iterable<int>.generate(async.length)
            .every((i) => async[i] == defaults[i]);
    expect(same, isFalse);
  });

  test('equal sheet names throw ArgumentError, not a RemoteError', () async {
    Object? error;
    try {
      await buildExportBytes(
        _input(SquareMode.numbers, 9),
        exportedAt: _exportedAt,
        cellListSheetName: 'Square',
      );
    } on Object catch (e) {
      error = e;
    }
    expect(error, isA<ArgumentError>());
    expect(error, isNot(isA<RemoteError>()));
  });

  test('the interface isolate keeps running during a 61x61 export', () async {
    var ticks = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
      ticks++;
    });
    try {
      await buildExportBytes(
        _input(SquareMode.datetime, 61),
        exportedAt: _exportedAt,
      );
    } finally {
      timer.cancel();
    }
    // A build on this isolate would let no timer fire until it returned.
    expect(ticks, greaterThanOrEqualTo(5));
  });
}
