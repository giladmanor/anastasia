import 'package:anastasia/games/music_lab/pitch/staircase_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

/// A change of the number of beats while the sequence plays froze the app:
/// the stop and the start gave two loops that completed the future of each
/// other without end (a loop of microtasks on the UI thread).
///
/// Caution: an endless loop of microtasks also stops the timer of the test
/// timeout. Run this file with a timeout of the process to find a hang.
void main() {
  for (final labels in [false, true]) {
    final mode = labels ? 'on' : 'off';
    testWidgets('a beats change while the sequence plays does not freeze '
        '(debug labels $mode)', (tester) async {
      final app = MusicTestApp(
        progressWith(instrument: 'grand_piano'),
        0,
        labels,
      );
      await app.pump(tester);
      await app.openPitch(tester);
      await tester.tap(find.byKey(const Key('pitchPlayWithIt')));
      await tester.pumpAndSettle();
      expect(find.byType(StaircaseScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('sequenceCell_0_0')));
      await tester.tap(find.byKey(const Key('sequenceCell_2_4')));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('sequencePlay')));
      await tester.pump(const Duration(seconds: 1));
      for (final beats in [16, 4, 8, 16]) {
        final before = app.midi.notesOn().length;
        await tester.tap(find.byKey(Key('sequenceBeats_$beats')));
        await tester.pump();
        expect(find.byKey(const Key('sequenceStop')), findsOneWidget);
        expect(find.byKey(Key('sequenceCell_${beats - 1}_0')), findsOneWidget);
        // One loop at 100 beats for each minute, with a margin.
        await tester.pump(Duration(milliseconds: 600 * beats + 400));
        final played = app.midi.notesOn().length - before;
        // Two notes in each loop. Two loops at the same time give more.
        expect(played, inInclusiveRange(2, 4));
      }
      await tester.tap(find.byKey(const Key('sequenceStop')));
      await tester.pump(const Duration(seconds: 1));
      final after = app.midi.notesOn().length;
      await tester.pump(const Duration(seconds: 10));
      expect(app.midi.notesOn().length, after);
      expect(find.byKey(const Key('sequencePlay')), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
