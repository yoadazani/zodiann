/// A single-page PDF holding one image (ZOD-XLS-015).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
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
  final compressed = const ZLibEncoder().encodeBytes(_rgbOf(rgba));
  return _assemble(
    widthPx: widthPx,
    heightPx: heightPx,
    compressed: compressed,
    pageWidthPt: pageWidthPt,
    pageHeightPt: pageHeightPt,
  );
}

/// The 8-bit RGB of straight [rgba] pixels, composited on white.
Uint8List _rgbOf(Uint8List rgba) {
  final rgb = Uint8List(rgba.length ~/ 4 * 3);
  _rgbInto(rgba, rgb, 0);
  return rgb;
}

/// [_rgbOf] written into [rgb] from byte [at].
void _rgbInto(Uint8List rgba, Uint8List rgb, int at) {
  for (var i = 0, o = at; i < rgba.length; i += 4, o += 3) {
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
}

/// The PDF around an image whose deflated RGB is [compressed].
Uint8List _assemble({
  required int widthPx,
  required int heightPx,
  required Uint8List compressed,
  required double pageWidthPt,
  required double pageHeightPt,
}) {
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

/// A PDF like [buildImagePdf]'s, built from bands of rows so that the whole
/// bitmap is never held at once (a 61 by 61 square is 4,000 by 4,000 pixels, 65
/// megabytes of RGBA).
///
/// [readBand] returns the straight RGBA pixels of [rows] rows from row [top]:
/// `rows * widthPx * 4` bytes, for consecutive bands of at most [bandRows]
/// rows, top to bottom, each asked for once. The bands are sent to a separate
/// isolate (ARCH-1), which composites each on white into one RGB buffer (three
/// quarters of the RGBA bitmap's size, and the only whole-image buffer there
/// is), deflates it at the end and builds the file; at most two bands are in
/// flight. The result is [buildImagePdf]'s, byte for byte.
///
/// Throws [ArgumentError] for a size that is not positive or a band of the
/// wrong length, and what [readBand] throws.
Future<Uint8List> imagePdfBytesFromBands({
  required int widthPx,
  required int heightPx,
  required double pageWidthPt,
  required double pageHeightPt,
  required Future<Uint8List> Function(int top, int rows) readBand,
  int bandRows = 128,
}) async {
  if (widthPx <= 0 || heightPx <= 0 || bandRows <= 0) {
    throw ArgumentError('the image and band sizes must be positive');
  }
  if (!(pageWidthPt > 0 && pageHeightPt > 0)) {
    throw ArgumentError('the page size must be positive');
  }
  final inbox = ReceivePort();
  final events = StreamIterator<Object?>(inbox);
  Isolate? worker;
  try {
    worker = await Isolate.spawn(
      _bandWorker,
      _BandJob(
        reply: inbox.sendPort,
        widthPx: widthPx,
        heightPx: heightPx,
        pageWidthPt: pageWidthPt,
        pageHeightPt: pageHeightPt,
      ),
      onError: inbox.sendPort,
      onExit: inbox.sendPort,
    );
    Future<Object?> next() async {
      if (!await events.moveNext()) throw StateError('the PDF worker closed');
      final message = events.current;
      if (message is String || message is List || message == null) {
        throw StateError('the PDF worker failed: $message');
      }
      return message;
    }

    final toWorker = await next() as SendPort;
    var inFlight = 0;
    for (var top = 0; top < heightPx; top += bandRows) {
      final rows = math.min(bandRows, heightPx - top);
      final band = await readBand(top, rows);
      if (band.length != rows * widthPx * 4) {
        throw ArgumentError.value(
          band.length,
          'band',
          'must be rows * widthPx * 4 = ${rows * widthPx * 4} bytes',
        );
      }
      toWorker.send(TransferableTypedData.fromList([band]));
      inFlight++;
      while (inFlight > 1) {
        await next();
        inFlight--;
      }
    }
    while (inFlight > 0) {
      await next();
      inFlight--;
    }
    toWorker.send(true);
    final result = await next();
    return (result as TransferableTypedData).materialize().asUint8List();
  } finally {
    worker?.kill(priority: Isolate.immediate);
    await events.cancel();
    inbox.close();
  }
}

class _BandJob {
  const _BandJob({
    required this.reply,
    required this.widthPx,
    required this.heightPx,
    required this.pageWidthPt,
    required this.pageHeightPt,
  });

  final SendPort reply;
  final int widthPx;
  final int heightPx;
  final double pageWidthPt;
  final double pageHeightPt;
}

/// The worker isolate: sends its inbox, answers each band with 1 once it is
/// converted into the RGB buffer, and, at the end, the finished file. A failure is sent as text.
void _bandWorker(_BandJob job) {
  final inbox = ReceivePort();
  late final Uint8List rgb;
  var at = 0;
  job.reply.send(inbox.sendPort);
  inbox.listen((Object? message) {
    try {
      if (message is TransferableTypedData) {
        // Allocated by the first band, so a job that fails to start costs none.
        if (at == 0) rgb = Uint8List(job.widthPx * job.heightPx * 3);
        final band = message.materialize().asUint8List();
        _rgbInto(band, rgb, at);
        at += band.length ~/ 4 * 3;
        job.reply.send(1);
      } else {
        final pdf = _assemble(
          widthPx: job.widthPx,
          heightPx: job.heightPx,
          compressed: const ZLibEncoder().encodeBytes(rgb),
          pageWidthPt: job.pageWidthPt,
          pageHeightPt: job.pageHeightPt,
        );
        job.reply.send(TransferableTypedData.fromList([pdf]));
        inbox.close();
      }
    } on Object catch (error) {
      job.reply.send('$error');
      inbox.close();
    }
  });
}

/// A number as PDF text: whole numbers without a fraction.
String _pt(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();
