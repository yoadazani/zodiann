// ZOD-WHL-025: measures the design kit's wheel page layout with headless
// Chrome, straight from `_source/wheel.html` (the real page, in an iframe so
// its media queries see the case's width). Run manually from the workspace
// root when the kit changes (not part of lint / test):
//
//   <pinned SDK>/bin/dart run tool/wheel/render_wheel_screen_references.dart
//
// It records GEOMETRY: where each panel and the wheel sit, in CSS pixels,
// relative to the top-start corner of the `.wl` grid. The cases avoid the
// kit's breakpoints (1100, 700): the app follows MASTER §6, which puts 1100
// in the desktop layout and 700 in the tablet layout (the kit's CSS puts them
// in the tablet and phone layouts).
//
// These are GENERATED references, not designer assets: kit.css, wheel.html and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/wheel_screen/wheel_screen.json
// and manifest.json.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const _kit = 'design-reference/zodiann/_source';
const _defaultChrome = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const _outDir = 'packages/feature_wheel/test/fixtures/wheel_screen';

/// The widths the layout is measured at.
const _cases = {
  'w1440': 1440,
  'w1180': 1180,
  'w1101': 1101,
  'w1000': 1000,
  'w834': 834,
  'w701': 701,
  'w699': 699,
  'w390': 390,
};

const _inputs = [
  '$_kit/kit.css',
  '$_kit/kit.js',
  '$_kit/wheel.html',
  'design-reference/zodiann/assets/fonts/fonts.css',
];

/// Runs in the wrapper page once the kit page and its fonts are ready.
const _measure = r'''
async function measure(doc) {
  const wl = doc.querySelector('.wl');
  const o = wl.getBoundingClientRect();
  const box = el => {
    if (!el) return null;
    const r = el.getBoundingClientRect();
    return { x: r.left - o.left, y: r.top - o.top, w: r.width, h: r.height };
  };
  return {
    wl: { w: o.width, h: o.height },
    wheel: box(doc.querySelector('.wheel-panel')),
    stage: box(doc.querySelector('.wheel-stage')),
    drawing: box(doc.querySelector('.wheel-stage .wheel')),
    readout: box(doc.querySelector('.readout')),
    time: box(doc.querySelector('.time-panel')),
    positions: box(doc.querySelector('.pos-panel')),
    crossings: box(doc.querySelector('.cross-panel')),
  };
}
''';

String _fileUrl(String path) => Uri.file(File(path).absolute.path).toString();

Future<void> main() async {
  final chrome = Platform.environment['CHROME'] ?? _defaultChrome;
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_screen_refs_');
  final results = <String, Object?>{};
  try {
    for (final MapEntry(key: name, value: width) in _cases.entries) {
      final page = File('${temp.path}/$name.html')
        ..writeAsStringSync('''
<!doctype html><html><head><meta charset="utf-8">
<style>html, body { margin: 0; } iframe { border: 0; width: ${width}px; height: 3400px; }</style>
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
        '--window-size=$width,3400',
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
  File('$_outDir/wheel_screen.json')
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
  stdout.writeln('Wrote $_outDir/wheel_screen.json and manifest.json.');
}
