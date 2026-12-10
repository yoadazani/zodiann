import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_ui/shared_ui.dart';

/// The text faces the square's cells draw with: Regular (the `cell` text role,
/// weight 400), Medium (highlighted cells, weight 500) and SemiBold (the
/// centre, weight 600), relative to `packages/shared_ui/assets/fonts/`.
const _cellFontFiles = {
  ZodiannFonts.plexSans: [
    'ibm-plex-sans/IBMPlexSans-Regular.ttf',
    'ibm-plex-sans/IBMPlexSans-Medium.ttf',
    'ibm-plex-sans/IBMPlexSans-SemiBold.ttf',
  ],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Regular.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Medium.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-SemiBold.ttf',
  ],
};

/// The repository root: the nearest ancestor of the working directory that
/// holds `packages/feature_square`.
Directory _repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    if (Directory('${dir.path}/packages/feature_square').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('No repository root above ${Directory.current.path}');
    }
    dir = parent;
  }
}

/// Loads the faces the cells draw with, under the names the engine
/// uses for package fonts (`flutter_test` loads no font manifest; without
/// them text is measured in the test font, every glyph one em wide).
Future<void> loadCellFonts() async {
  final base = '${_repoRoot().path}/packages/shared_ui/assets/fonts';
  for (final MapEntry(key: family, value: paths) in _cellFontFiles.entries) {
    final loader = FontLoader('packages/${ZodiannFonts.package}/$family');
    for (final path in paths) {
      final bytes = File('$base/$path').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
