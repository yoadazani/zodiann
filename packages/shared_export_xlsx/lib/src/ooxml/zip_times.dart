import 'dart:typed_data';

/// DOS time `12:00:00` (`hour << 11 | minute << 5 | second / 2`).
const zipFixedDosTime = 12 << 11;

/// DOS date `2026-01-01` (`(year - 1980) << 9 | month << 5 | day`).
const zipFixedDosDate = ((2026 - 1980) << 9) | (1 << 5) | 1;

/// A copy of [zip] whose DOS time and date fields (in every local file header
/// and every central-directory entry) are [zipFixedDosTime] and
/// [zipFixedDosDate].
///
/// `archive` writes those fields from the local clock, so the same workbook
/// would differ byte for byte between hosts in different time zones. The
/// extended-timestamp field it also writes holds the instant and is already
/// constant when the entries' times are set from a UTC constant.
///
/// Throws [StateError] when [zip] has no end-of-central-directory record or
/// its directory does not point at local headers. ZIP64 is not supported (an
/// export is far below 4 GiB).
Uint8List normalizeZipDosTimes(Uint8List zip) {
  final out = Uint8List.fromList(zip);
  final d = ByteData.sublistView(out);
  var eocd = out.length - 22;
  while (eocd >= 0 && d.getUint32(eocd, Endian.little) != 0x06054b50) {
    eocd--;
  }
  if (eocd < 0) {
    throw StateError('not a ZIP file: no end-of-central-directory record');
  }
  final count = d.getUint16(eocd + 10, Endian.little);
  var p = d.getUint32(eocd + 16, Endian.little);
  for (var i = 0; i < count; i++) {
    if (p + 46 > out.length || d.getUint32(p, Endian.little) != 0x02014b50) {
      throw StateError('bad central directory entry $i');
    }
    d.setUint16(p + 12, zipFixedDosTime, Endian.little);
    d.setUint16(p + 14, zipFixedDosDate, Endian.little);
    final local = d.getUint32(p + 42, Endian.little);
    if (local + 30 > out.length ||
        d.getUint32(local, Endian.little) != 0x04034b50) {
      throw StateError('bad local header for entry $i');
    }
    d.setUint16(local + 10, zipFixedDosTime, Endian.little);
    d.setUint16(local + 12, zipFixedDosDate, Endian.little);
    p +=
        46 +
        d.getUint16(p + 28, Endian.little) +
        d.getUint16(p + 30, Endian.little) +
        d.getUint16(p + 32, Endian.little);
  }
  return out;
}
