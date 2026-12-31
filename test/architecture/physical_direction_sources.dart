// The ZOD-L10-004 allow-list: production files that keep a physical-direction
// layout property, each with the form, how many times, and why. Only the two
// LTR-always drawings qualify (L-5); a stale or miscounted entry fails
// `physical_direction_source_test`.

/// The closed set of reasons an entry may give.
const physicalDirectionReasons = <String>{
  'ZOD-WHL-001', // the wheel drawing is left to right in both languages
  'ZOD-SQR-016', // the square drawing is left to right in both languages
};

class PhysicalDirectionAllowance {
  const PhysicalDirectionAllowance(this.form, this.count, this.reason);

  /// A form name as reported by `physicalDirectionUses`.
  final String form;
  final int count;
  final String reason;
}

/// Path to the entry. From the audit baseline (plan step 2): after the
/// conversions this is the only production file that still needs one.
const physicalDirectionAllowList = <String, PhysicalDirectionAllowance>{
  // The axis labels sit on the four compass sides of a left-to-right drawing:
  // west is the physical left and east the physical right, in both languages.
  'packages/feature_square/lib/src/layout/square_axis_frame.dart':
      PhysicalDirectionAllowance('Positioned(left/right)', 4, 'ZOD-SQR-016'),
};
