import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZLibDecoder;
import 'package:shared_export_xlsx/shared_export_xlsx.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _rgba(int w, int h, {int alpha = 255}) {
  final out = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    out[i * 4] = i % 251;
    out[i * 4 + 1] = (i * 3) % 251;
    out[i * 4 + 2] = (i * 7) % 251;
    out[i * 4 + 3] = alpha;
  }
  return out;
}

String _latin(Uint8List b) => latin1.decode(b);

void main() {
  final rgba = _rgba(5, 3);
  final pdf = buildImagePdf(
    widthPx: 5,
    heightPx: 3,
    rgba: rgba,
    pageWidthPt: 200.5,
    pageHeightPt: 120,
  );
  final text = _latin(pdf);

  test('has the PDF header and trailer', () {
    expect(text, startsWith('%PDF-1.4'));
    expect(text.trimRight(), endsWith('%%EOF'));
  });

  test('is one page of the given size', () {
    expect(RegExp(r'/Type\s*/Page(?![s\w])').allMatches(text), hasLength(1));
    expect(RegExp(r'/Type\s*/Pages').allMatches(text), hasLength(1));
    expect(text, contains('/Count 1'));
    expect(text, contains('/MediaBox [0 0 200.5 120]'));
  });

  test('embeds the image as flate RGB of the right size', () {
    expect(text, contains('/Subtype /Image'));
    expect(text, contains('/Width 5'));
    expect(text, contains('/Height 3'));
    expect(text, contains('/ColorSpace /DeviceRGB'));
    expect(text, contains('/BitsPerComponent 8'));
    expect(text, contains('/Filter /FlateDecode'));
    final length = int.parse(
      RegExp(
        r'/Subtype /Image[^>]*?/Length (\d+)',
        dotAll: true,
      ).firstMatch(text)!.group(1)!,
    );
    final start = text.indexOf('stream\n', text.indexOf('/Subtype /Image')) + 7;
    final raw = const ZLibDecoder().decodeBytes(
      pdf.sublist(start, start + length),
    );
    // /Length is exact: the stream's end keyword follows its last byte.
    expect(text.substring(start + length), startsWith('\nendstream'));
    expect(raw, hasLength(5 * 3 * 3));
    for (var i = 0; i < 15; i++) {
      expect(raw[i * 3], rgba[i * 4]);
      expect(raw[i * 3 + 1], rgba[i * 4 + 1]);
      expect(raw[i * 3 + 2], rgba[i * 4 + 2]);
    }
  });

  test('composites a translucent pixel on white', () {
    final one = Uint8List.fromList([0, 0, 0, 128]);
    final out = buildImagePdf(
      widthPx: 1,
      heightPx: 1,
      rgba: one,
      pageWidthPt: 10,
      pageHeightPt: 10,
    );
    final s = _latin(out);
    final length = int.parse(
      RegExp(
        r'/Subtype /Image[^>]*?/Length (\d+)',
        dotAll: true,
      ).firstMatch(s)!.group(1)!,
    );
    final start = s.indexOf('stream\n', s.indexOf('/Subtype /Image')) + 7;
    final raw = const ZLibDecoder().decodeBytes(
      out.sublist(start, start + length),
    );
    // 255 * (1 - 128/255) = 127, within rounding.
    expect(raw[0], inInclusiveRange(126, 128));
  });

  test('the cross-reference table points at every object', () {
    final xref = text.indexOf('\nxref\n') + 1;
    expect(
      int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!),
      xref,
    );
    final lines = text.substring(xref).split('\n');
    final count = int.parse(lines[1].split(' ')[1]);
    for (var n = 1; n < count; n++) {
      final offset = int.parse(lines[2 + n].substring(0, 10));
      expect(text.substring(offset), startsWith('$n 0 obj'));
    }
  });

  test('rejects an input of the wrong length', () {
    expect(
      () => buildImagePdf(
        widthPx: 2,
        heightPx: 2,
        rgba: Uint8List(3),
        pageWidthPt: 1,
        pageHeightPt: 1,
      ),
      throwsArgumentError,
    );
  });

  test('buildImagePdf leaves the caller\'s buffer as it was', () {
    // Mixed alpha, so both the opaque and the composited branch run.
    final input = _rgba(37, 23);
    for (var i = 0; i < 37 * 23; i++) {
      input[i * 4 + 3] = (i * 37) % 256;
    }
    final copy = Uint8List.fromList(input);
    buildImagePdf(
      widthPx: 37,
      heightPx: 23,
      rgba: input,
      pageWidthPt: 37,
      pageHeightPt: 23,
    );
    expect(input, copy);
  });
}
