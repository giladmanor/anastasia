import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/ui/child_text.dart';
import 'package:anastasia/l10n/app_localizations.dart';
import 'package:anastasia/app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Builds a small app with the Hebrew locale and a profile of [gender].
Widget harness(Gender gender, Widget child) {
  return ProfileScope(
    profile: ChildProfile(id: 'test', gender: gender),
    child: MaterialApp(
      locale: const Locale('he'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  final cases = <String, (GenderedString, String, String)>{
    'tryAgain': (
      (l10n, g) => l10n.tryAgain(g),
      'כמעט! נסה שוב.',
      'כמעט! נסי שוב.',
    ),
    'chooseCell': (
      (l10n, g) => l10n.chooseCell(g),
      'בחר משבצת ריקה.',
      'בחרי משבצת ריקה.',
    ),
    'correct': ((l10n, g) => l10n.correct(g), 'מצוין! צדקת.', 'מצוינת! צדקת.'),
  };

  cases.forEach((key, value) {
    final (text, male, female) = value;

    testWidgets('$key: male form', (tester) async {
      await tester.pumpWidget(harness(Gender.male, ChildText(text)));
      await tester.pumpAndSettle();
      expect(find.text(male), findsOneWidget);
    });

    testWidgets('$key: female form', (tester) async {
      await tester.pumpWidget(harness(Gender.female, ChildText(text)));
      await tester.pumpAndSettle();
      expect(find.text(female), findsOneWidget);
    });
  });
}
