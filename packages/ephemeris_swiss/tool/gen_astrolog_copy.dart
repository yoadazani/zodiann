// ZOD-TST-006: writes the device test's constant copy of the Astrolog
// reference's matched longitudes. Offline. Run from this package's root, then
// format the written file:
//
//   dart run tool/gen_astrolog_copy.dart
//   dart format ../../apps/astro_mobile/integration_test/astrolog_reference.dart
//
// Reads ../astro_core/test/fixtures/astrolog_reference.json and writes
// ../../apps/astro_mobile/integration_test/astrolog_reference.dart (a fixture
// is not an app asset, so the device test cannot read the JSON).
import 'dart:convert';
import 'dart:io';

import 'astrolog/astrolog.dart';

void main() {
  final packageRoot = Platform.script.resolve('../');
  final reference = jsonDecode(
    File.fromUri(
      packageRoot.resolve(
        '../astro_core/test/fixtures/astrolog_reference.json',
      ),
    ).readAsStringSync(),
  ) as Map<String, Object?>;
  File.fromUri(
    packageRoot.resolve(
      '../../apps/astro_mobile/integration_test/astrolog_reference.dart',
    ),
  ).writeAsStringSync(astrologCopySource(reference));
  stdout.writeln('wrote the copy of reference version ${reference['version']}');
}
