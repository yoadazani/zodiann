// ZOD-XLS-009 frame-isolation study: the log line encoding of the pilot
// recorder. Pure Dart.
//
// Why it exists: the print path of the phone cuts a line at 1,023 characters
// (the first pilot lost 11% of its frame records to it), and a cut line can end
// inside a number and still look like data. So every line carries its record
// count and a checksum, no line is allowed past a guard well below the limit,
// and a reader can tell a cut, a missing, a duplicated or a changed line.
//
// Line (after the logcat tag):
//   XLS009S <kind> <chunk> <n> <rec>;<rec>;... #<checksum>
// where a record is comma-separated integers and the checksum is the sum of
// every integer of the line's records modulo 1,000,000,007.

/// The longest line the phone's print path keeps (the cut happens here).
const int androidLineLimit = 1023;

/// No line is allowed to pass this many characters (payload, after the tag).
const int maxLineChars = 900;

/// At most this many records on one line.
const int maxRecordsPerLine = 25;

const int _modulus = 1000000007;
const String _tag = 'XLS009S';

/// The sum of every integer of [records] modulo 1,000,000,007.
int recordsChecksum(List<List<int>> records) {
  var acc = 0;
  for (final r in records) {
    for (final v in r) {
      acc = (acc + v % _modulus) % _modulus;
    }
  }
  return acc;
}

String _line(String kind, int chunk, List<List<int>> records) {
  final body = records.map((r) => r.join(',')).join(';');
  return '$_tag $kind $chunk ${records.length} $body #${recordsChecksum(records)}';
}

/// Encodes [records] into lines of at most [maxRecordsPerLine] records and
/// [maxLineChars] characters each, numbered from 0. A single record that cannot
/// fit a line is an error: a line is never emitted past the guard.
List<String> encodeLines(
  String kind,
  List<List<int>> records, {
  int maxRecords = maxRecordsPerLine,
  int maxChars = maxLineChars,
}) {
  final lines = <String>[];
  var current = <List<int>>[];
  for (final r in records) {
    final candidate = [...current, r];
    final fits =
        candidate.length <= maxRecords &&
        _line(kind, lines.length, candidate).length <= maxChars;
    if (fits) {
      current = candidate;
      continue;
    }
    if (current.isEmpty) {
      throw StateError(
        'one record does not fit a line of $maxChars characters',
      );
    }
    lines.add(_line(kind, lines.length, current));
    current = [r];
    if (_line(kind, lines.length, current).length > maxChars) {
      throw StateError(
        'one record does not fit a line of $maxChars characters',
      );
    }
  }
  if (current.isNotEmpty) lines.add(_line(kind, lines.length, current));
  return lines;
}

final RegExp _plainInteger = RegExp(r'^(0|[1-9][0-9]*)$');

/// A non-negative integer written plainly: no sign, no leading zero, no space
/// (the Node checker accepts the same text).
int _integer(String text) {
  if (!_plainInteger.hasMatch(text)) {
    throw FormatException('not a plain integer: "$text"');
  }
  return int.parse(text);
}

/// One decoded line.
class DecodedLine {
  const DecodedLine(this.kind, this.chunk, this.records);

  final String kind;
  final int chunk;
  final List<List<int>> records;
}

/// Decodes [payload] or throws [FormatException]: a line of 1,023 characters or
/// more, a line without its checksum, a count that does not match, a checksum
/// that does not match, or a field that is not an integer.
DecodedLine decodeLine(String payload) {
  if (payload.length >= androidLineLimit) {
    throw FormatException('line of ${payload.length} characters may be cut');
  }
  final hash = payload.lastIndexOf(' #');
  if (hash < 0) throw const FormatException('no checksum');
  final head = payload.substring(0, hash).split(' ');
  if (head.length < 4 || head[0] != _tag) {
    throw const FormatException('bad header');
  }
  final chunk = _integer(head[2]);
  final n = _integer(head[3]);
  final body = head.sublist(4).join(' ');
  final crc = _integer(payload.substring(hash + 2));
  final records = body.isEmpty
      ? <List<int>>[]
      : [
          for (final r in body.split(';'))
            [for (final v in r.split(',')) _integer(v)],
        ];
  if (records.length != n) {
    throw FormatException('declared $n records, found ${records.length}');
  }
  if (recordsChecksum(records) != crc) {
    throw const FormatException('checksum mismatch');
  }
  return DecodedLine(head[1], chunk, records);
}

/// The problems found in [lines] of one [kind] against the totals the closing
/// line declared; empty when every line is whole, the chunks run 0, 1, 2, ...
/// without duplicate or gap, and the totals and the checksum agree.
List<String> reconcile(
  String kind,
  List<String> lines, {
  required int expectedRecords,
  required int expectedChecksum,
  int? expectedLines,
}) {
  final problems = <String>[];
  final seen = <int>{};
  var total = 0;
  var sum = 0;
  for (final l in lines) {
    try {
      final d = decodeLine(l);
      if (d.kind != kind) problems.add('line of kind ${d.kind} among $kind');
      if (!seen.add(d.chunk)) problems.add('duplicate chunk ${d.chunk}');
      total += d.records.length;
      sum = (sum + recordsChecksum(d.records)) % _modulus;
    } on FormatException catch (e) {
      problems.add('bad line: ${e.message}');
    }
  }
  for (var i = 0; i < seen.length; i++) {
    if (!seen.contains(i)) {
      problems.add('chunk $i missing');
      break;
    }
  }
  if (expectedLines != null && lines.length != expectedLines) {
    problems.add('lines ${lines.length}, expected $expectedLines');
  }
  if (total != expectedRecords) {
    problems.add('records $total, expected $expectedRecords');
  }
  if (sum != expectedChecksum % _modulus) {
    problems.add('checksum $sum, expected ${expectedChecksum % _modulus}');
  }
  return problems;
}
