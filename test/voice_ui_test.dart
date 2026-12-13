import 'package:anastasia/app/app.dart';
import 'package:anastasia/core/debug/debug_labels_store.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/core/settings/voice_check_screen.dart';
import 'package:anastasia/core/tts/tts_service.dart';
import 'package:anastasia/core/tts/voice_check_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_tts.dart';
import 'support/test_profiles.dart';

void main() {
  group('Home screen voice', () {
    testWidgets('The voice speaks the greeting for a girl', (tester) async {
      final tts = FakeTtsService();
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tts.spoken, ['שלום נועה! בואי נפתור תשבץ מספרים.']);
      expect(find.byKey(const Key('speakGreetingButton')), findsOneWidget);
    });

    testWidgets('The voice speaks the greeting for a boy', (tester) async {
      final tts = FakeTtsService();
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf([dan]),
        ),
      );
      await tester.pumpAndSettle();
      expect(tts.spoken, ['שלום דן! בוא נפתור תשבץ מספרים.']);
    });

    testWidgets('The speaker button speaks the greeting again', (tester) async {
      final tts = FakeTtsService();
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('speakGreetingButton')));
      await tester.pumpAndSettle();
      expect(tts.spoken, hasLength(2));
    });
  });

  group('First-run voice check', () {
    testWidgets('A missing voice opens the voice check one time', (
      tester,
    ) async {
      final tts = FakeTtsService(result: VoiceStatus.hebrewMissing);
      final store = MemoryVoiceCheckStore();
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: store,
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VoiceCheckScreen), findsOneWidget);
      expect(
        find.byKey(const Key('voiceStatus_hebrewMissing')),
        findsOneWidget,
      );
      expect(find.text('להמשיך בלי קול'), findsOneWidget);
      expect(find.byKey(const Key('voiceMacSettingsButton')), findsOneWidget);

      // The parent continues without a voice. The game is not blocked.
      await tester.tap(find.byKey(const Key('voiceCloseButton')));
      await tester.pumpAndSettle();
      expect(find.byType(VoiceCheckScreen), findsNothing);
      expect(find.byKey(const Key('game_cross_math')), findsOneWidget);
      expect(find.byKey(const Key('noVoiceIcon')), findsOneWidget);
      expect(store.dismissed, isTrue);
      expect(tts.spoken, isEmpty);
    });

    testWidgets('After the parent closed it, the check does not open again', (
      tester,
    ) async {
      final tts = FakeTtsService(result: VoiceStatus.hebrewMissing);
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(dismissed: true),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceCheckScreen), findsNothing);
      expect(find.byKey(const Key('noVoiceIcon')), findsOneWidget);
    });

    testWidgets('A ready voice does not open the voice check', (tester) async {
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: FakeTtsService(),
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VoiceCheckScreen), findsNothing);
    });

    testWidgets('Android without the Google engine shows the store step', (
      tester,
    ) async {
      final tts = FakeTtsService(
        result: VoiceStatus.engineMissing,
        platform: TtsPlatform.android,
      );
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('voiceStatus_engineMissing')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('voiceOpenStoreButton')), findsOneWidget);
    });

    testWidgets('Android without Hebrew data shows the install step', (
      tester,
    ) async {
      final tts = FakeTtsService(
        result: VoiceStatus.hebrewMissing,
        platform: TtsPlatform.android,
      );
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('voiceInstallDataButton')), findsOneWidget);
      expect(find.byKey(const Key('voiceTtsSettingsButton')), findsOneWidget);
    });

    testWidgets('"Check again" runs the voice check again', (tester) async {
      final tts = FakeTtsService(result: VoiceStatus.hebrewMissing);
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tts.checks, 1);

      // The parent installs the voice and checks again.
      tts.result = VoiceStatus.ready;
      await tester.tap(find.byKey(const Key('voiceRecheckButton')));
      await tester.pumpAndSettle();
      expect(tts.checks, 2);
      expect(find.byKey(const Key('voiceStatus_ready')), findsOneWidget);
      expect(find.byKey(const Key('voiceTestButton')), findsOneWidget);
    });
  });

  group('Settings screen', () {
    Future<FakeTtsService> openSettings(WidgetTester tester) async {
      final tts = FakeTtsService();
      await tester.pumpWidget(
        AnastasiaApp(
          debugLabelsStore: MemoryDebugLabelsStore(),
          tts: tts,
          voiceCheckStore: MemoryVoiceCheckStore(),
          progressRepository: MemoryProgressRepository(),
          profileRepository: profilesOf(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settingsButton')));
      await tester.pumpAndSettle();
      tts.spoken.clear();
      tts.prepared.clear();
      return tts;
    }

    testWidgets('The test voice button speaks the test sentence', (
      tester,
    ) async {
      final tts = await openSettings(tester);
      await tester.tap(find.byKey(const Key('testVoiceButton')));
      await tester.pumpAndSettle();
      expect(tts.spoken, ['שלום! זה הקול של המשחק. שלוש ועוד ארבע שווה 7.']);
      expect(
        tts.prepared.single,
        'שלום! זה הקול של המשחק. שלוש ועוד ארבע שווה שבע.',
      );
    });

    testWidgets('The voice check opens from the settings', (tester) async {
      final tts = await openSettings(tester);
      await tester.tap(find.byKey(const Key('voiceCheckButton')));
      await tester.pumpAndSettle();
      expect(find.byType(VoiceCheckScreen), findsOneWidget);
      expect(find.byKey(const Key('voiceStatus_ready')), findsOneWidget);

      await tester.tap(find.byKey(const Key('voiceTestButton')));
      await tester.pumpAndSettle();
      expect(tts.spoken, hasLength(1));
      expect(find.text('שמעתם את המשפט?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('voiceHeardYes')));
      await tester.pumpAndSettle();
      expect(find.text('מצוין. הקול עובד.'), findsOneWidget);
    });
  });
}
