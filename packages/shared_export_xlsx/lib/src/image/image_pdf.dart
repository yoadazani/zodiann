/// A single-page PDF holding one image (ZOD-XLS-015).
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZLibEncoder;

/// A PDF of one page, [pageWidthPt] by [pageHeightPt] points, filled by the
/// image of [rgba] (straight RGBA, [widthPx] by [heightPx], row by row).
///
/// The image is stored as 8-bit RGB, deflate compressed. A pixel that is not
/// opaque is composited on white, so a translucent image still prints as the
/// user saw it. Throws [ArgumentError] when [rgba] is not exactly
/// `widthPx * heightPx * 4` bytes, or a size is not positive.
Uint8List buildImagePdf({
  required int widthPx,
  required int heightPx,
  required Uint8List rgba,
  required double pageWidthPt,
  required double pageHeightPt,
}) {
  if (widthPx <= 0 || heightPx <= 0) {
    throw ArgumentError('the image size must be positive');
  }
  if (!(pageWidthPt > 0 && pageHeightPt > 0)) {
    throw ArgumentError('the page size must be positive');
  }
  if (rgba.length != widthPx * heightPx * 4) {
    throw ArgumentError.value(
      rgba.length,
      'rgba',
      'must be widthPx * heightPx * 4 = ${widthPx * heightPx * 4} bytes',
    );
  }
  final rgb = Uint8List(widthPx * heightPx * 3);
  for (var i = 0, o = 0; i < rgba.length; i += 4, o += 3) {
    final a = rgba[i + 3];
    if (a == 255) {
      rgb[o] = rgba[i];
      rgb[o + 1] = rgba[i + 1];
      rgb[o + 2] = rgba[i + 2];
    } else {
      for (var c = 0; c < 3; c++) {
        rgb[o + c] = (rgba[i + c] * a + 255 * (255 - a) + 127) ~/ 255;
      }
    }
  }
  final compressed = const ZLibEncoder().encodeBytes(rgb);

  final w = _pt(pageWidthPt);
  final h = _pt(pageHeightPt);
  final content = latin1.encode('q $w 0 0 $h 0 0 cm /Im0 Do Q');

  final out = BytesBuilder(copy: false);
  final offsets = <int>[];
  void write(String s) => out.add(latin1.encode(s));
  void object(String dict, [Uint8List? stream]) {
    offsets.add(out.length);
    write('${offsets.length} 0 obj\n$dict\n');
    if (stream != null) {
      write('stream\n');
      out.add(stream);
      write('\nendstream\n');
    }
    write('endobj\n');
  }

  write('%PDF-1.4\n');
  object('<< /Type /Catalog /Pages 2 0 R >>');
  object('<< /Type /Pages /Kids [3 0 R] /Count 1 >>');
  object(
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $w $h] '
    '/Resources << /XObject << /Im0 5 0 R >> >> /Contents 4 0 R >>',
  );
  object('<< /Length ${content.length} >>', content);
  object(
    '<< /Type /XObject /Subtype /Image /Width $widthPx /Height $heightPx '
    '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
    '/Length ${compressed.length} >>',
    compressed,
  );

  final xref = out.length;
  write('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  write(
    'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  return out.takeBytes();
}

/// [buildImagePdf] on a separate isolate (ARCH-1): the compression of a large
/// image does not run on the UI isolate. Every argument is plain data. The
/// build cannot be stopped; it throws what [buildImagePdf] throws.
Future<Uint8List> imagePdfBytes({
  required int widthPx,
  required int heightPx,
  required Uint8List rgba,
  required double pageWidthPt,
  required double pageHeightPt,
}) {
  final sent = TransferableTypedData.fromList([rgba]);
  return Isolate.run(
    () => buildImagePdf(
      widthPx: widthPx,
      heightPx: heightPx,
      rgba: sent.materialize().asUint8List(),
      pageWidthPt: pageWidthPt,
      pageHeightPt: pageHeightPt,
    ),
  );
}

/// A number as PDF text: whole numbers without a fraction.
String _pt(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();
