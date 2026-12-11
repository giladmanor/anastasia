# Hebrew TTS reference files

This folder contains reference code and notes for Hebrew speech on macOS and Android. The files
come from an earlier project by the same author. They are not app code. The Flutter app code
comes in milestone M2 (see `docs/BRIEF.md`, section 3).

## Files

| File | Contents |
|------|----------|
| `NOTES.md` | The facts about the Hebrew system voices: Carmit on macOS, Google `he-IL` on Android, Samsung TTS problems, the voice list. |
| `macos/macos_say.py` | Python: the `for_speech()` text fix (geresh), the list of Hebrew `say` voices, and the `say -v Carmit -r 180` call with the default settings. |
| `android/Speaker.kt` | Kotlin: `TextToSpeech` with `he-IL`, selection of the Google engine, the check of the Hebrew voice, the probe of each engine, voice and rate settings, error reports. |
| `android/SpeechText.kt` | Kotlin: the same geresh fix as `for_speech()`. |
| `android/VoiceSettings.kt` | Kotlin: the voice settings (engine, voice, rate, pitch), the engine selection rule, the Hebrew voice filter, and the names of the TTS error codes. |
| `android/TtsSettingsIntents.kt` | Kotlin excerpt: open the TTS settings and the voice installer of the system. |
| `android/AndroidManifest-tts-queries.xml` | Manifest excerpt: the `TTS_SERVICE` query that Android 11 and later need. |

## Changes from the original files

- The Kotlin package is now `reference.hebrew_tts`. The log tag is now `HebrewTts`.
- `VoiceSettings.kt`: the `llm` setting is removed, because it is not about speech.
- `macos_say.py` and `TtsSettingsIntents.kt` are excerpts. The logic of each function did not
  change.

## How the Flutter app uses these files

The app uses the `flutter_tts` plugin. It does not include these files as they are. We use them
as a specification:

1. Port the geresh fix (`for_speech()`) to Dart, in `lib/core/tts/`. Add unit tests.
2. On Android, select the engine `com.google.android.tts` through `flutter_tts`. Use the rules of
   `Speaker.kt` and `VoiceSettings.kt` for the first-run voice check.
3. Add the `TTS_SERVICE` query to the Android manifest of the app.
4. If the Hebrew voice is missing, open the voice installer (`TtsSettingsIntents.kt`). This can
   need a small platform channel.
5. On macOS, select the Carmit voice through `flutter_tts` (`AVSpeechSynthesizer`). The app does
   not call `say`. `macos_say.py` is for tests and for tools on the Mac.

## License

These files are released under the MIT license of this repository. See `LICENSES.md` at the root.
