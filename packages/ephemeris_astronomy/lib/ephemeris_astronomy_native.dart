/// The native astronomy-engine binding (ZOD-EPH-004). A call loads
/// `libastronomy`, which the build hook produces for Android only: host code may
/// import this library (the app wiring does) but must not call it. The pure
/// types are in `package:ephemeris_astronomy/ephemeris_astronomy.dart`.
library;

export 'src/native_body_state_source.dart';
