// ZOD-WHL-004: renders the body markers' visual references with headless
// Chrome, straight from the design kit (`kit.css`, `kit.js` `wheelSVG`). Run
// manually from the workspace root when the kit changes (not part of lint /
// test):
//
//   fvm dart run tool/wheel/render_body_marker_references.dart
//
// The Chrome invocation, size check and manifest are shared with the other
// wheel reference tools (`kit_reference.dart`, which explains the wrapper
// page). Only the inner disc and the body markers are shown, with the kit's
// own display spread. ℞ is hidden: it belongs to ZOD-WHL-006.
//
// These are GENERATED visual references, not designer assets: kit.css and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/body_markers/
// markers_<theme>_<table>.png (644 × 656 @1) and manifest.json.
import 'dart:io';

import 'kit_reference.dart';

const _outDir = 'packages/feature_wheel/test/fixtures/body_markers';

// The disc and the marker parts are direct children of `<svg class="wheel">`;
// the true-position dots are its only circles without a class.
const _hide =
    'svg.wheel > *:not(.inner):not(.connector):not(.body-bg):not(.body-glyph)'
    ':not(.body-deg):not(circle:not([class])) { display: none; } '
    '.body-deg .rx { display: none; }';

Future<void> main() async {
  final chrome = chromePath();
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_marker_refs_');
  try {
    for (final theme in referenceThemes) {
      for (final table in referenceTables) {
        await renderReference(
          chrome: chrome,
          temp: temp,
          outDir: _outDir,
          filePrefix: 'markers',
          theme: theme,
          table: table,
          hideCss: _hide,
        );
      }
    }
  } finally {
    temp.deleteSync(recursive: true);
  }
  await writeReferenceManifest(chrome, _outDir);
}
