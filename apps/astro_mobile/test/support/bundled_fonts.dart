// Test support: `flutter test` does not load the font manifest, so a test that
// measures real text (a line wrap against the design screenshot) loads the
// bundled IBM Plex files itself, under the names the engine uses for package
// fonts (`packages/shared_ui/<family>`). The same as shared_ui's
// test/support/load_bundled_fonts.dart, reaching the package's assets from the
// app package root (where `flutter test` runs).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_ui/shared_ui.dart';

const _root = '../../packages/shared_ui/assets/fonts';

const _files = {
  ZodiannFonts.plexSans: [
    'ibm-plex-sans/IBMPlexSans-Light.ttf',
    'ibm-plex-sans/IBMPlexSans-Regular.ttf',
    'ibm-plex-sans/IBMPlexSans-Medium.ttf',
    'ibm-plex-sans/IBMPlexSans-SemiBold.ttf',
  ],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Light.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Regular.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Medium.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-SemiBold.ttf',
  ],
};

/// Loads IBM Plex Sans and IBM Plex Sans Hebrew.
Future<void> loadPlexFonts() async {
  for (final MapEntry(key: family, value: paths) in _files.entries) {
    final loader = FontLoader('packages/${ZodiannFonts.package}/$family');
    for (final path in paths) {
      final bytes = File('$_root/$path').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}
