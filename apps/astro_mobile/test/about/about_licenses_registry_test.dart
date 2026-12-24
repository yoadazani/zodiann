// ZOD-ABT-007 (ZOD-FND-007 note): the five bundled font families' OFL texts are
// registered with Flutter's LicenseRegistry, so a standard licence page lists
// them. Reads the real bundled assets.
import 'package:astro_mobile/src/about/about_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the five font licences are in the registry, with their OFL text',
    () async {
      registerBundledFontLicenses();
      final entries = await LicenseRegistry.licenses
          .where((e) => e.packages.any(kBundledFontFamilies.contains))
          .toList();
      final names = {for (final e in entries) ...e.packages};
      expect(names, kBundledFontFamilies.toSet());
      expect(kBundledFontFamilies, hasLength(5));
      for (final e in entries) {
        final text = e.paragraphs.map((p) => p.text).join('\n');
        expect(
          text,
          contains('SIL OPEN FONT LICENSE Version 1.1'),
          reason: e.packages.join(),
        );
        expect(text, contains('Copyright'), reason: e.packages.join());
      }
    },
  );

  test('registering twice does not duplicate the entries', () async {
    registerBundledFontLicenses();
    registerBundledFontLicenses();
    final entries = await LicenseRegistry.licenses
        .where((e) => e.packages.contains('Noto Sans Symbols 2'))
        .toList();
    expect(entries, hasLength(1));
  });
}
