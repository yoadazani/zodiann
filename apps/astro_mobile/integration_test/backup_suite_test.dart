// ZOD-EPH-006: every device test of the astronomy-engine backup in one build, so
// that one test app is installed on the phone. Build it as the application id
// com.zodiann.app.devicetest and follow "Phone testing: no data loss"
// (docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md):
//
//   flutter build apk --debug --target-platform android-arm64 \
//     -PzodiannDeviceTest=true -t integration_test/backup_suite_test.dart
//
// The swiss_startup group stays last: it deletes the data directory that the
// speed comparison copies its files into.
import 'package:flutter_test/flutter_test.dart';

import 'astronomy_accuracy_test.dart' as accuracy;
import 'astronomy_moon_derivative_test.dart' as moon_derivative;
import 'astronomy_retarded_velocity_test.dart' as retarded_velocity;
import 'astronomy_speed_vs_swiss_test.dart' as speed_vs_swiss;
import 'astronomy_time_path_test.dart' as time_path;
import 'backup_difference_test.dart' as difference;
import 'swiss_startup_test.dart' as swiss_startup;

void main() {
  group('astronomy_accuracy', accuracy.main);
  group('astronomy_time_path', time_path.main);
  group('astronomy_moon_derivative', moon_derivative.main);
  group('astronomy_retarded_velocity', retarded_velocity.main);
  group('astronomy_speed_vs_swiss', speed_vs_swiss.main);
  group('backup_difference', difference.main);
  group('swiss_startup', swiss_startup.main);
}
