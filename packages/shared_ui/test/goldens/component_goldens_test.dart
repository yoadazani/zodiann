// ZOD-UI-015: the golden runner. One test per spec × case × combination
// (dark/light × EN/HE), each compared with its committed PNG. Windows only
// (docs/ui-goldens.md). Regenerate only through
// `dart run tool/goldens/update.dart --reason "<why>"`.
import 'specs/all_specs.dart';
import '../support/golden_harness.dart';

void main() {
  for (final spec in allGoldenSpecs) {
    defineGoldenSpec(spec);
  }
}
