import 'package:gann_core/gann_core.dart';
import 'package:test/test.dart';

void main() {
  test('fixed-offset zones with the same offset are equal', () {
    expect(FixedOffsetTimeZone(120), FixedOffsetTimeZone(120));
    expect(
      FixedOffsetTimeZone(120).hashCode,
      FixedOffsetTimeZone(120).hashCode,
    );
    expect(FixedOffsetTimeZone(120), isNot(FixedOffsetTimeZone(0)));
  });

  test('the device zone equals itself, however it is made', () {
    expect(const DeviceTimeZone(), DeviceTimeZone());
    expect(const DeviceTimeZone().hashCode, DeviceTimeZone().hashCode);
    expect(const DeviceTimeZone(), isNot(FixedOffsetTimeZone(0)));
  });
}
