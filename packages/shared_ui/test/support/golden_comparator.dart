// ZOD-UI-015, test only: the golden comparator. Pixel-exact (Flutter's
// `LocalFileComparator` has no tolerance); an update is refused unless the
// update tool supplied a reason (docs/ui-goldens.md); a failure image goes to
// `failures/<Component>/<name>_<kind>.png`, because Flutter's default names a
// file by its last path segment only, so every component's `states.dark-en`
// would overwrite the others.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The environment variable `tool/goldens/update.dart` sets for its child.
const goldenUpdateReasonVariable = 'ZODIANN_GOLDEN_UPDATE_REASON';

class ZodiannGoldenComparator extends LocalFileComparator {
  /// [testFile] fixes the base directory; [environment] defaults to the
  /// process environment.
  ZodiannGoldenComparator(super.testFile, {Map<String, String>? environment})
    : _environment = environment ?? Platform.environment;

  final Map<String, String> _environment;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final reason = _environment[goldenUpdateReasonVariable];
    if (reason == null || reason.trim().isEmpty) {
      throw StateError(
        'Goldens are updated only with the update tool: '
        'dart run tool/goldens/update.dart --reason "<why>" '
        '(see docs/ui-goldens.md). Refused to write $golden.',
      );
    }
    await super.update(golden, imageBytes);
  }

  @override
  File getFailureFile(String failure, Uri golden, Uri basedir) {
    final segments = golden.pathSegments;
    final component = segments.length > 1 ? segments[segments.length - 2] : '';
    final name = segments.last.replaceFirst(RegExp(r'\.png$'), '');
    final folder = component.isEmpty ? 'failures/' : 'failures/$component/';
    return File.fromUri(basedir.resolve('$folder${name}_$failure.png'));
  }
}
