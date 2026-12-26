import 'dart:typed_data';

/// The DOS time and date fields of every entry, read from both the local file
/// headers and the central directory, by an independent minimal ZIP reader.
class ZipTimes {
  ZipTimes(this.central, this.local);

  /// (time, date) pairs, one per entry, from the central directory.
  final List<(int, int)> central;

  /// (time, date) pairs, one per entry, from the local file headers.
  final List<(int, int)> local;
}

ZipTimes readZipTimes(Uint8List zip) {
  final d = ByteData.sublistView(zip);
  var eocd = zip.length - 22;
  while (eocd >= 0 && d.getUint32(eocd, Endian.little) != 0x06054b50) {
    eocd--;
  }
  if (eocd < 0) throw StateError('no end-of-central-directory record');
  final count = d.getUint16(eocd + 10, Endian.little);
  var p = d.getUint32(eocd + 16, Endian.little);
  final central = <(int, int)>[];
  final local = <(int, int)>[];
  for (var i = 0; i < count; i++) {
    if (d.getUint32(p, Endian.little) != 0x02014b50) {
      throw StateError('bad central directory entry at $p');
    }
    central.add((
      d.getUint16(p + 12, Endian.little),
      d.getUint16(p + 14, Endian.little),
    ));
    final nameLen = d.getUint16(p + 28, Endian.little);
    final extraLen = d.getUint16(p + 30, Endian.little);
    final commentLen = d.getUint16(p + 32, Endian.little);
    final lho = d.getUint32(p + 42, Endian.little);
    if (d.getUint32(lho, Endian.little) != 0x04034b50) {
      throw StateError('bad local header at $lho');
    }
    local.add((
      d.getUint16(lho + 10, Endian.little),
      d.getUint16(lho + 12, Endian.little),
    ));
    p += 46 + nameLen + extraLen + commentLen;
  }
  return ZipTimes(central, local);
}

/// Overwrites every DOS time and date field with [time] and [date], in place.
void scrambleZipTimes(Uint8List zip, int time, int date) {
  final d = ByteData.sublistView(zip);
  var eocd = zip.length - 22;
  while (d.getUint32(eocd, Endian.little) != 0x06054b50) {
    eocd--;
  }
  final count = d.getUint16(eocd + 10, Endian.little);
  var p = d.getUint32(eocd + 16, Endian.little);
  for (var i = 0; i < count; i++) {
    d.setUint16(p + 12, time, Endian.little);
    d.setUint16(p + 14, date, Endian.little);
    final lho = d.getUint32(p + 42, Endian.little);
    d.setUint16(lho + 10, time, Endian.little);
    d.setUint16(lho + 12, date, Endian.little);
    p +=
        46 +
        d.getUint16(p + 28, Endian.little) +
        d.getUint16(p + 30, Endian.little) +
        d.getUint16(p + 32, Endian.little);
  }
}
