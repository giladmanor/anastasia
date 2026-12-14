import 'package:anastasia/core/midi/midi_service.dart';
import 'package:anastasia/games/music_lab/capstone/capstone_screen.dart';
import 'package:anastasia/games/music_lab/logic/capstone.dart';
import 'package:anastasia/games/music_lab/logic/music_data_errors.dart';
import 'package:anastasia/games/music_lab/logic/tune.dart';
import 'package:anastasia/games/music_lab/music_lab_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/music_test_app.dart';

final CapstoneConfig config = musicData.capstone;

MusicTestApp capstoneApp() => MusicTestApp(
  progressWith(
    mastered: {
      'pitch',
      'rhythm',
      'timbre',
      'dynamics',
      'melody',
      'harmony',
      'form',
    },
    instrument: 'grand_piano',
  ),
);

void main() {
  group('CapstoneConfig', () {
    test('reads the data of the repository', () {
      expect(config.partsA, hasLength(3));
      expect(config.partsB, hasLength(3));
      expect(config.forms, contains('aba'));
      expect(config.example.form, 'aba');
      for (final id in [
        config.example.instrument,
        config.chordInstrument,
        config.bassInstrument,
      ]) {
        expect(musicData.instruments.instrument(id), isNotNull, reason: id);
      }
    });

    test('gives all the errors in one exception', () {
      expect(
        () => CapstoneConfig.parse('bpm: 1\n', name: 'bad.yaml'),
        throwsA(
          isA<MusicDataException>().having(
            (e) => e.errors.length,
            'errors',
            greaterThan(5),
          ),
        ),
      );
    });

    test('the parts of a theme follow the plan', () {
      final theme = config.example;
      final parts = config.partsOf(theme);
      expect(parts.map((p) => p.id), ['a1', 'b2', 'a1']);
      final velocities = config.velocitiesOf(theme);
      expect(
        velocities,
        hasLength(parts.fold<int>(0, (sum, p) => sum + p.notes.length)),
      );
      // "grow": the loudness goes up from the start to the end.
      expect(velocities.first, config.dynamic('grow').from);
      expect(velocities.last, config.dynamic('grow').to);
      for (final p in [...config.partsA, ...config.partsB]) {
        expect(tuneEighths(p.notes), 8);
      }
    });
  });

  group('CapstoneRecord', () {
    test('the first theme masters the capstone; old themes go away', () {
      final record = CapstoneRecord();
      expect(record.add(config.example, 2), isTrue);
      expect(record.add(config.start('flute'), 2), isFalse);
      expect(record.add(config.start('violin'), 2), isFalse);
      expect(record.themes.map((t) => t.instrument), ['flute', 'violin']);
      final copy = CapstoneRecord.fromJson(record.toJson());
      expect(copy.toJson(), record.toJson());
      expect(copy.mastered, isTrue);
      expect(
        CapstoneRecord.fromJson({
          'themes': [
            {'form': 1},
          ],
        }).themes,
        isEmpty,
      );
    });
  });

  group('Capstone UI', () {
    testWidgets('the capstone is locked until its four parents', (
      tester,
    ) async {
      final app = MusicTestApp(progressWith(instrument: 'grand_piano'));
      await app.pump(tester);
      await app.openModule(tester, 'capstone');
      expect(find.byType(CapstoneScreen), findsNothing);
    });

    testWidgets('play and save a theme', (tester) async {
      final app = capstoneApp();
      await app.pump(tester);
      await app.openModule(tester, 'capstone');
      expect(find.byType(CapstoneScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('capstoneForm_aba')));
      await tester.tap(find.byKey(const Key('capstoneGroove_march')));
      await tester.tap(find.byKey(const Key('capstoneHarmony')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('capstonePlay')));
      await tester.pump(const Duration(seconds: 10));
      final a = tuneKeys(config.partsA.first.notes);
      final b = tuneKeys(config.partsB.first.notes);
      expect(app.midi.notesOn(), [...a, ...b, ...a]);
      expect(app.midi.notesOn(MidiChannels.drums), hasLength(12));
      expect(app.midi.notesOn(MidiChannels.bass), hasLength(3));
      await tester.tap(find.byKey(const Key('capstoneSave')));
      await tester.pump();
      final themes = app.events.where((e) => e.type == musicThemeEvent);
      expect(themes, hasLength(1));
      final data = themes.single.data;
      expect(data['module'], 'capstone');
      expect(data['form'], 'aba');
      expect(data['groove'], 'march');
      expect(data['harmony'], isTrue);
      expect(data['bars'], 3);
      expect(data['first'], isTrue);
      expect(data.values.whereType<String>(), isNot(contains('נועה')));
      final stored = app.stored;
      expect(stored.stars, 1);
      expect(stored.musicModules['capstone']!['mastered'], isTrue);
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('"Save" plays the theme first', (tester) async {
      final app = capstoneApp();
      await app.pump(tester);
      await app.openModule(tester, 'capstone');
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('capstoneSave')));
      await tester.pump(const Duration(seconds: 10));
      expect(app.midi.notesOn(), isNotEmpty);
      expect(app.events.where((e) => e.type == musicThemeEvent), hasLength(1));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    });

    testWidgets('the example plays with its own instrument', (tester) async {
      final app = capstoneApp();
      await app.pump(tester);
      await app.openModule(tester, 'capstone');
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('capstoneExample')));
      await tester.pump(const Duration(seconds: 12));
      final flute = musicData.instruments.instrument('flute')!;
      expect(
        app.midi.events,
        contains('program ${MidiChannels.child} ${flute.midiProgram}'),
      );
      // After the example, the instrument of the child comes back.
      expect(
        app.midi.events.lastWhere((e) => e.startsWith('program 1 ')),
        'program 1 0',
      );
      expect(app.events.where((e) => e.type == musicThemeEvent), isEmpty);
      await tester.pumpAndSettle();
    });
  });
}
