/// The order English dates are shown in (L-12), the user's choice in Settings
/// (ZOD-SET-002). Hebrew always shows day.month.year whatever this says; the
/// one date-format rule, `DateFormatRule`, applies that (ZOD-L10-010).
///
/// A plain value with no state, so feature packages can take it as input
/// without importing the app layer (ARCH-3); `DateOrderScope` carries it down
/// the widget tree.
enum DateOrder {
  /// 31/12/2026: the default.
  dayMonthYear,

  /// 12/31/2026.
  monthDayYear,
}
