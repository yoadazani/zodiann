// ZOD-UI-015: every golden spec. A new component adds its spec to a family
// file and that family to this list (docs/ui-goldens.md); the coverage guard
// fails until it does.
import '../../support/golden_harness.dart';
import 'actions_specs.dart';
import 'display_specs.dart';
import 'inputs_specs.dart';
import 'navigation_specs.dart';
import 'overlays_specs.dart';

final List<GoldenSpec> allGoldenSpecs = [
  ...displaySpecs,
  ...actionsSpecs,
  ...inputsSpecs,
  ...overlaysSpecs,
  ...navigationSpecs,
];
