import 'styles.dart';

/// One cell of an [XlsxSheet]: a number, a text or a formula with its cached
/// result.
sealed class XlsxCell {
  const XlsxCell({this.style = XlsxStyle.normal});

  /// Index into `cellXfs` (see [XlsxStyle]).
  final int style;
}

/// A numeric constant. Dates are numbers too (days since the 1900 epoch).
final class XlsxNumber extends XlsxCell {
  const XlsxNumber(this.value, {super.style});

  final num value;
}

/// A text constant, written as an inline string (no shared-strings part).
final class XlsxText extends XlsxCell {
  const XlsxText(this.text, {super.style});

  final String text;
}

/// A live formula and the result written next to it, so that a viewer that
/// does not calculate still shows the value (EX-15). [formula] is written
/// without a leading `=`; one that has it is accepted and stripped.
final class XlsxFormula extends XlsxCell {
  const XlsxFormula(this.formula, {required this.cached, super.style});

  final String formula;
  final num cached;
}

/// A live formula whose result is a Boolean, with the cached result written
/// as a Boolean cell (`t="b"`), so a viewer that does not calculate shows
/// `TRUE` or `FALSE` (EX-15). [formula] is written without a leading `=`.
final class XlsxBoolFormula extends XlsxCell {
  const XlsxBoolFormula(this.formula, {required this.cached, super.style});

  final String formula;
  final bool cached;
}

/// A live formula whose result is a text, with the cached result written as a
/// string cell (`t="str"`) so a viewer that does not calculate shows it
/// (EX-15). [formula] is written without a leading `=`; [cached] may be empty.
final class XlsxTextFormula extends XlsxCell {
  const XlsxTextFormula(this.formula, {required this.cached, super.style});

  final String formula;
  final String cached;
}
