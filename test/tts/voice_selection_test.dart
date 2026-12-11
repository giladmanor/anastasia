import 'package:anastasia/core/tts/voice_selection.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isHebrewLocale accepts "he" and the old code "iw"', () {
    expect(isHebrewLocale('he-IL'), isTrue);
    expect(isHebrewLocale('he_IL'), isTrue);
    expect(isHebrewLocale('iw-IL'), isTrue);
    expect(isHebrewLocale('HE'), isTrue);
    expect(isHebrewLocale('en-US'), isFalse);
    expect(isHebrewLocale('hi-IN'), isFalse);
  });

  test('TtsVoice.fromMap reads the Android voice map', () {
    final voice = TtsVoice.fromMap({
      'name': 'he-il-x-heb-network',
      'locale': 'he-IL',
      'network_required': '1',
      'features': 'networkTimeoutMs\tnotInstalled',
    });
    expect(voice.networkRequired, isTrue);
    expect(voice.installed, isFalse);
    expect(voice.toSetVoiceMap(), {
      'name': 'he-il-x-heb-network',
      'locale': 'he-IL',
    });
  });

  test('TtsVoice.fromMap reads the macOS voice map', () {
    final voice = TtsVoice.fromMap({
      'name': 'Carmit',
      'locale': 'he-IL',
      'identifier': 'com.apple.voice.compact.he-IL.Carmit',
      'quality': 'default',
    });
    expect(voice.installed, isTrue);
    expect(voice.networkRequired, isFalse);
    expect(
      voice.toSetVoiceMap()['identifier'],
      'com.apple.voice.compact.he-IL.Carmit',
    );
  });

  test('parseVoices ignores a result that is not a list', () {
    expect(parseVoices(null), isEmpty);
    expect(parseVoices('he-IL'), isEmpty);
  });

  group('selectMacVoice', () {
    test('selects Carmit', () {
      final voice = selectMacVoice([
        const TtsVoice(name: 'Samantha', locale: 'en-US'),
        const TtsVoice(name: 'Aaa', locale: 'he-IL'),
        const TtsVoice(name: 'Carmit', locale: 'he-IL'),
      ]);
      expect(voice?.name, 'Carmit');
    });

    test('uses a different Hebrew voice if Carmit is missing', () {
      final voice = selectMacVoice([
        const TtsVoice(name: 'Samantha', locale: 'en-US'),
        const TtsVoice(name: 'Other', locale: 'he-IL'),
      ]);
      expect(voice?.name, 'Other');
    });

    test('returns null if there is no Hebrew voice', () {
      expect(
        selectMacVoice([const TtsVoice(name: 'Samantha', locale: 'en-US')]),
        isNull,
      );
    });
  });

  group('selectAndroidVoice', () {
    test('selects an installed local voice', () {
      final voice = selectAndroidVoice([
        const TtsVoice(
          name: 'he-il-x-heb-network',
          locale: 'he-IL',
          networkRequired: true,
        ),
        const TtsVoice(name: 'he-il-language', locale: 'he-IL'),
        const TtsVoice(name: 'he-il-x-heb-local', locale: 'he-IL'),
        const TtsVoice(name: 'en-us-x-local', locale: 'en-US'),
      ]);
      expect(voice?.name, 'he-il-x-heb-local');
    });

    test('accepts a Hebrew voice with the "iw" code', () {
      final voice = selectAndroidVoice([
        const TtsVoice(name: 'iw-il-x-heb-local', locale: 'iw-IL'),
      ]);
      expect(voice?.name, 'iw-il-x-heb-local');
    });

    test('uses an offline voice without "local" in the name', () {
      final voice = selectAndroidVoice([
        const TtsVoice(name: 'he-il-language', locale: 'he-IL'),
      ]);
      expect(voice?.name, 'he-il-language');
    });

    test('returns null if the Hebrew voice data is not installed', () {
      final voice = selectAndroidVoice([
        const TtsVoice(
          name: 'he-il-x-heb-local',
          locale: 'he-IL',
          installed: false,
        ),
        const TtsVoice(
          name: 'he-il-x-heb-network',
          locale: 'he-IL',
          networkRequired: true,
        ),
      ]);
      expect(voice, isNull);
    });
  });

  test('chooseAndroidEngine selects Google and never Samsung TTS', () {
    expect(
      chooseAndroidEngine(['com.samsung.SMT', 'com.google.android.tts']),
      googleTtsEngine,
    );
    expect(chooseAndroidEngine(['com.samsung.SMT']), isNull);
    expect(chooseAndroidEngine([]), isNull);
  });
}
