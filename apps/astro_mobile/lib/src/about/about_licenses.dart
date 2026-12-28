import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What an [AboutLicense] tag stands for.
enum AboutLicenseKind {
  /// One or more pub packages; the licence is the one the third-party
  /// inventory records for each.
  package,

  /// A component bundled outside pub: Swiss Ephemeris and astronomy-engine.
  bundled,

  /// A bundled font family; the licence is its `OFL.txt`.
  font,
}

/// One tag of the About screen's Open-source licenses panel (ZOD-ABT-007).
///
/// The names and licence identifiers are proper names, never translated. The
/// tests keep this list in step with the declared dependencies, the
/// third-party inventory and the ZOD-FND-010 decision (plan D4, D5).
@immutable
class AboutLicense {
  const AboutLicense.package(this.name, this.licenseId, this.packages)
    : kind = AboutLicenseKind.package,
      fontDir = null;

  const AboutLicense.bundled(this.name, this.licenseId)
    : kind = AboutLicenseKind.bundled,
      packages = const [],
      fontDir = null;

  const AboutLicense.font(this.name, this.fontDir)
    : kind = AboutLicenseKind.font,
      licenseId = 'OFL-1.1',
      packages = const [];

  /// The component's name as its project writes it.
  final String name;

  /// The SPDX identifier of its licence, as recorded; Swiss Ephemeris carries
  /// `AGPL` with no version because the vendor notice names none (FND-015 Q5).
  final String licenseId;

  /// The pub packages the tag stands for.
  final List<String> packages;

  /// What the tag stands for.
  final AboutLicenseKind kind;

  /// For a font, its folder under `packages/shared_ui/assets/fonts`.
  final String? fontDir;

  /// The tag's text: `Name · LICENSE` (plan D1).
  String get label => '$name \u00B7 $licenseId';

  /// The asset key of a font's licence text.
  String? get fontLicenseAsset => fontDir == null
      ? null
      : 'packages/shared_ui/assets/fonts/$fontDir/OFL.txt';
}

/// The Open-source licenses list: every declared runtime dependency of the app
/// and the workspace packages it reaches, and every bundled component. The
/// kit's baseline comes first, in its order; fonts come last.
const List<AboutLicense> kAboutLicenses = [
  AboutLicense.bundled('Swiss Ephemeris', 'AGPL'),
  AboutLicense.bundled('astronomy-engine', 'MIT'),
  AboutLicense.package('Flutter', 'BSD-3-Clause', ['flutter']),
  AboutLicense.package('Riverpod', 'MIT', ['flutter_riverpod', 'riverpod']),
  AboutLicense.package('go_router', 'BSD-3-Clause', ['go_router']),
  AboutLicense.package('drift', 'MIT', ['drift']),
  AboutLicense.package('sqlite3', 'MIT', ['sqlite3']),
  AboutLicense.package('shared_preferences', 'BSD-3-Clause', [
    'shared_preferences',
  ]),
  AboutLicense.package('path_provider', 'BSD-3-Clause', ['path_provider']),
  AboutLicense.package('intl', 'BSD-3-Clause', ['intl']),
  AboutLicense.package('material_ui', 'BSD-3-Clause', ['material_ui']),
  AboutLicense.package('share_plus', 'BSD-3-Clause', ['share_plus']),
  AboutLicense.package('file_picker', 'MIT', ['file_picker']),
  AboutLicense.package('flutter_timezone', 'Apache-2.0', ['flutter_timezone']),
  // `posix` (a dependency of archive) has no tag: it is in the closure but not
  // linked into the release build (docs/privacy/dependency-audit.md).
  AboutLicense.package('archive', 'MIT', ['archive']),
  AboutLicense.package('ffi', 'BSD-3-Clause', ['ffi']),
  AboutLicense.package('logging', 'BSD-3-Clause', ['logging']),
  AboutLicense.package('meta', 'BSD-3-Clause', ['meta']),
  AboutLicense.font('IBM Plex Sans', 'ibm-plex-sans'),
  AboutLicense.font('IBM Plex Sans Hebrew', 'ibm-plex-sans-hebrew'),
  AboutLicense.font('Noto Sans', 'noto-sans'),
  AboutLicense.font('Noto Sans Symbols', 'noto-sans-symbols'),
  AboutLicense.font('Noto Sans Symbols 2', 'noto-sans-symbols-2'),
];

/// The bundled font families whose OFL text is registered with the licence
/// registry, as the registry's package names.
List<String> get kBundledFontFamilies => [
  for (final l in kAboutLicenses)
    if (l.kind == AboutLicenseKind.font) l.name,
];

bool _fontLicensesRegistered = false;

/// Registers the OFL text of each bundled font family with Flutter's
/// [LicenseRegistry] (ZOD-FND-007 note: "register and show all five"), so a
/// standard licence page lists them. Idempotent. The text is read from the
/// font's own `OFL.txt` asset when the registry is read, never at startup.
/// A missing `OFL.txt` is a build error (the data test and the registry test
/// read all five), so a failed load is not swallowed here.
void registerBundledFontLicenses({AssetBundle? bundle}) {
  if (_fontLicensesRegistered) return;
  _fontLicensesRegistered = true;
  LicenseRegistry.addLicense(() async* {
    final source = bundle ?? rootBundle;
    for (final l in kAboutLicenses) {
      final asset = l.fontLicenseAsset;
      if (asset == null) continue;
      yield LicenseEntryWithLineBreaks([
        l.name,
      ], await source.loadString(asset));
    }
  });
}
