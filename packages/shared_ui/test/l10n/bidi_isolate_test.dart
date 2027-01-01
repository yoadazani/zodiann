// ZOD-L10-006 (L-7, MASTER §13): the one home of the direction isolates.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

const String _lri = '\u2066';
const String _fsi = '\u2068';
const String _pdi = '\u2069';
const String _wj = '\u2060';
const String _nbsp = '\u00A0';

Future<BuildContext> _context(WidgetTester tester, TextDirection d) async {
  late BuildContext captured;
  await tester.pumpWidget(
    Directionality(
      textDirection: d,
      child: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

String _i(String s) => '$_lri$s$_pdi';

void main() {
  group('latinRuns in a right-to-left paragraph', () {
    testWidgets('isolates each Latin run and leaves Hebrew alone', (t) async {
      final c = await _context(t, TextDirection.rtl);
      expect(
        BidiIsolate.latinRuns(c, 'Swiss Ephemeris, קובצי JPL'),
        '${_i('Swiss Ephemeris')}, קובצי ${_i('JPL')}',
      );
      expect(
        BidiIsolate.latinRuns(c, 'ייצוא ל-Excel'),
        'ייצוא ל-${_i('Excel')}',
      );
      expect(
        BidiIsolate.latinRuns(c, 'ייצוא תמונה (PNG)'),
        'ייצוא תמונה (${_i('PNG')})',
      );
      expect(
        BidiIsolate.latinRuns(c, 'זמן ארצי (ΔT)'),
        'זמן ארצי (${_i('ΔT')})',
      );
      expect(
        BidiIsolate.latinRuns(c, 'Asia/Jerusalem (UTC+2)'),
        '${_i('Asia/Jerusalem')} (${_i('UTC+2')})',
      );
      expect(
        BidiIsolate.latinRuns(c, 'github.com/yoadazani/zodiann'),
        _i('github.com/yoadazani/zodiann'),
      );
      expect(
        BidiIsolate.latinRuns(c, 'GNU Affero General Public License'),
        _i('GNU Affero General Public License'),
      );
    });

    testWidgets('leaves text without a Latin run, and empty text, alone', (
      t,
    ) async {
      final c = await _context(t, TextDirection.rtl);
      expect(BidiIsolate.latinRuns(c, 'שלום 12'), 'שלום 12');
      expect(BidiIsolate.latinRuns(c, ''), '');
    });

    testWidgets('is idempotent, also on a zone name and a multi-word isolate', (
      t,
    ) async {
      final c = await _context(t, TextDirection.rtl);
      final once = BidiIsolate.latinRuns(c, 'Swiss Ephemeris, קובצי JPL');
      expect(BidiIsolate.latinRuns(c, once), once);
      final zone = BidiIsolate.zoneName(c, 'Asia/Jerusalem');
      expect(BidiIsolate.latinRuns(c, zone), zone);
      final multi =
          '$_lri'
          'Swiss, JPL$_pdi';
      expect(BidiIsolate.latinRuns(c, multi), multi);
    });

    testWidgets('findRuns lists the runs in order', (t) async {
      expect(BidiIsolate.findRuns('Swiss Ephemeris, קובצי JPL'), [
        'Swiss Ephemeris',
        'JPL',
      ]);
      expect(BidiIsolate.findRuns('שלום 12'), isEmpty);
    });
  });

  group('English is unchanged', () {
    testWidgets('the gated helpers return the text as it is', (t) async {
      final c = await _context(t, TextDirection.ltr);
      expect(
        BidiIsolate.latinRuns(c, 'Swiss Ephemeris, JPL'),
        'Swiss Ephemeris, JPL',
      );
      expect(BidiIsolate.ltr(c, 'UTC+2'), 'UTC+2');
      expect(BidiIsolate.zoneName(c, 'Asia/Jerusalem'), 'Asia/Jerusalem');
      expect(BidiIsolate.unit(c, '12.8.2026 00:00'), '12.8.2026 00:00');
      expect(
        BidiIsolate.ltrSpan(c, 'a = 1, b', RegExp('(?<== )[^,]+')),
        'a = 1, b',
      );
    });

    testWidgets('the unconditional variants and value still wrap', (t) async {
      final c = await _context(t, TextDirection.ltr);
      expect(BidiIsolate.ltrAlways('UTC+2'), _i('UTC+2'));
      expect(
        BidiIsolate.zoneNameAlways('Asia/Jerusalem'),
        _i('Asia/${_wj}Jerusalem'),
      );
      expect(BidiIsolate.value('Gann'), '${_fsi}Gann$_pdi');
      expect(c, isNotNull);
    });
  });

  group('the other helpers in a right-to-left paragraph', () {
    testWidgets('ltr wraps in a left-to-right isolate', (t) async {
      final c = await _context(t, TextDirection.rtl);
      expect(BidiIsolate.ltr(c, 'UTC+2'), _i('UTC+2'));
    });

    testWidgets('zoneName is one unit with a joiner after each slash', (
      t,
    ) async {
      final c = await _context(t, TextDirection.rtl);
      expect(
        BidiIsolate.zoneName(c, 'America/Argentina/ComodRivadavia'),
        _i('America/${_wj}Argentina/${_wj}ComodRivadavia'),
      );
      expect(BidiIsolate.zoneName(c, 'UTC'), BidiIsolate.zoneNameAlways('UTC'));
    });

    testWidgets('unit holds no ordinary space', (t) async {
      final c = await _context(t, TextDirection.rtl);
      expect(
        BidiIsolate.unit(c, '12.8.2026 00:00'),
        _i('12.8.2026${_nbsp}00:00'),
      );
      expect(
        BidiIsolate.unit(c, '22.11.26  07:36'),
        _i('22.11.26$_nbsp${_nbsp}07:36'),
      );
    });

    testWidgets('unitAlways is the ungated unit', (t) async {
      expect(
        BidiIsolate.unitAlways('12.8.2026 00:00'),
        _i('12.8.2026${_nbsp}00:00'),
      );
    });

    testWidgets('ltrSpan isolates the formula as one unit (D4)', (t) async {
      final c = await _context(t, TextDirection.rtl);
      const text = 'זווית = 45° × i ÷ k, כאשר k היא הטבעת ו-i סופר';
      final spanned = BidiIsolate.ltrSpan(c, text, RegExp(r'(?<== )[^,]+'));
      expect(
        spanned,
        'זווית = ${_i('45° × i ÷ k')}, כאשר k היא הטבעת ו-i סופר',
      );
      expect(
        BidiIsolate.latinRuns(c, spanned),
        'זווית = ${_i('45° × i ÷ k')}, כאשר ${_i('k')} היא הטבעת ו-${_i('i')} סופר',
      );
      expect(BidiIsolate.ltrSpan(c, 'שלום', RegExp('zzz')), 'שלום');
    });

    testWidgets('ltrAlways and zoneNameAlways match the gated output', (
      t,
    ) async {
      final c = await _context(t, TextDirection.rtl);
      expect(BidiIsolate.ltrAlways('x'), BidiIsolate.ltr(c, 'x'));
      expect(
        BidiIsolate.zoneNameAlways('Asia/Jerusalem'),
        BidiIsolate.zoneName(c, 'Asia/Jerusalem'),
      );
    });
  });
}
