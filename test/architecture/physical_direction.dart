// The scanner of the ZOD-L10-004 guard (L-5): production layout code uses
// logical (start/end) properties, never physical left/right ones, so a flip to
// right-to-left needs no per-widget work.

import 'dart_source.dart';

/// One physical-direction use: its [form] (a stable name, also the allow-list
/// key) and the 1-based [line] it starts on.
class PhysicalUse {
  const PhysicalUse(this.form, this.line);
  final String form;
  final int line;

  @override
  String toString() => '$form (line $line)';
}

final _sideArg = RegExp(r'(^|[\s,])(left|right)\s*:');
final _cornerArg = RegExp(
  r'(^|[\s,])(topLeft|topRight|bottomLeft|bottomRight)\s*:',
);
final _zero = RegExp(r'^[-+]?0*(\.0*)?$');

final _physicalAlignment = RegExp(
  r'\bAlignment\.(centerLeft|centerRight|topLeft|topRight|bottomLeft|'
  r'bottomRight)\b',
);
final _alwaysPhysical = <(RegExp, String)>[
  (RegExp(r'\bPositioned\.fromRect\b'), 'Positioned.fromRect'),
  (RegExp(r'\bRelativeRect\.fromLTRB\b'), 'RelativeRect.fromLTRB'),
  (RegExp(r'\bFractionalOffset\b'), 'FractionalOffset'),
];
final _textAlign = RegExp(r'\bTextAlign\.(left|right)\b');

/// `Name(` constructors whose top-level arguments are checked.
final _calls = <(RegExp, String, bool Function(String args))>[
  (RegExp(r'\bEdgeInsets\.fromLTRB\('), 'EdgeInsets.fromLTRB', (_) => true),
  (
    RegExp(r'\bEdgeInsets\.only\('),
    'EdgeInsets.only(left/right)',
    _sideArg.hasMatch,
  ),
  (RegExp(r'\bEdgeInsets\('), 'EdgeInsets(left/right)', _sideArg.hasMatch),
  (RegExp(r'\bAlignment\('), 'Alignment(x)', _nonZeroFirstArgument),
  (
    RegExp(r'\bBorderRadius\.only\('),
    'BorderRadius.only(physical corner)',
    _cornerArg.hasMatch,
  ),
  (
    RegExp(r'\bBorderRadius\.horizontal\('),
    'BorderRadius.horizontal',
    (_) => true,
  ),
  (RegExp(r'\bBorder(\.only)?\('), 'Border(left/right)', _sideArg.hasMatch),
  (RegExp(r'\bPositioned\('), 'Positioned(left/right)', _sideArg.hasMatch),
];

bool _nonZeroFirstArgument(String args) {
  final first = args.split(',').first.trim();
  return first.isNotEmpty && !_zero.hasMatch(first);
}

/// The physical-direction uses in [source], outside comments and strings, in
/// source order.
List<PhysicalUse> physicalDirectionUses(String source) {
  final code = cleanDartSource(source);
  final found = <(int, String)>[];
  for (final (pattern, form, flagged) in _calls) {
    for (final m in pattern.allMatches(code)) {
      final args = topLevelArguments(code, m.end - 1);
      if (args != null && flagged(args.$2)) found.add((m.start, form));
    }
  }
  for (final m in _physicalAlignment.allMatches(code)) {
    found.add((m.start, 'Alignment.${m.group(1)}'));
  }
  for (final (pattern, form) in _alwaysPhysical) {
    for (final m in pattern.allMatches(code)) {
      found.add((m.start, form));
    }
  }
  for (final m in _textAlign.allMatches(code)) {
    found.add((m.start, 'TextAlign.${m.group(1)}'));
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return [
    for (final (offset, form) in found)
      PhysicalUse(form, '\n'.allMatches(code.substring(0, offset)).length + 1),
  ];
}

/// The count of each form in [uses].
Map<String, int> formCounts(List<PhysicalUse> uses) {
  final out = <String, int>{};
  for (final u in uses) {
    out[u.form] = (out[u.form] ?? 0) + 1;
  }
  return out;
}
