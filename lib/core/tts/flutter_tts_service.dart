import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_text.dart';
import 'tts_service.dart';
import 'voice_selection.dart';

/// Writes a line to the log. On Android, the line shows in logcat with the
/// tag "flutter". Filter it with "HebrewTts".
void ttsLog(String message) => debugPrint('HebrewTts: $message');

/// Returns the platform of the device.
TtsPlatform currentTtsPlatform() {
  if (kIsWeb) return TtsPlatform.other;
  if (Platform.isAndroid) return TtsPlatform.android;
  if (Platform.isMacOS) return TtsPlatform.macos;
  return TtsPlatform.other;
}

/// The [TtsService] over the `flutter_tts` package.
///
/// - macOS: the Carmit voice (`he-IL`) of `AVSpeechSynthesizer`.
/// - Android: the Google engine `com.google.android.tts` with `he-IL`.
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? tts, TtsPlatform? platform})
    : _tts = tts ?? FlutterTts(),
      _platform = platform ?? currentTtsPlatform() {
    _state = ValueNotifier(VoiceState.checking(_platform));
  }

  final FlutterTts _tts;
  final TtsPlatform _platform;
  late final ValueNotifier<VoiceState> _state;
  Future<VoiceState>? _running;
  bool _handlersSet = false;

  /// The volume and the rate factor of the voice settings.
  double _volume = 1.0;
  double _rateFactor = 1.0;

  double get _rate => defaultSpeechRate * _rateFactor;

  @override
  ValueListenable<VoiceState> get state => _state;

  @override
  Future<VoiceState> checkVoice() {
    // Two calls at the same time share one check.
    return _running ??= _check().whenComplete(() => _running = null);
  }

  Future<VoiceState> _check() async {
    _state.value = VoiceState.checking(_platform);
    VoiceState result;
    try {
      _setHandlers();
      // The future of `speak` then ends when the speech ends. The hints wait
      // for it before the next beat.
      await _tts.awaitSpeakCompletion(true);
      result = switch (_platform) {
        TtsPlatform.android => await _checkAndroid(),
        TtsPlatform.macos => await _checkMac(),
        TtsPlatform.other => VoiceState(
          status: VoiceStatus.unsupported,
          platform: _platform,
        ),
      };
    } catch (error) {
      result = VoiceState(
        status: VoiceStatus.failed,
        platform: _platform,
        detail: error.toString(),
      );
    }
    ttsLog('voice check: $result');
    _state.value = result;
    return result;
  }

  void _setHandlers() {
    if (_handlersSet) return;
    _handlersSet = true;
    _tts.setErrorHandler((message) => ttsLog('tts error: $message'));
    _tts.setStartHandler(() => ttsLog('speech start'));
    _tts.setCompletionHandler(() => ttsLog('speech done'));
  }

  Future<VoiceState> _checkMac() async {
    final voices = parseVoices(await _tts.getVoices);
    final hebrew = hebrewVoices(voices);
    ttsLog('macOS Hebrew voices: $hebrew');
    final voice = selectMacVoice(voices);
    if (voice == null) {
      return VoiceState(
        status: VoiceStatus.hebrewMissing,
        platform: _platform,
        detail: 'no he-IL voice (of ${voices.length} voices)',
      );
    }
    if (voice.name != carmitVoiceName) {
      ttsLog('Carmit is missing. Use the voice ${voice.name}.');
    }
    await _tts.setVoice(voice.toSetVoiceMap());
    await _tts.setSpeechRate(_rate);
    await _tts.setVolume(_volume);
    await _tts.setPitch(1.0);
    return VoiceState(
      status: VoiceStatus.ready,
      platform: _platform,
      voiceName: voice.name,
    );
  }

  Future<VoiceState> _checkAndroid() async {
    final raw = await _tts.getEngines;
    final engines = raw is List
        ? [for (final engine in raw) engine.toString()]
        : <String>[];
    ttsLog('Android engines: $engines');
    final engine = chooseAndroidEngine(engines);
    if (engine == null) {
      return VoiceState(
        status: VoiceStatus.engineMissing,
        platform: _platform,
        engines: engines,
      );
    }
    // Select the Google engine. Do not use the default engine of the system.
    await _tts.setEngine(engine);
    final available = await _tts.isLanguageAvailable(hebrewLanguageTag);
    ttsLog('$engine: isLanguageAvailable($hebrewLanguageTag) = $available');
    final voices = parseVoices(await _tts.getVoices);
    final hebrew = hebrewVoices(voices);
    for (final voice in hebrew) {
      ttsLog('Android Hebrew voice: $voice');
    }
    final voice = selectAndroidVoice(voices);
    if (available != true || voice == null) {
      return VoiceState(
        status: VoiceStatus.hebrewMissing,
        platform: _platform,
        engine: engine,
        engines: engines,
        detail:
            'available=$available, Hebrew voices=${hebrew.length}, '
            'offline voice=${voice?.name}',
      );
    }
    await _tts.setLanguage(hebrewLanguageTag);
    final set = await _tts.setVoice(voice.toSetVoiceMap());
    if (set != 1) ttsLog('setVoice(${voice.name}) returned $set');
    await _tts.setSpeechRate(_rate);
    await _tts.setVolume(_volume);
    await _tts.setPitch(1.0);
    return VoiceState(
      status: VoiceStatus.ready,
      platform: _platform,
      engine: engine,
      voiceName: voice.name,
      engines: engines,
    );
  }

  /// The number of the last [speak] or [stop]. A call with an older number
  /// does not speak.
  int _speech = 0;

  /// Completes when the current speech ends or a newer call replaces it.
  Completer<void>? _current;

  void _endCurrent() {
    final current = _current;
    _current = null;
    if (current != null && !current.isCompleted) current.complete();
  }

  /// Speaks [text]. A new [speak] or [stop] replaces the current speech.
  ///
  /// The `flutter_tts` plugin on macOS keeps only one result for `speak`.
  /// Two speeches in its queue answered the same result two times ("Message
  /// responses can be sent only once"), and the future of the first speech
  /// never completed. Thus only the newest call sends `speak`, and the
  /// future of a replaced call completes at once.
  @override
  Future<void> speak(String text) async {
    if (!_state.value.canSpeak || text.trim().isEmpty) return;
    final prepared = prepareForSpeech(text);
    final id = ++_speech;
    _endCurrent();
    final done = Completer<void>();
    _current = done;
    try {
      await _tts.stop();
    } catch (error) {
      ttsLog('stop failed: $error');
    }
    // A newer speak or stop came during the stop.
    if (id != _speech) return;
    _tts
        .speak(prepared)
        .then(
          (result) {
            if (result != 1) ttsLog('speak returned $result');
          },
          onError: (Object error) {
            ttsLog('speak failed: $error');
          },
        )
        .whenComplete(() {
          if (!done.isCompleted) done.complete();
        });
    return done.future;
  }

  @override
  Future<void> setVoiceStyle({
    required double volume,
    required double rateFactor,
  }) async {
    _volume = volume.clamp(0.0, 1.0);
    _rateFactor = rateFactor;
    // Before the voice check, the check sets the values.
    if (!_state.value.canSpeak) return;
    try {
      await _tts.setVolume(_volume);
      await _tts.setSpeechRate(_rate);
    } catch (error) {
      ttsLog('cannot set the voice style: $error');
    }
  }

  @override
  Future<void> stop() async {
    _speech++;
    _endCurrent();
    try {
      await _tts.stop();
    } catch (error) {
      ttsLog('stop failed: $error');
    }
  }

  @override
  void dispose() {
    stop();
    _state.dispose();
  }
}
