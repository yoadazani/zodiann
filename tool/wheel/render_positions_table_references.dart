// ZOD-WHL-018: measures the design kit's positions table with headless Chrome,
// straight from `_source/wheel.html` (the real page, in an iframe so its media
// queries see the case's width). Run manually from the workspace root when the
// kit changes (not part of lint / test):
//
//   fvm dart run tool/wheel/render_positions_table_references.dart
//
// Unlike the other wheel references this one records GEOMETRY, not pixels: the
// kit's `.tbl` is an auto-layout table, so what a Flutter table can match is
// where each column, glyph box and row sits. Every number is in CSS pixels,
// relative to the positions panel's top-start corner.
//
// These are GENERATED references, not designer assets: kit.css, wheel.html and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/positions_table/
// positions_table.json and manifest.json.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const _kit = 'design-reference/zodiann/_source';
const _defaultChrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const _outDir = 'packages/feature_wheel/test/fixtures/positions_table';

/// The widths the table is measured at: the kit's desktop, tablet and phone.
const _cases = {'desktop': 1440, 'tablet': 1000, 'phone': 390};

const _inputs = [
  '$_kit/kit.css',
  '$_kit/kit.js',
  '$_kit/wheel.html',
  'design-reference/zodiann/assets/fonts/fonts.css',
];

/// Runs in the wrapper page once the kit page and its fonts are ready.
const _measure = r'''
async function measure(doc) {
  const panel = doc.querySelector('.pos-panel');
  const p = panel.getBoundingClientRect();
  const box = el => {
    const r = el.getBoundingClientRect();
    return { x: r.left - p.left, y: r.top - p.top, w: r.width, h: r.height };
  };
  const visible = el => el.getClientRects().length > 0;
  const rows = [...panel.querySelectorAll('tbody tr')];
  const first = rows[0];
  const cells = [...first.children].filter(visible);
  const bodyGlyph = first.querySelector('.body-cell .glyph');
  const signGlyph = first.querySelector('.sign-cell .glyph');
  const sname = first.querySelector('.sname');
  const retro = rows[2].querySelector('.pos + .retro, .mob-rx');
  const selected = panel.querySelector('tr.on');
  return {
    panel: { w: p.width, h: p.height },
    head: box(panel.querySelector('.panel-head')),
    thead: box(panel.querySelector('thead')),
    headers: [...panel.querySelectorAll('th')].filter(visible).map(box),
    columns: cells.map(box),
    bodyGlyph: box(bodyGlyph),
    bodyName: box(first.querySelector('.body-cell')),
    signGlyph: box(signGlyph),
    signName: sname && visible(sname) ? box(sname) : null,
    position: box(first.querySelector('.pos')),
    motion: first.querySelector('.motion') && visible(first.querySelector('.motion'))
        ? box(first.querySelector('.motion')) : null,
    retro: retro && visible(retro) ? box(retro) : null,
    rows: rows.map(box),
    selectedIndex: rows.indexOf(selected),
    selectedBar: doc.defaultView.getComputedStyle(selected.children[0]).boxShadow,
    fontSize: {
      cell: doc.defaultView.getComputedStyle(first.children[0]).fontSize,
      position: doc.defaultView.getComputedStyle(first.querySelector('.pos')).fontSize,
      motion: first.querySelector('.motion')
          ? doc.defaultView.getComputedStyle(first.querySelector('.motion')).fontSize : null,
    },
  };
}
''';

String _fileUrl(String path) => Uri.file(File(path).absolute.path).toString();

Future<void> main() async {
  final chrome = Platform.environment['CHROME'] ?? _defaultChrome;
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_positions_refs_');
  final results = <String, Object?>{};
  try {
    for (final MapEntry(key: name, value: width) in _cases.entries) {
      final page = File('${temp.path}/$name.html')
        ..writeAsStringSync('''
<!doctype html><html><head><meta charset="utf-8">
<style>html, body { margin: 0; } iframe { border: 0; width: ${width}px; height: 2600px; }</style>
</head><body><iframe id="f" src="${_fileUrl('$_kit/wheel.html')}?theme=dark&lang=en"></iframe>
<pre id="out"></pre>
<script>
$_measure
document.getElementById('f').onload = async () => {
  const doc = document.getElementById('f').contentDocument;
  await doc.fonts.ready;
  document.getElementById('out').textContent = JSON.stringify(await measure(doc));
};
</script></body></html>
''');
      final run = await Process.run(chrome, [
        '--headless=new',
        '--disable-gpu',
        '--hide-scrollbars',
        '--allow-file-access-from-files',
        '--force-device-scale-factor=1',
        '--font-render-hinting=none',
        '--window-size=$width,2600',
        '--virtual-time-budget=8000',
        '--dump-dom',
        Uri.file(page.absolute.path).toString(),
      ]);
      final match = RegExp(
        r'<pre id="out">(.*?)</pre>',
        dotAll: true,
      ).firstMatch('${run.stdout}');
      if (match == null || match.group(1)!.trim().isEmpty) {
        stderr.writeln('No measurement for $name:\n${run.stderr}');
        exit(1);
      }
      final text = match
          .group(1)!
          .replaceAll('&quot;', '"')
          .replaceAll('&amp;', '&');
      results[name] = jsonDecode(text);
      stdout.writeln('Measured $name ($width).');
    }
  } finally {
    temp.deleteSync(recursive: true);
  }
  const encoder = JsonEncoder.withIndent('  ');
  File('$_outDir/positions_table.json')
      .writeAsStringSync('${encoder.convert(results)}\n');
  final version = await Process.run(chrome, ['--version']);
  final manifest = {
    'note':
        'Generated measurements, not designer-provided assets; kit.css, '
        'wheel.html and MASTER.md remain authoritative.',
    'chrome':
        RegExp(r'[\d.]+').firstMatch('${version.stdout}')?.group(0) ??
        'unknown',
    'cases': _cases,
    'sha256': {
      for (final input in _inputs)
        input: sha256
            .convert(
              utf8.encode(
                File(input).readAsStringSync().replaceAll('\r\n', '\n'),
              ),
            )
            .toString(),
    },
  };
  File('$_outDir/manifest.json')
      .writeAsStringSync('${encoder.convert(manifest)}\n');
  stdout.writeln('Wrote $_outDir/positions_table.json and manifest.json.');
}
