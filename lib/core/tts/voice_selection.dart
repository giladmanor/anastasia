/// Pure rules for the selection of the Hebrew voice. These rules have no
/// platform code, so that the unit tests can run on the computer.
///
/// The rules come from `reference/hebrew_tts/android/VoiceSettings.kt` and
/// `reference/hebrew_tts/NOTES.md`.
library;

/// The package name of the Google TTS engine on Android.
const String googleTtsEngine = 'com.google.android.tts';

/// The language tag of the Hebrew voice.
const String hebrewLanguageTag = 'he-IL';

/// The name of the Hebrew voice of macOS.
const String carmitVoiceName = 'Carmit';

/// The speech rate for `flutter_tts`.
///
/// On macOS, 0.5 is the default rate of `AVSpeechSynthesizer`. It gives the
/// same speed as `say -v Carmit -r 180` (180 words for each minute). A test
/// sentence took 5.34 seconds with each of the two (measured 2026-12-11). On
/// Android, `flutter_tts` changes 0.5 to the normal rate 1.0 of
/// `TextToSpeech`.
const double defaultSpeechRate = 0.5;

/// The Android voice feature for voice data that is not installed.
/// This is the value of `TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED`.
const String featureNotInstalled = 'notInstalled';

/// One voice of the TTS engine, as `flutter_tts` gives it.
class TtsVoice {
  const TtsVoice({
    required this.name,
    required this.locale,
    this.identifier,
    this.networkRequired = false,
    this.installed = true,
  });

  /// Makes a voice from one map of `FlutterTts.getVoices`.
  factory TtsVoice.fromMap(Map<dynamic, dynamic> map) {
    final features = (map['features'] ?? '').toString().split('\t');
    return TtsVoice(
      name: (map['name'] ?? '').toString(),
      locale: (map['locale'] ?? '').toString(),
      identifier: map['identifier']?.toString(),
      networkRequired: map['network_required']?.toString() == '1',
      installed: !features.contains(featureNotInstalled),
    );
  }

  final String name;

  /// The language tag, for example "he-IL". macOS gives "he-IL" too.
  final String locale;

  /// The macOS voice identifier. Android has no identifier.
  final String? identifier;

  /// True if the voice needs the network. The app must work offline.
  final bool networkRequired;

  /// False if the voice data is not on the device.
  final bool installed;

  /// The map for `FlutterTts.setVoice`.
  Map<String, String> toSetVoiceMap() => {
    'name': name,
    'locale': locale,
    if (identifier != null && identifier!.isNotEmpty) 'identifier': identifier!,
  };

  @override
  String toString() =>
      'TtsVoice($name, $locale, network=$networkRequired, '
      'installed=$installed)';
}

/// Makes the voice list from the result of `FlutterTts.getVoices`.
List<TtsVoice> parseVoices(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map) TtsVoice.fromMap(item),
  ];
}

/// True for a Hebrew language tag. Java can give the old code "iw" for Hebrew.
bool isHebrewLocale(String tag) {
  final language = tag.split(RegExp('[-_]')).first.toLowerCase();
  return language == 'he' || language == 'iw';
}

/// The Hebrew voices of the list, sorted by name.
List<TtsVoice> hebrewVoices(List<TtsVoice> voices) =>
    voices.where((voice) => isHebrewLocale(voice.locale)).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

/// Selects the macOS voice: Carmit, else a different Hebrew voice, else null.
TtsVoice? selectMacVoice(List<TtsVoice> voices) {
  final hebrew = hebrewVoices(voices);
  for (final voice in hebrew) {
    if (voice.name == carmitVoiceName) return voice;
  }
  return hebrew.isEmpty ? null : hebrew.first;
}

/// Selects the Android voice: a Hebrew voice that works offline.
///
/// A voice with "local" in the name has priority. A voice that needs the
/// network or that is not installed is not used. Returns null if there is no
/// such voice.
TtsVoice? selectAndroidVoice(List<TtsVoice> voices) {
  final offline = hebrewVoices(voices)
      .where((voice) => voice.installed && !voice.networkRequired)
      .toList();
  for (final voice in offline) {
    if (voice.name.contains('local')) return voice;
  }
  return offline.isEmpty ? null : offline.first;
}

/// Selects the Android engine. Google has priority if it is installed.
///
/// Samsung TTS (`com.samsung.SMT`) has no Hebrew voice, so the app does not
/// use the default engine of the system. Returns null if Google is missing.
String? chooseAndroidEngine(List<String> installed) =>
    installed.contains(googleTtsEngine) ? googleTtsEngine : null;
