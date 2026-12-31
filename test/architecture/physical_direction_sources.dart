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

/// Path to the entry. Filled from the audit baseline (plan step 6).
const physicalDirectionAllowList = <String, PhysicalDirectionAllowance>{};
