import 'dart:async';

import 'package:anastasia/core/tts/flutter_tts_service.dart';
import 'package:anastasia/core/tts/tts_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// A fake platform side of the `flutter_tts` channel.
class FakeTtsChannel {
  FakeTtsChannel({
    this.engines = const [],
    this.voices = const [],
    this.languageAvailable = true,
  });

  List<String> engines;
  List<Map<String, String>> voices;
  bool languageAvailable;
  final List<MethodCall> calls = [];

  Future<Object?> handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'getEngines':
        return engines;
      case 'getVoices':
        return voices;
      case 'isLanguageAvailable':
        return languageAvailable;
      case 'setVoice':
        return 1;
      case 'speak':
        return 1;
      default:
        return 1;
    }
  }

  List<String> get methods => [for (final call in calls) call.method];

  Object? argumentsOf(String method) =>
      calls.lastWhere((call) => call.method == method).arguments;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  late FakeTtsChannel fake;

  void install(FakeTtsChannel value) {
    fake = value;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, fake.handle);
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('macOS', () {
    test('selects Carmit and sets the rate', () async {
      install(
        FakeTtsChannel(
          voices: [
            {'name': 'Samantha', 'locale': 'en-US', 'identifier': 's'},
            {
              'name': 'Carmit',
              'locale': 'he-IL',
              'identifier': 'com.apple.voice.compact.he-IL.Carmit',
            },
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.macos,
      );
      final state = await service.checkVoice();
      expect(state.status, VoiceStatus.ready);
      expect(state.voiceName, 'Carmit');
      expect(
        (fake.argumentsOf('setVoice') as Map)['identifier'],
        'com.apple.voice.compact.he-IL.Carmit',
      );
      expect(fake.argumentsOf('setSpeechRate'), 0.5);
    });

    test('reports a missing Hebrew voice and does not speak', () async {
      install(
        FakeTtsChannel(
          voices: [
            {'name': 'Samantha', 'locale': 'en-US'},
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.macos,
      );
      final state = await service.checkVoice();
      expect(state.status, VoiceStatus.hebrewMissing);
      await service.speak('שלום');
      expect(fake.methods, isNot(contains('speak')));
    });

    test('speaks the prepared text', () async {
      install(
        FakeTtsChannel(
          voices: [
            {'name': 'Carmit', 'locale': 'he-IL'},
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.macos,
      );
      await service.checkVoice();
      await service.speak("ג'ירפה ועוד 3 = 4");
      expect(fake.argumentsOf('speak'), 'ג׳ירפה ועוד שלוש שווה ארבע');
    });
  });

  group('overlapping speech', () {
    test('only the newest of two quick speak calls speaks', () async {
      install(
        FakeTtsChannel(
          voices: [
            {'name': 'Carmit', 'locale': 'he-IL'},
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.macos,
      );
      await service.checkVoice();
      fake.calls.clear();
      await Future.wait([service.speak('אחת'), service.speak('שתיים')]);
      final spoken = [
        for (final call in fake.calls)
          if (call.method == 'speak') call.arguments,
      ];
      expect(spoken, ['שתיים']);
    });

    test('a stop completes the future of the current speech', () async {
      install(
        FakeTtsChannel(
          voices: [
            {'name': 'Carmit', 'locale': 'he-IL'},
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.macos,
      );
      await service.checkVoice();
      // The platform does not answer the speak until the speech ends.
      final never = Completer<Object?>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) {
            if (call.method == 'speak') return never.future;
            return fake.handle(call);
          });
      var done = false;
      final speech = service.speak('שלום')..then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      await service.stop();
      await speech;
      expect(done, isTrue);
    });
  });

  group('Android', () {
    const googleVoices = [
      {
        'name': 'he-il-x-heb-network',
        'locale': 'he-IL',
        'network_required': '1',
        'features': '',
      },
      {
        'name': 'he-il-x-heb-local',
        'locale': 'he-IL',
        'network_required': '0',
        'features': '',
      },
    ];

    test('selects the Google engine and a local Hebrew voice', () async {
      install(
        FakeTtsChannel(
          engines: ['com.samsung.SMT', 'com.google.android.tts'],
          voices: googleVoices,
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.android,
      );
      final state = await service.checkVoice();
      expect(state.status, VoiceStatus.ready);
      expect(state.engine, 'com.google.android.tts');
      expect(state.voiceName, 'he-il-x-heb-local');
      expect(fake.argumentsOf('setEngine'), 'com.google.android.tts');
      expect(fake.argumentsOf('setLanguage'), 'he-IL');
      expect(
        (fake.argumentsOf('setVoice') as Map)['name'],
        'he-il-x-heb-local',
      );
    });

    test('reports a missing Google engine', () async {
      install(FakeTtsChannel(engines: ['com.samsung.SMT']));
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.android,
      );
      final state = await service.checkVoice();
      expect(state.status, VoiceStatus.engineMissing);
      expect(state.engines, ['com.samsung.SMT']);
      expect(fake.methods, isNot(contains('setEngine')));
    });

    test('reports missing Hebrew data', () async {
      install(
        FakeTtsChannel(
          engines: ['com.google.android.tts'],
          voices: [
            {
              'name': 'he-il-x-heb-local',
              'locale': 'he-IL',
              'network_required': '0',
              'features': 'notInstalled',
            },
          ],
        ),
      );
      final service = FlutterTtsService(
        tts: FlutterTts(),
        platform: TtsPlatform.android,
      );
      final state = await service.checkVoice();
      expect(state.status, VoiceStatus.hebrewMissing);
    });

    test(
      'reports Hebrew as missing if the engine says it is not available',
      () async {
        install(
          FakeTtsChannel(
            engines: ['com.google.android.tts'],
            voices: googleVoices,
            languageAvailable: false,
          ),
        );
        final service = FlutterTtsService(
          tts: FlutterTts(),
          platform: TtsPlatform.android,
        );
        final state = await service.checkVoice();
        expect(state.status, VoiceStatus.hebrewMissing);
      },
    );
  });

  test('A platform error gives the failed state', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'boom');
        });
    final service = FlutterTtsService(
      tts: FlutterTts(),
      platform: TtsPlatform.macos,
    );
    final state = await service.checkVoice();
    expect(state.status, VoiceStatus.failed);
    expect(state.canSpeak, isFalse);
  });

  test('An other platform is unsupported', () async {
    install(FakeTtsChannel());
    final service = FlutterTtsService(
      tts: FlutterTts(),
      platform: TtsPlatform.other,
    );
    final state = await service.checkVoice();
    expect(state.status, VoiceStatus.unsupported);
  });
}
