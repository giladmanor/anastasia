import 'dart:math';

import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/dynamics/dynamics_module_screen.dart';
import 'package:anastasia/games/music_lab/logic/dynamics.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final DynamicsConfig config = musicData.dynamics;

/// The velocities of the notes on the demonstration channel.
List<int> demoVelocities(MusicTestApp app) => [
  for (final e in app.midi.events)
    if (e.startsWith('on ${MidiChannels.demo} ')) int.parse(e.split(' ')[3]),
];

void main() {
  group('DynamicsConfig', () {
    test('reads the data of the repository', () {
      expect(config.taskInstrument, 'grand_piano');
      expect(config.loudSoftDifferences, [80, 60, 40, 28]);
      expect(config.matchLevels, hasLength(3));
      expect(config.mastery.task, DynamicsTasks.loudSoft);
      expect(
        musicData.instruments.instrument(config.taskInstrument),
        isNotNull,
      );
    });

    test('gives all the errors in one exception', () {
      expect(
        () => DynamicsConfig.parse('bpm: 1\n', name: 'bad.yaml'),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.length,
            'errors',
            greaterThan(5),
          ),
        ),
      );
    });
  });

  group('dynamics questions', () {
    test('"Which is louder?" has the difference of the step', () {
      final r = Random(1);
      for (var i = 0; i < 30; i++) {
        final q = loudSoftQuestion(75, 40, r);
        expect((q.first - q.second).abs(), 40);
        expect([q.first, q.second][q.answer], 115 - 20);
      }
    });

    test('"Louder or softer?" goes in the direction of the answer', () {
      final r = Random(5);
      for (var i = 0; i < 40; i++) {
        final q = rampQuestion(5, 75, 60, i.isEven, r);
        final v = q.velocities;
        switch (q.answer) {
          case RampAnswer.louder:
            expect(v.last - v.first, 60);
          case RampAnswer.softer:
            expect(v.first - v.last, 60);
          case RampAnswer.steady:
            expect(v.toSet(), {75});
            expect(q.options, contains(RampAnswer.steady));
        }
        if (i.isOdd) expect(q.options, hasLength(2));
      }
    });

    test('"Find the loud note" has one loud note', () {
      final q = accentQuestion(4, 55, 25, Random(2));
      expect(q.velocities.where((v) => v == 80), hasLength(1));
      expect(q.velocities[q.answer], 80);
    });

    test('checkHill', () {
      expect(checkHill([40, 75, 115, 75, 40]), HillCheck.ok);
      expect(checkHill([40, 115, 115, 40]), HillCheck.ok);
      expect(checkHill([75, 75, 75]), HillCheck.flat);
      expect(checkHill([40, 75, 115]), HillCheck.notHill);
      expect(checkHill([115, 75, 40]), HillCheck.notHill);
      expect(checkHill([40, 115, 40, 115, 40]), HillCheck.notHill);
      expect(checkHill([75, 40, 115, 40]), HillCheck.notHill);
    });

    test('swellValues goes up and down', () {
      expect(swellValues(0, 100, 4), [0, 25, 50, 75, 100, 75, 50, 25, 0]);
    });
  });

  group('Dynamics UI', () {
    testWidgets('the swell changes the expression (CC11)', (tester) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      expect(find.byType(DynamicsModuleScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('dynamicsHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dynSwell')));
      await tester.pump(const Duration(seconds: 5));
      final cc = [
        for (final e in app.midi.events)
          if (e.startsWith('cc11 ${MidiChannels.demo} '))
            int.parse(e.split(' ')[2]),
      ];
      expect(cc.length, greaterThan(config.swellSteps));
      expect(cc.reduce(max), 127);
      expect(cc.contains(config.swell[0]), isTrue);
      expect(cc.last, 127, reason: 'the expression goes back to full');
      await tester.pumpAndSettle();
    });

    testWidgets('the bear plays loud and the chick plays soft', (tester) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      await tester.tap(find.byKey(const Key('dynamicsHearIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dynLoudSoft')));
      await tester.pump(const Duration(seconds: 8));
      final n = config.hearTune.length;
      final v = demoVelocities(app);
      expect(v, [
        ...List.filled(n, config.hearLoud),
        ...List.filled(n, config.hearSoft),
      ]);
      // The notes stay the same: only the loudness changes.
      final keys = app.midi.notesOn(MidiChannels.demo);
      expect(keys.sublist(0, n), keys.sublist(n));
      await tester.pumpAndSettle();
    });

    testWidgets('"Which is louder?": a correct answer gives a star', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      await app.openTask(tester, DynamicsTasks.loudSoft);
      await tester.pump(const Duration(seconds: 8));
      final v = demoVelocities(app);
      final n = config.loudSoftTune.length;
      expect(v, hasLength(2 * n));
      final answer = v.first > v[n] ? 0 : 1;
      await tester.tap(find.byKey(Key('choice_$answer')));
      await tester.pump();
      expect(app.attempts.single['module'], 'dynamics');
      expect(app.attempts.single['correct'], isTrue);
      expect(app.stored.stars, 1);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Match the loudness": a try plays, "Check" answers', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      await app.openTask(tester, DynamicsTasks.matchLevel);
      await tester.pump(const Duration(seconds: 4));
      final target = demoVelocities(app).last;
      final answer = config.matchLevels.first.indexOf(target);
      expect(answer, isNonNegative);
      await tester.tap(find.byKey(Key('choice_$answer')));
      await tester.pump(const Duration(seconds: 2));
      expect(demoVelocities(app).last, target);
      await tester.tap(find.byKey(const Key('choiceCheck')));
      await tester.pump();
      expect(app.attempts.single['correct'], isTrue);
      expect(app.stored.musicModules['dynamics']!['passed'], ['match_level']);
      await tester.pump(const Duration(seconds: 8));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"The loudness hill" checks the shape', (tester) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      await app.openTask(tester, DynamicsTasks.hill);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 8));
      expect(app.tts.spoken.last, contains('באותה עוצמה'));
      // Values 0, 1, 2, 2, 1, 0: up to the top, then down.
      for (final (slot, taps) in [(1, 1), (2, 2), (3, 2), (4, 1)]) {
        for (var t = 0; t < taps; t++) {
          await tester.tap(find.byKey(Key('slot_$slot')));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.tap(find.byKey(const Key('slotDone')));
      await tester.pump(const Duration(seconds: 8));
      expect(app.tts.spoken.last, contains('גבעה'));
      expect(app.attempts, hasLength(1));
      expect(app.attempts.single['correct'], isFalse);
      final levels = config.hillLevels;
      expect(demoVelocities(app).sublist(demoVelocities(app).length - 6), [
        levels[0],
        levels[1],
        levels[2],
        levels[2],
        levels[1],
        levels[0],
      ]);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the toy: the slider sets the velocity and the expression', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'dynamics');
      await tester.tap(find.byKey(const Key('dynamicsPlayWithIt')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('loudKey_0')));
      await tester.pump();
      final middle = int.parse(
        app.midi.events.lastWhere((e) => e.startsWith('on 1 ')).split(' ')[3],
      );
      await tester.drag(
        find.byKey(const Key('loudnessSlider')),
        const Offset(-2000, 0),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('loudKey_0')));
      await tester.pump();
      final soft = int.parse(
        app.midi.events.lastWhere((e) => e.startsWith('on 1 ')).split(' ')[3],
      );
      expect(soft, lessThan(middle));
      expect(soft, config.minVelocity);
      // Hold the long note: the slider changes CC11 at once.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('loudHold'))),
      );
      await tester.pump();
      expect(app.midi.events, contains('cc11 1 20'));
      await gesture.up();
      await tester.pump();
      expect(app.midi.events.last, 'cc11 1 127');
      await tester.pumpAndSettle();
    });
  });
}
