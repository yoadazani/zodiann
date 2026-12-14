// ZOD-NFR-002: the app over the full load, for a drag by hand. From
// apps/astro_mobile:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true -t integration_test/support/full_load_app.dart
// Check that the APK's package is com.zodiann.app.devicetest before
// `adb install`, so the installed app is left alone.
import 'package:astro_mobile/main.dart';

import 'full_load.dart';

Future<void> main() => startZodiann(ephemeris: fullLoadDependencies());
