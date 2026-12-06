// ZOD-WHL-008: measures the design kit's aspect legend and its place against
// the readout with headless Chrome, straight from `_source/wheel.html` (the
// real page, in an iframe so its media queries see the case's width). Run
// manually from the workspace root when the kit changes (not part of lint /
// test):
//
//   dart run tool/wheel/render_aspect_legend_references.dart  (pinned SDK, by path)
//
// Like the positions table, this records GEOMETRY, in CSS pixels. Every box is
// relative to the `.readout` content box (inside its border and padding), with
// x counted from the START edge, so one number serves both directions: the
// layout test compares it with the Flutter panel in English and Hebrew.
//
// These are GENERATED references, not designer assets: kit.css, wheel.html and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/aspect_legend/
// aspect_legend.json and manifest.json.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const _kit = 'design-reference/zodiann/_source';
const _defaultChrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const _outDir = 'packages/feature_wheel/test/fixtures/aspect_legend';

/// The widths measured: the kit's desktop, tablet and phone.
const _cases = {'desktop': 1440, 'tablet': 1000, 'phone': 390};
const _langs = ['en', 'he'];

const _inputs = [
  '$_kit/kit.css',
  '$_kit/kit.js',
  '$_kit/wheel.html',
  'design-reference/zodiann/assets/fonts/fonts.css',
];

/// Runs in the wrapper page once the kit page and its fonts are ready.
const _measure = r'''
async function measure(doc) {
  const win = doc.defaultView;
  const readout = doc.querySelector('.readout');
  const cs = win.getComputedStyle(readout);
  const r = readout.getBoundingClientRect();
  const left = r.left + parseFloat(cs.borderLeftWidth) + parseFloat(cs.paddingLeft);
  const right = r.right - parseFloat(cs.borderRightWidth) - parseFloat(cs.paddingRight);
  const top = r.top + parseFloat(cs.borderTopWidth) + parseFloat(cs.paddingTop);
  const rtl = cs.direction === 'rtl';
  const rect = b => ({
    x: rtl ? right - b.right : b.left - left,
    y: b.top - top, w: b.width, h: b.height,
  });
  const box = el => rect(el.getBoundingClientRect());
  const textBox = el => {
    const range = doc.createRange();
    for (const n of el.childNodes) if (n.nodeType === 3 && n.textContent.trim()) range.selectNodeContents(n);
    return rect(range.getBoundingClientRect());
  };
  const reading = readout.children[0];
  const legend = readout.querySelector('.asp-legend');
  return {
    contentWidth: right - left,
    reading: box(reading),
    legend: box(legend),
    rows: [...legend.children].map(span => ({
      row: box(span),
      swatch: box(span.querySelector('i')),
      text: textBox(span),
    })),
    fontSize: win.getComputedStyle(legend.children[0]).fontSize,
    rowGap: win.getComputedStyle(legend).rowGap,
    columnGap: win.getComputedStyle(legend).columnGap,
  };
}
''';

String _fileUrl(String path) => Uri.file(File(path).absolute.path).toString();

Future<void> main() async {
  final chrome = Platform.environment['CHROME'] ?? _defaultChrome;
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_legend_refs_');
  final results = <String, Object?>{};
  try {
    for (final lang in _langs) {
      for (final MapEntry(key: name, value: width) in _cases.entries) {
        final page = File('${temp.path}/$name-$lang.html')
          ..writeAsStringSync('''
<!doctype html><html><head><meta charset="utf-8">
<style>html, body { margin: 0; } iframe { border: 0; width: ${width}px; height: 2600px; }</style>
</head><body><iframe id="f" src="${_fileUrl('$_kit/wheel.html')}?theme=dark&lang=$lang"></iframe>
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
          stderr.writeln('No measurement for $name $lang:\n${run.stderr}');
          exit(1);
        }
        final text = match
            .group(1)!
            .replaceAll('&quot;', '"')
            .replaceAll('&amp;', '&');
        results['$name-$lang'] = jsonDecode(text);
        stdout.writeln('Measured $name $lang ($width).');
      }
    }
  } finally {
    temp.deleteSync(recursive: true);
  }
  const encoder = JsonEncoder.withIndent('  ');
  File('$_outDir/aspect_legend.json')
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
  stdout.writeln('Wrote $_outDir/aspect_legend.json and manifest.json.');
}
