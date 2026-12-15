import 'dart:convert';

import 'package:anastasia/core/profiles/profile_controller.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:anastasia/games/cross_math/logic/hint_models.dart';
import 'package:anastasia/games/cross_math/logic/hint_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final seen = DateTime.utc(2026, 12, 1, 10);

  group('ProfileProgress hint data', () {
    test('the JSON format keeps the hint families and the intro flag', () {
      final progress = ProfileProgress(profileId: 'p1')
        ..hintFamilies['add_carry'] = {'level': 2, 'streak': 1}
        ..hintIntroSeen = true;
      final text = jsonEncode(progress.toJson());
      final back = ProfileProgress.fromJson(
        jsonDecode(text) as Map<String, Object?>,
      );
      expect(back.hintFamilies, {
        'add_carry': {'level': 2, 'streak': 1},
      });
      expect(back.hintIntroSeen, isTrue);
      expect(jsonEncode(back.toJson()), text);
    });

    test('a version 1 record has no hint data after the migration', () {
      final json =
          ProfileProgress(profileId: 'p1', levelId: 'level_02').toJson()
            ..['format'] = 1
            ..remove('hint_families')
            ..remove('hint_intro_seen');
      json['stars'] = 5;
      final progress = ProfileProgress.fromJson(json);
      expect(progress.stars, 5);
      // The old level goes to the legacy level (format 5).
      expect(progress.levelId, isNull);
      expect(progress.legacyLevelId, 'level_02');
      expect(progress.hintFamilies, isEmpty);
      expect(progress.hintIntroSeen, isFalse);
      expect(progress.toJson()['format'], ProfileProgress.formatVersion);
    });

    test('hint data of the wrong type is not read', () {
      final json = ProfileProgress(profileId: 'p1').toJson()
        ..['hint_families'] = [1, 2];
      expect(() => ProfileProgress.fromJson(json), throwsFormatException);
      final flag = ProfileProgress(profileId: 'p1').toJson()
        ..['hint_intro_seen'] = 'yes';
      expect(() => ProfileProgress.fromJson(flag), throwsFormatException);
    });
  });

  group('ProgressHintStore', () {
    test('writes the records to the progress and saves', () async {
      final repository = MemoryProgressRepository();
      final progress = await repository.load('p1');
      final store = ProgressHintStore(progress, repository.save);
      expect(store.read('p1', 'add_carry'), isNull);
      expect(store.introSeen('p1'), isFalse);

      store.write(
        'p1',
        'add_carry',
        HintFamilyRecord(level: HintLevel.l2, streak: 1, lastSeen: seen),
      );
      store.markIntroSeen('p1');
      expect(repository.saves, 2);

      // A restart: the store of the loaded progress has the same data.
      final again = ProgressHintStore(await repository.load('p1'));
      final record = again.read('p1', 'add_carry')!;
      expect(record.level, HintLevel.l2);
      expect(record.streak, 1);
      expect(record.lastSeen, seen);
      expect(again.introSeen('p1'), isTrue);
    });

    test('the fading rules save the level through the store', () async {
      final repository = MemoryProgressRepository();
      final progress = await repository.load('p1');
      final fading = HintFading(
        ProgressHintStore(progress, repository.save),
        'p1',
        clock: () => seen,
      );
      for (var i = 0; i < HintFading.streakToFade; i++) {
        fading.correctWithoutHint('add_carry');
      }
      final stored = await repository.load('p1');
      expect(
        HintFading(ProgressHintStore(stored), 'p1').levelOf('add_carry'),
        HintLevel.l2,
      );
    });

    test('a different profile ID does not read or change the data', () {
      final progress = ProfileProgress(profileId: 'p1')
        ..hintFamilies['f'] = {'level': 0}
        ..hintIntroSeen = true;
      var saves = 0;
      final store = ProgressHintStore(progress, (_) => saves++);
      expect(store.read('p2', 'f'), isNull);
      expect(store.introSeen('p2'), isFalse);
      store.write('p2', 'g', const HintFamilyRecord(level: HintLevel.l1));
      store.markIntroSeen('p2');
      expect(progress.hintFamilies.keys, ['f']);
      expect(saves, 0);
    });

    test('a reset of the progress also resets the hint levels', () async {
      final repository = MemoryProgressRepository();
      final store = ProgressHintStore(
        await repository.load('p1'),
        repository.save,
      );
      store.write('p1', 'f', const HintFamilyRecord(level: HintLevel.l0));
      store.markIntroSeen('p1');
      await repository.reset('p1');
      final fresh = ProgressHintStore(await repository.load('p1'));
      expect(fresh.read('p1', 'f'), isNull);
      expect(fresh.introSeen('p1'), isFalse);
    });

    test('a delete of the profile also deletes the hint levels', () async {
      final progress = MemoryProgressRepository();
      final ids = ['a1', 'b2'];
      final controller = ProfileController(
        repository: MemoryProfileRepository(),
        progress: progress,
        newId: () => ids.removeAt(0),
      );
      await controller.load();
      final dan = await controller.add(name: 'Dan', gender: Gender.male);
      final noa = await controller.add(name: 'Noa', gender: Gender.female);
      for (final id in [dan.id, noa.id]) {
        ProgressHintStore(
          await progress.load(id),
          progress.save,
        ).write(id, 'f', const HintFamilyRecord(level: HintLevel.l1));
      }
      await controller.delete(dan.id);
      expect(progress.data, isNot(contains(dan.id)));
      expect(
        ProgressHintStore(await progress.load(dan.id)).read(dan.id, 'f'),
        isNull,
      );
      expect(
        ProgressHintStore(await progress.load(noa.id)).read(noa.id, 'f')!.level,
        HintLevel.l1,
      );
    });
  });
}
