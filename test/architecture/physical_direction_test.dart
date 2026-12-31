// The scanner of the ZOD-L10-004 guard (L-5): each physical-direction form is
// flagged, each logical or direction-free form is not, comments and strings
// are ignored, and the allow-list is well formed.
import 'package:test/test.dart';

import 'physical_direction.dart';
import 'physical_direction_sources.dart';

List<String> forms(String code) => [
  for (final u in physicalDirectionUses(code)) u.form,
];

void main() {
  group('flags', () {
    test('EdgeInsets.fromLTRB', () {
      expect(forms('final p = EdgeInsets.fromLTRB(1, 2, 3, 4);'), [
        'EdgeInsets.fromLTRB',
      ]);
      expect(forms('const p = EdgeInsets.fromLTRB(\n 1,\n 2, 3, 4);'), [
        'EdgeInsets.fromLTRB',
      ]);
    });
    test('EdgeInsets.only naming left or right', () {
      expect(forms('EdgeInsets.only(left: 4)'), [
        'EdgeInsets.only(left/right)',
      ]);
      expect(forms('EdgeInsets.only(top: 1, right: 4)'), [
        'EdgeInsets.only(left/right)',
      ]);
    });
    test('the multi-line ternary form of the square legend', () {
      const code = '''
padding: EdgeInsets.only(
  top: ZodiannSpace.s4,
  left: phone ? ZodiannSpace.s4 : 0,
  right: phone ? ZodiannSpace.s4 : 0,
),''';
      expect(forms(code), ['EdgeInsets.only(left/right)']);
    });
    test('EdgeInsets( with left or right', () {
      expect(forms('EdgeInsets(left: 1)'), ['EdgeInsets(left/right)']);
    });
    test('physical Alignment constants', () {
      for (final n in [
        'centerLeft',
        'centerRight',
        'topLeft',
        'topRight',
        'bottomLeft',
        'bottomRight',
      ]) {
        expect(forms('final a = Alignment.$n;'), ['Alignment.$n']);
      }
    });
    test('Alignment(x, y) with a non-zero x', () {
      expect(forms('Alignment(-1, 0)'), ['Alignment(x)']);
      expect(forms('const Alignment(0.5, 0.5)'), ['Alignment(x)']);
    });
    test('TextAlign.left and TextAlign.right', () {
      expect(forms('textAlign: TextAlign.left'), ['TextAlign.left']);
      expect(forms('textAlign: TextAlign.right'), ['TextAlign.right']);
    });
    test('BorderRadius with physical corners', () {
      expect(forms('BorderRadius.only(topLeft: Radius.zero)'), [
        'BorderRadius.only(physical corner)',
      ]);
      expect(forms('BorderRadius.horizontal(left: Radius.zero)'), [
        'BorderRadius.horizontal',
      ]);
    });
    test('Border naming left or right', () {
      expect(forms('Border(left: BorderSide.none)'), ['Border(left/right)']);
      expect(forms('Border.only(right: BorderSide.none)'), [
        'Border(left/right)',
      ]);
    });
    test('the physical-only constructors', () {
      expect(forms('Positioned.fromRect(rect: r, child: x)'), [
        'Positioned.fromRect',
      ]);
      expect(forms('RelativeRect.fromLTRB(1, 2, 3, 4)'), [
        'RelativeRect.fromLTRB',
      ]);
      expect(forms('FractionalOffset(0, 0.5)'), ['FractionalOffset']);
      expect(forms('FractionalOffset.centerLeft'), ['FractionalOffset']);
    });
    test('Positioned with left or right, not PositionedDirectional', () {
      expect(forms('Positioned(left: 0, top: 1, child: x)'), [
        'Positioned(left/right)',
      ]);
      expect(forms('Positioned(right: 0, child: x)'), [
        'Positioned(left/right)',
      ]);
    });
  });

  group('does not flag', () {
    test('logical and direction-free forms', () {
      for (final code in [
        'EdgeInsetsDirectional.fromSTEB(1, 2, 3, 4)',
        'EdgeInsetsDirectional.only(start: 1)',
        'EdgeInsets.only(top: 1, bottom: 2)',
        'EdgeInsets.symmetric(horizontal: 4)',
        'EdgeInsets.all(4)',
        'AlignmentDirectional.centerStart',
        'Alignment.center',
        'Alignment.topCenter',
        'Alignment(0, 0.5)',
        'TextAlign.start',
        'TextAlign.end',
        'TextAlign.center',
        'BorderRadiusDirectional.only(topStart: Radius.zero)',
        'BorderRadius.circular(4)',
        'Border(top: BorderSide.none, bottom: BorderSide.none)',
        'Border.all(width: 1)',
        'PositionedDirectional(start: 0, child: x)',
        'Positioned.fill(child: x)',
        'Positioned(top: 1, bottom: 2, child: x)',
      ]) {
        expect(forms(code), isEmpty, reason: code);
      }
    });
    test('Rect.fromLTRB (geometry, not a layout inset)', () {
      expect(forms('Rect.fromLTRB(0, 0, 1, 1)'), isEmpty);
    });
    test('a nested left: that belongs to another constructor', () {
      expect(
        forms('EdgeInsets.only(top: f(left: 1))'),
        isEmpty,
        reason: 'only top-level arguments name the sides',
      );
    });
    test('comments and strings', () {
      expect(forms('// EdgeInsets.fromLTRB(1, 2, 3, 4)'), isEmpty);
      expect(forms('/// Alignment.centerLeft is physical'), isEmpty);
      expect(forms("final s = 'TextAlign.left';"), isEmpty);
      expect(forms('/* Positioned(left: 0) */ final a = 1;'), isEmpty);
    });
  });

  test('reports the line of each use', () {
    final uses = physicalDirectionUses('a\n\nTextAlign.left,\nTextAlign.right');
    expect([for (final u in uses) u.line], [3, 4]);
  });

  group('allow-list', () {
    test('every entry has a closed-set reason and a positive count', () {
      for (final e in physicalDirectionAllowList.entries) {
        expect(
          physicalDirectionReasons,
          contains(e.value.reason),
          reason: e.key,
        );
        expect(e.value.count, greaterThan(0), reason: e.key);
        expect(e.value.form, isNotEmpty, reason: e.key);
      }
    });
    test('paths are production files with / separators', () {
      for (final path in physicalDirectionAllowList.keys) {
        expect(path, matches(RegExp(r'^(apps|packages)/[^/]+/lib/.+\.dart$')));
      }
    });
  });
}
