import 'dart:convert';
import 'dart:math';

import 'package:anastasia/core/profiles/profile.dart';
import 'package:anastasia/core/profiles/profile_controller.dart';
import 'package:anastasia/core/profiles/profile_repository.dart';
import 'package:anastasia/core/progress/profile_progress.dart';
import 'package:anastasia/core/progress/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/test_profiles.dart';

void main() {
  group('ProfileBook', () {
    test('The JSON keeps each field and the active ID', () {
      const book = ProfileBook(profiles: [noa, dan], activeId: 'p_dan');
      final json = jsonDecode(jsonEncode(book.toJson()));
      expect(json['format'], 2);
      expect(json['active'], 'p_dan');
      final back = ProfileBook.fromJson(json as Map<String, Object?>);
      expect(back.profiles, [noa, dan]);
      expect(back.active, dan);
    });

    test('Format 2 keeps the session length of a profile', () {
      final book = ProfileBook(
        profiles: [noa.withSessionMinutes(30), dan],
        activeId: 'p_dan',
      );
      final json = jsonDecode(jsonEncode(book.toJson()));
      final profiles = json['profiles'] as List;
      expect(profiles[0]['session_minutes'], 30);
      // No value: the default of the data, so the key is not stored.
      expect((profiles[1] as Map).containsKey('session_minutes'), isFalse);
      final back = ProfileBook.fromJson(json as Map<String, Object?>);
      expect(back.profiles.first.sessionMinutes, 30);
      expect(back.profiles.last.sessionMinutes, isNull);
      // A change of the name keeps the session length.
      expect(back.profiles.first.copyWith(name: 'x').sessionMinutes, 30);
      expect(
        back.profiles.first.withSessionMinutes(null).sessionMinutes,
        isNull,
      );
    });

    test('A format 1 record is readable and gets the default session', () {
      final text = jsonEncode({
        'format': 1,
        'active': 'p_noa',
        'profiles': [
          {'id': 'p_noa', 'name': 'נועה', 'gender': 'female', 'grade': 2},
        ],
      });
      final book = decodeProfiles(text);
      expect(book.profiles.single.id, 'p_noa');
      expect(book.profiles.single.sessionMinutes, isNull);
      // The next save writes format 2.
      expect(book.toJson()['format'], ProfileBook.formatVersion);
    });

    test('A session length that is not valid gives no profiles', () {
      for (final minutes in [
        -1,
        'twenty',
        ChildProfile.maxSessionMinutes + 1,
      ]) {
        final text = jsonEncode({
          'format': 2,
          'profiles': [
            {
              'id': 'p_noa',
              'name': 'נועה',
              'gender': 'female',
              'grade': 2,
              'session_minutes': minutes,
            },
          ],
        });
        expect(decodeProfiles(text).isEmpty, isTrue, reason: '$minutes');
      }
    });

    test('An active ID that is not valid gives the first profile', () {
      const book = ProfileBook(profiles: [noa, dan], activeId: 'gone');
      expect(book.active, noa);
      expect(ProfileBook.empty.active, isNull);
    });

    test('Data that is not valid gives no profiles', () {
      expect(decodeProfiles(null).isEmpty, isTrue);
      expect(decodeProfiles('not json').isEmpty, isTrue);
      expect(decodeProfiles('{"format": 99, "profiles": []}').isEmpty, isTrue);
      final badGender = jsonEncode({
        'format': 1,
        'profiles': [
          {'id': 'p1', 'name': 'א', 'gender': 'other', 'grade': 2},
        ],
      });
      expect(decodeProfiles(badGender).isEmpty, isTrue);
      final twoIds = jsonEncode({
        'format': 1,
        'profiles': [noa.toJson(), noa.toJson()],
      });
      expect(decodeProfiles(twoIds).isEmpty, isTrue);
    });

    test('toString does not show the name of the child', () {
      expect(noa.toString(), isNot(contains(noa.name)));
    });
  });

  group('SharedPreferencesProfileRepository', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('It saves and loads the profiles under one key', () async {
      final repo = SharedPreferencesProfileRepository();
      expect((await repo.load()).isEmpty, isTrue);
      await repo.save(
        const ProfileBook(profiles: [noa, dan], activeId: 'p_dan'),
      );
      final text = await SharedPreferencesAsync().getString('profiles');
      expect(text, contains('p_dan'));
      final book = await SharedPreferencesProfileRepository().load();
      expect(book.profiles, [noa, dan]);
      expect(book.active, dan);
    });
  });

  group('ProfileController', () {
    late MemoryProfileRepository profiles;
    late MemoryProgressRepository progress;
    late ProfileController controller;
    var next = 0;

    setUp(() async {
      profiles = MemoryProfileRepository();
      progress = MemoryProgressRepository();
      next = 0;
      controller = ProfileController(
        repository: profiles,
        progress: progress,
        newId: () => 'p_${++next}',
      );
      await controller.load();
    });

    test('A new profile ID is random and has no name in it', () {
      final a = newProfileId(Random(1));
      final b = newProfileId(Random(2));
      expect(a, matches(RegExp(r'^p_[0-9a-f]{12}$')));
      expect(a, isNot(b));
    });

    test('Add, edit, choose, and delete profiles', () async {
      expect(controller.loaded, isTrue);
      expect(controller.active, isNull);

      final first = await controller.add(name: ' נועה ', gender: Gender.female);
      expect(first.name, 'נועה');
      expect(first.grade, ChildProfile.defaultGrade);
      final second = await controller.add(
        name: 'דן',
        gender: Gender.male,
        grade: 3,
      );
      // A new profile becomes active.
      expect(controller.active, second);

      await controller.setActive(first.id);
      expect(controller.active, first);

      await controller.update(
        first.copyWith(name: 'נועם', gender: Gender.male),
      );
      expect(controller.active!.name, 'נועם');
      expect(controller.active!.gender, Gender.male);

      // The repository keeps each change.
      final stored = decodeProfiles(profiles.text);
      expect(stored.profiles.map((p) => p.name), ['נועם', 'דן']);
      expect(stored.activeId, first.id);

      // A delete removes the progress of the profile. The other profile
      // becomes active.
      await progress.save(ProfileProgress(profileId: first.id, stars: 5));
      await controller.delete(first.id);
      expect(controller.profiles, [second]);
      expect(controller.active, second);
      expect(progress.data.containsKey(first.id), isFalse);

      await controller.delete(second.id);
      expect(controller.profiles, isEmpty);
      expect(decodeProfiles(profiles.text).isEmpty, isTrue);
    });

    test(
      'The first profile gets the progress of the old stub profile',
      () async {
        final old = ProfileProgress(
          profileId: ProfileController.legacyStubId,
          levelId: 'level_01',
          stars: 37,
        )..recordAnswer('add_2d_small', AnswerResult.firstTry);
        await progress.save(old);

        final profile = await controller.add(
          name: 'נועה',
          gender: Gender.female,
        );
        final moved = await progress.load(profile.id);
        expect(moved.profileId, profile.id);
        expect(moved.stars, 37);
        expect(moved.levelId, 'level_01');
        expect(moved.skills['add_2d_small']!.answers, 1);
        expect(
          progress.data.containsKey(ProfileController.legacyStubId),
          isFalse,
        );

        // A second profile starts with no progress.
        final second = await controller.add(name: 'דן', gender: Gender.male);
        expect((await progress.load(second.id)).stars, 0);
      },
    );

    test('With no stub progress, the first profile starts new', () async {
      final profile = await controller.add(name: 'נועה', gender: Gender.female);
      expect((await progress.load(profile.id)).stars, 0);
      expect(progress.data, isEmpty);
    });

    test('A new ID is never the ID of a different profile', () async {
      final ids = ['p_a', 'p_a', ProfileController.legacyStubId, 'p_b'];
      final c = ProfileController(
        repository: MemoryProfileRepository(),
        progress: progress,
        newId: () => ids.removeAt(0),
      );
      await c.load();
      await c.add(name: 'א', gender: Gender.female);
      final second = await c.add(name: 'ב', gender: Gender.male);
      expect(second.id, 'p_b');
    });
  });
}
