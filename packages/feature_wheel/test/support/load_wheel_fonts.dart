import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_ui/shared_ui.dart';

import 'repo_root.dart';

/// The glyph fonts the sign ring draws with, by family, relative to
/// `packages/shared_ui/assets/fonts/`.
const _glyphFontFiles = {
  ZodiannFonts.notoSansSymbols: [
    'noto-sans-symbols/NotoSansSymbols-Regular.ttf',
  ],
  ZodiannFonts.notoSansSymbols2: [
    'noto-sans-symbols-2/NotoSansSymbols2-Regular.ttf',
  ],
  ZodiannFonts.notoSans: ['noto-sans/NotoSans-Regular.ttf'],
};

/// The text faces the degree labels draw with (Regular only: `micro` is 400).
const _textFontFiles = {
  ZodiannFonts.plexSans: ['ibm-plex-sans/IBMPlexSans-Regular.ttf'],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Regular.ttf',
  ],
};

/// Loads the text faces the degree labels use, under the same names as
/// [loadWheelGlyphFonts] (which is unchanged, so the sign-ring tests keep
/// loading exactly what they load).
Future<void> loadWheelTextFonts() => _load(_textFontFiles);

/// The faces the body markers' labels draw with, Regular and SemiBold in one
/// load per family.
const _bodyFontFiles = {
  ZodiannFonts.plexSans: [
    'ibm-plex-sans/IBMPlexSans-Regular.ttf',
    'ibm-plex-sans/IBMPlexSans-SemiBold.ttf',
  ],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Regular.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-SemiBold.ttf',
  ],
};

/// Loads the faces of the body degree labels (weight 600).
Future<void> loadWheelBodyFonts() => _load(_bodyFontFiles);

/// Loads the glyph fonts under the names the engine uses for package fonts
/// (`packages/shared_ui/<family>`); `flutter_test` loads no font manifest.
/// Paths resolve from [repoRoot], so this works from the repo root and from
/// the package directory.
Future<void> loadWheelGlyphFonts() => _load(_glyphFontFiles);

Future<void> _load(Map<String, List<String>> files) async {
  final base = '${repoRoot().path}/packages/shared_ui/assets/fonts';
  for (final MapEntry(key: family, value: paths) in files.entries) {
    final loader = FontLoader('packages/${ZodiannFonts.package}/$family');
    for (final path in paths) {
      final bytes = File('$base/$path').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

/// The Light faces the readout's degree draws with (weight 300).
const _lightFontFiles = {
  ZodiannFonts.plexSans: ['ibm-plex-sans/IBMPlexSans-Light.ttf'],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Light.ttf',
  ],
};

/// Loads the faces of the "under the pointer" degree (ZOD-WHL-009).
Future<void> loadWheelLightFonts() => _load(_lightFontFiles);

/// The Medium faces, with Regular, that the step control's label and segments
/// draw with (ZOD-WHL-015).
const _mediumFontFiles = {
  ZodiannFonts.plexSans: [
    'ibm-plex-sans/IBMPlexSans-Regular.ttf',
    'ibm-plex-sans/IBMPlexSans-Medium.ttf',
  ],
  ZodiannFonts.plexSansHebrew: [
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Regular.ttf',
    'ibm-plex-sans-hebrew/IBMPlexSansHebrew-Medium.ttf',
  ],
};

/// Loads the faces of the step control (weight 500).
Future<void> loadWheelMediumFonts() => _load(_mediumFontFiles);
