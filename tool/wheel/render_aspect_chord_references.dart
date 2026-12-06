// ZOD-WHL-007: renders the aspect chords' visual references with headless
// Chrome, straight from the design kit (`kit.css`, `kit.js` `wheelSVG`). Run
// manually from the workspace root when the kit changes (not part of lint /
// test):
//
//   fvm dart run tool/wheel/render_aspect_chord_references.dart
//
// The Chrome invocation, size check and manifest are shared with the other
// wheel reference tools (`kit_reference.dart`). Only the inner disc and the
// aspect chords are shown (the chords are the kit's own `aspectsOf` result for
// its sample bodies).
//
// These are GENERATED visual references, not designer assets: kit.css and
// MASTER.md stay authoritative.
//
// Writes packages/feature_wheel/test/fixtures/aspect_chords/
// chords_<theme>_<table>.png (644 × 656 @1) and manifest.json.
import 'dart:io';

import 'kit_reference.dart';

const _outDir = 'packages/feature_wheel/test/fixtures/aspect_chords';

// The disc and the chords are direct children of `<svg class="wheel">`.
const _hide = 'svg.wheel > *:not(.inner):not(.asp) { display: none; }';

Future<void> main() async {
  final chrome = chromePath();
  Directory(_outDir).createSync(recursive: true);
  final temp = Directory.systemTemp.createTempSync('zod_chord_refs_');
  try {
    for (final theme in referenceThemes) {
      for (final table in referenceTables) {
        await renderReference(
          chrome: chrome,
          temp: temp,
          outDir: _outDir,
          filePrefix: 'chords',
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
