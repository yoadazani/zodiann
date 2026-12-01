// ZOD-TST-004, ZOD-TST-017: whether a test a guard pins is still there and still
// runs. The pattern reads the raw source, string literals and comments included,
// so no file a guard checks may hold text that matches it; its fixtures are in
// permanence_test.dart.

/// Any way of switching a test off, or of running only some of them.
final _disabled = RegExp(
  r'\bskip\s*:|@Skip\b|\bSkip\(|@TestOn\b|\btestOn\s*:|\bsolo\s*:|'
  r'markTestSkipped',
);

final _lineComment = RegExp(r'^\s*//.*$', multiLine: true);

final _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);

/// What is wrong with [source], which must contain [mustContain] outside its
/// comments, unless [mustContain] is itself a comment. A null [source] is a
/// missing file.
List<String> permanenceProblems(String? source, {required String mustContain}) {
  if (source == null) return ['missing'];
  final searched = mustContain.startsWith('//')
      ? source
      : source.replaceAll(_lineComment, '').replaceAll(_blockComment, '');
  return [
    if (!searched.contains(mustContain)) 'lacks "$mustContain"',
    if (_disabled.hasMatch(source)) 'disabled',
  ];
}
