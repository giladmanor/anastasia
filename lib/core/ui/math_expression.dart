import 'package:material_ui/material_ui.dart';

/// The minus sign U+2212. The ASCII hyphen-minus is too short for a child.
const String minusSign = '−';

/// Shows a math expression, for example `25 + 13 = 38`, as a left-to-right run.
///
/// The app layout is RTL. Hebrew schoolbooks write expressions from left to
/// right. This widget sets the LTR direction, so the bidi algorithm does not
/// move or mirror the signs. Use this widget for each expression on screen.
class MathExpression extends StatelessWidget {
  const MathExpression(this.expression, {super.key, this.style});

  /// The expression. The widget changes each ASCII `-` to U+2212.
  final String expression;
  final TextStyle? style;

  /// Returns the text that the widget shows.
  static String normalize(String expression) =>
      expression.replaceAll('-', minusSign);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        normalize(expression),
        textDirection: TextDirection.ltr,
        style: style,
      ),
    );
  }
}
