import 'dart:convert';

import 'package:anastasia/core/adapt/grid_result.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

ProfileProgress sample() {
  final progress = ProfileProgress(profileId: 'p1', levelId: 'level_02')
    ..stars = 7;
  progress
    ..recordAnswer('add_2d_no_carry', AnswerResult.firstTry, seconds: 3.5)
    ..recordAnswer('add_2d_no_carry', AnswerResult.afterWrong, seconds: 8)
    ..recordWrong('add_2d_no_carry')
    ..recordHint('sub_2d_no_borrow')
    ..recordAnswer('sub_2d_no_borrow', AnswerResult.afterHint)
    ..recordGrid(
      GridRecord.fromResult(
        'cm-level_02-5',
        const GridResult(
          levelId: 'level_02',
          blanks: 11,
          firstTryCorrect: 9,
          wrongTries: 2,
          hints: 1,
          time: Duration(seconds: 200),
        ),
        DateTime.utc(2026, 12, 1, 10),
      ),
    );
  return progress;
}

void main() {
  group('ProfileProgress', () {
    test('records the statistics of each skill', () {
      final progress = sample();
      final add = progress.skills['add_2d_no_carry']!;
      expect(add.answers, 2);
      expect(add.firstTry, 1);
      expect(add.wrong, 1);
      expect(add.firstTryRate, 0.5);
      expect(add.seconds, 11.5);
      expect(add.recent, [AnswerResult.firstTry, AnswerResult.afterWrong]);
      final sub = progress.skills['sub_2d_no_borrow']!;
      expect(sub.hints, 1);
      expect(sub.firstTry, 0);
      expect(progress.levelWindow, hasLength(3));
      expect(progress.totalAnswers, 3);
      expect(progress.gridsAtLevel, 1);
    });

    test('keeps at most the last 50 answers in each window', () {
      final progress = ProfileProgress(profileId: 'p');
      for (var i = 0; i < 80; i++) {
        progress.recordAnswer('s', AnswerResult.firstTry);
      }
      expect(progress.levelWindow, hasLength(ProfileProgress.maxRecent));
      expect(
        progress.skills['s']!.recent,
        hasLength(ProfileProgress.maxRecent),
      );
      expect(progress.skills['s']!.answers, 80);
    });

    test('a move to a new level starts the window again', () {
      final progress = sample()..moveToLevel('level_03');
      expect(progress.levelId, 'level_03');
      expect(progress.gridsAtLevel, 0);
      expect(progress.levelWindow, isEmpty);
      // The statistics of the skills and the stars stay.
      expect(progress.stars, 7);
      expect(progress.skills['add_2d_no_carry']!.answers, 2);
    });

    test('the JSON format has a version and gives the same progress back', () {
      final json = sample().toJson();
      expect(json['format'], ProfileProgress.formatVersion);
      final text = jsonEncode(json);
      final back = ProfileProgress.fromJson(
        jsonDecode(text) as Map<String, Object?>,
      );
      expect(jsonEncode(back.toJson()), text);
      expect(back.grids.single.time, DateTime.utc(2026, 12, 1, 10));
      expect(back.grids.single.firstTry, 9);
    });

    test('a version 2 record gets no store data after the migration', () {
      final json = sample().toJson()
        ..['format'] = 2
        ..remove('stars_spent')
        ..remove('owned');
      final back = ProfileProgress.fromJson(json);
      expect(back.stars, 7);
      expect(back.starsSpent, 0);
      expect(back.owned, isEmpty);
      expect(back.starBalance, 7);
      expect(back.toJson()['format'], ProfileProgress.formatVersion);
    });

    test('a version 3 record gets no music data after the migration', () {
      final json = sample().toJson()
        ..['format'] = 3
        ..remove('music_modules')
        ..remove('music_instrument');
      final back = ProfileProgress.fromJson(json);
      expect(back.musicModules, isEmpty);
      expect(back.musicInstrument, isNull);
      expect(back.stars, 7);
      expect(back.toJson()['format'], 4);
    });

    test('the music data goes back and forth', () {
      final progress = sample()
        ..musicInstrument = 'marimba'
        ..musicModules['pitch'] = {'mastered': true, 'hl_level': 2};
      final back = ProfileProgress.fromJson(
        jsonDecode(jsonEncode(progress.toJson())) as Map<String, Object?>,
      );
      expect(back.musicInstrument, 'marimba');
      expect(back.musicModules['pitch'], {'mastered': true, 'hl_level': 2});
    });

    test('bad music data is not read', () {
      expect(
        () => ProfileProgress.fromJson(
          sample().toJson()..['music_modules'] = [1],
        ),
        throwsFormatException,
      );
      expect(
        () => ProfileProgress.fromJson(
          sample().toJson()..['music_instrument'] = 3,
        ),
        throwsFormatException,
      );
    });

    test('the store data goes back and forth', () {
      final progress = sample()
        ..starsSpent = 5
        ..owned.addAll(['pinky', 'roary']);
      final back = ProfileProgress.fromJson(
        jsonDecode(jsonEncode(progress.toJson())) as Map<String, Object?>,
      );
      expect(back.starsSpent, 5);
      expect(back.owned, ['pinky', 'roary']);
      expect(back.starBalance, 2);
    });

    test('a bad owned list is not read', () {
      final json = sample().toJson()..['owned'] = [1];
      expect(() => ProfileProgress.fromJson(json), throwsFormatException);
    });

    test('an unknown format version is not read', () {
      final json = sample().toJson()..['format'] = 99;
      expect(() => ProfileProgress.fromJson(json), throwsFormatException);
    });
  });

  group('MemoryProgressRepository', () {
    test('a profile with no data starts new', () async {
      final repo = MemoryProgressRepository();
      final progress = await repo.load('p1');
      expect(progress.profileId, 'p1');
      expect(progress.levelId, isNull);
      expect(progress.stars, 0);
    });

    test('saves, restores, and resets each profile', () async {
      final repo = MemoryProgressRepository();
      await repo.save(sample());
      await repo.save(ProfileProgress(profileId: 'p2')..stars = 3);
      final restored = await repo.load('p1');
      expect(restored.stars, 7);
      expect(restored.levelId, 'level_02');
      expect((await repo.load('p2')).stars, 3);
      await repo.reset('p1');
      expect((await repo.load('p1')).stars, 0);
      expect((await repo.load('p2')).stars, 3);
    });

    test('data that is not valid gives a new progress', () async {
      final repo = MemoryProgressRepository({
        'p1': '{not json',
        'p2': jsonEncode({'format': 1, 'profile': 'p2'}),
        'p3': jsonEncode(sample().toJson()), // a different profile ID
      });
      for (final id in ['p1', 'p2', 'p3']) {
        final progress = await repo.load(id);
        expect(progress.profileId, id);
        expect(progress.stars, 0);
      }
    });
  });

  group('SharedPreferencesProgressRepository', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('saves the JSON text under the key of the profile', () async {
      final repo = SharedPreferencesProgressRepository();
      final progress = sample();
      final saving = repo.save(progress);
      // A change after the call does not change the saved state.
      progress.stars = 100;
      await saving;
      final text = await SharedPreferencesAsync().getString('progress.p1');
      expect(jsonDecode(text!)['stars'], 7);
      expect((await repo.load('p1')).stars, 7);
    });

    test('the saves go in order, and a reset removes the key', () async {
      final repo = SharedPreferencesProgressRepository();
      final progress = ProfileProgress(profileId: 'p1');
      for (var i = 1; i <= 5; i++) {
        progress.stars = i;
        repo.save(progress);
      }
      expect((await repo.load('p1')).stars, 5);
      await repo.reset('p1');
      expect(await SharedPreferencesAsync().getString('progress.p1'), isNull);
      expect((await repo.load('p1')).stars, 0);
    });
  });
}
