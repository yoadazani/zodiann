// ZOD-XLS-015: the PDF built from bands of rows, so that the whole bitmap of a
// large image never has to be held at once.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZLibDecoder;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

Uint8List _rgba(int w, int h) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    out[i * 4] = i % 251;
    out[i * 4 + 1] = (i * 3) % 251;
    out[i * 4 + 2] = (i * 7) % 251;
    // Mixed alpha, so both the opaque and the composited branch run.
    out[i * 4 + 3] = (i * 37) % 256;
  }
  return out;
}

/// The rows of [rgba] ([w] pixels wide), as a band reader that records its calls.
class _Reader {
  _Reader(this.rgba, this.w);

  final Uint8List rgba;
  final int w;
  final calls = <(int, int)>[];

  Future<Uint8List> call(int top, int rows) async {
    calls.add((top, rows));
    return Uint8List.sublistView(rgba, top * w * 4, (top + rows) * w * 4);
  }
}

/// The page's image, inflated, and the bytes after the stream.
({Uint8List raw, String text}) _image(Uint8List pdf) {
  final text = latin1.decode(pdf);
  final length = int.parse(
    RegExp(
      r'/Subtype /Image[^>]*?/Length (\d+)',
      dotAll: true,
    ).firstMatch(text)!.group(1)!,
  );
  final start = text.indexOf('stream\n', text.indexOf('/Subtype /Image')) + 7;
  expect(text.substring(start + length), startsWith('\nendstream'));
  return (
    raw: Uint8List.fromList(
      const ZLibDecoder().decodeBytes(pdf.sublist(start, start + length)),
    ),
    text: text,
  );
}

void main() {
  const w = 37;
  const h = 23;
  final rgba = _rgba(w, h);
  Uint8List reference() => _image(
    buildImagePdf(
      widthPx: w,
      heightPx: h,
      rgba: rgba,
      pageWidthPt: 37,
      pageHeightPt: 23,
    ),
  ).raw;

  for (final rows in [1, 5, 22, 23, 100]) {
    test(
      'bands of $rows rows give the same pixels as the whole image',
      () async {
        final reader = _Reader(rgba, w);
        final pdf = await imagePdfBytesFromBands(
          widthPx: w,
          heightPx: h,
          pageWidthPt: 37,
          pageHeightPt: 23,
          readBand: reader.call,
          bandRows: rows,
        );
        expect(_image(pdf).raw, reference());
      },
    );
  }

  test(
    'every row is read once, in order, in bands of at most bandRows',
    () async {
      final reader = _Reader(rgba, w);
      await imagePdfBytesFromBands(
        widthPx: w,
        heightPx: h,
        pageWidthPt: 37,
        pageHeightPt: 23,
        readBand: reader.call,
        bandRows: 5,
      );
      expect(reader.calls, [(0, 5), (5, 5), (10, 5), (15, 5), (20, 3)]);
    },
  );

  test(
    'is one page of the given size with a valid cross-reference table',
    () async {
      final pdf = await imagePdfBytesFromBands(
        widthPx: w,
        heightPx: h,
        pageWidthPt: 200.5,
        pageHeightPt: 120,
        readBand: _Reader(rgba, w).call,
        bandRows: 8,
      );
      final text = latin1.decode(pdf);
      expect(text, startsWith('%PDF-1.4\n'));
      expect(text.trimRight(), endsWith('%%EOF'));
      expect(text, contains('/MediaBox [0 0 200.5 120]'));
      expect(text, contains('/Count 1'));
      expect(text, contains('/Width $w'));
      expect(text, contains('/Height $h'));
      final xref = text.indexOf('\nxref\n') + 1;
      expect(
        int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!),
        xref,
      );
      final lines = text.substring(xref).split('\n');
      final count = int.parse(lines[1].split(' ')[1]);
      expect(count, 6);
      for (var n = 1; n < count; n++) {
        final offset = int.parse(lines[2 + n].substring(0, 10));
        expect(text.substring(offset), startsWith('$n 0 obj'));
      }
    },
  );

  test('a larger image goes through many bands', () async {
    const bigW = 640;
    const bigH = 480;
    final big = _rgba(bigW, bigH);
    final pdf = await imagePdfBytesFromBands(
      widthPx: bigW,
      heightPx: bigH,
      pageWidthPt: 320,
      pageHeightPt: 240,
      readBand: _Reader(big, bigW).call,
      bandRows: 16,
    );
    final whole = _image(
      buildImagePdf(
        widthPx: bigW,
        heightPx: bigH,
        rgba: big,
        pageWidthPt: 320,
        pageHeightPt: 240,
      ),
    ).raw;
    expect(_image(pdf).raw, whole);
  });

  test('a band of the wrong length is an error', () async {
    await expectLater(
      imagePdfBytesFromBands(
        widthPx: w,
        heightPx: h,
        pageWidthPt: 1,
        pageHeightPt: 1,
        readBand: (top, rows) async => Uint8List(3),
        bandRows: 5,
      ),
      throwsArgumentError,
    );
  });

  test('what a band reader throws is what the caller gets', () async {
    var calls = 0;
    await expectLater(
      imagePdfBytesFromBands(
        widthPx: w,
        heightPx: h,
        pageWidthPt: 1,
        pageHeightPt: 1,
        readBand: (top, rows) async {
          if (++calls == 3) throw StateError('read failed');
          return Uint8List(rows * w * 4);
        },
        bandRows: 5,
      ),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', 'read failed'),
      ),
    );
  });

  test('rejects sizes that are not positive', () {
    Future<Uint8List> build({int width = w, int rows = 5, double page = 1}) =>
        imagePdfBytesFromBands(
          widthPx: width,
          heightPx: h,
          pageWidthPt: page,
          pageHeightPt: 1,
          readBand: _Reader(rgba, w).call,
          bandRows: rows,
        );
    expect(build(width: 0), throwsArgumentError);
    expect(build(rows: 0), throwsArgumentError);
    expect(build(page: 0), throwsArgumentError);
  });
}
