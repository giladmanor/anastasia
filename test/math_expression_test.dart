import 'package:anastasia/core/ui/math_expression.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('MathExpression is LTR inside an RTL layout', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: MathExpression('25 + 13 = 38')),
      ),
    );

    final paragraph = tester.renderObject<RenderParagraph>(
      find.text('25 + 13 = 38'),
    );
    expect(paragraph.textDirection, TextDirection.ltr);

    // The first number must be on the left of the result.
    final first = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );
    final last = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 10, extentOffset: 12),
    );
    expect(first.single.left, lessThan(last.single.left));
  });

  testWidgets('MathExpression shows the minus sign U+2212', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: MathExpression('62 - 25 = 37'),
      ),
    );

    expect(find.text('62 − 25 = 37'), findsOneWidget);
    expect(find.text('62 - 25 = 37'), findsNothing);
  });
}
