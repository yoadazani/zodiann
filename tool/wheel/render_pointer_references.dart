// ZOD-WHL-009: renders the pointer's visual references with headless Chrome,
// straight from the design kit (`kit.css`, `kit.js` `wheelSVG`). Run manually
// from the workspace root when the kit changes (not part of lint / test):
//
//   fvm dart run tool/wheel/render_pointer_references.dart
//
// The Chrome invocation, size check and manifest are shared with the other
// wheel reference tools (`kit_reference.dart`, which explains the wrapper
// page). Only the pointer line, the pointer triangle and the centre dot are
// shown.
//
// These are GENERATED visual references, not designer assets: kit.css and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/pointer/
// pointer_<theme>_<table>.png (644 × 656 @1) and manifest.json.
import 'dart:io';

import 'kit_reference.dart';

const _outDir = 'packages/feature_wheel/test/fixtures/pointer';

// All three are direct children of `<svg class="wheel">`.
const _hide =
    'svg.wheel > *:not(.pointer):not(.pointer-line):not(.hub) '
    '{ display: none; }';

Future<void> main() async {
  final chrome = chromePath();
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_pointer_refs_');
  try {
    for (final theme in referenceThemes) {
      for (final table in referenceTables) {
        await renderReference(
          chrome: chrome,
          temp: temp,
          outDir: _outDir,
          filePrefix: 'pointer',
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
