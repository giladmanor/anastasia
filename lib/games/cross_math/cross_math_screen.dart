import 'package:material_ui/material_ui.dart';

import '../../core/ui/child_text.dart';
import '../../core/ui/math_expression.dart';
import '../../l10n/app_localizations.dart';

/// A placeholder screen for game 1 (cross math). M4 adds the game.
class CrossMathScreen extends StatelessWidget {
  const CrossMathScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.crossMathName)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ChildText(
              (l10n, gender) => l10n.fillMissing(gender),
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            MathExpression('25 + 13 = 38', style: textTheme.displaySmall),
            MathExpression('62 - 25 = 37', style: textTheme.displaySmall),
            const SizedBox(height: 24),
            Text(l10n.comingSoon),
          ],
        ),
      ),
    );
  }
}
