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
// own display spread and ℞ marks (ZOD-WHL-006). The kit ships no font with ℞,
// so Chrome would take one from the operating system; the page declares the
// app's bundled Noto Sans for it, which the manifest does not hash (the
// fixtures' README records its SHA-256).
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
    ':not(.body-deg):not(circle:not([class])) { display: none; }';

const _retrogradeFont =
    'packages/shared_ui/assets/fonts/noto-sans/NotoSans-Regular.ttf';

/// [_hide], and the bundled face for ℞. The file URL is built at run time.
String _css() =>
    "$_hide @font-face { font-family: 'ZodRetrograde'; "
    "src: url('${Uri.file(File(_retrogradeFont).absolute.path)}'); } "
    ".body-deg .rx { font-family: 'ZodRetrograde'; }";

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
          hideCss: _css(),
        );
      }
    }
  } finally {
    temp.deleteSync(recursive: true);
  }
  await writeReferenceManifest(chrome, _outDir);
}
