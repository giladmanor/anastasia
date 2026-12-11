# Hebrew TTS notes

These notes come from the tests of an earlier project by the same author. They are about the
Hebrew system voices on macOS and on Android.

## macOS

- Command: `say -v Carmit -r 180 "<text>"`. The default rate is 180 words for each minute.
- Carmit is a system voice of macOS (locale `he_IL`). It is not a file of the app.
- If Carmit is missing, add it: System Settings → Accessibility → Spoken Content → System Voice →
  Manage Voices → Hebrew → Carmit.
- `say -o file.aiff` writes AIFF, 1 channel, 22050 Hz, 16-bit PCM.
- Replace an ASCII apostrophe after a Hebrew letter with the geresh U+05F3 (`for_speech()`).
  Else Carmit reads the bytes of the sign aloud.

## Android

- `say` is not available on Android. Use `TextToSpeech` with the locale `he-IL`.
- Use the Google engine `com.google.android.tts`. On many Samsung devices, the default engine is
  Samsung TTS (`com.samsung.SMT`). Samsung TTS has no Hebrew voice.
- The app selects the engine in this order: the engine that the user saved (if it is installed),
  then Google (if it is installed), then the default engine of the system.
- Android 11 and later: the manifest must declare the `TTS_SERVICE` query
  (`android/AndroidManifest-tts-queries.xml`). Without it, the app cannot see the engines.
- `TextToSpeech` can open only the engines that `getEngines()` lists. The package manager can show
  more engines (for example Samsung TTS). For such an engine, `TextToSpeech` opens the default
  engine instead.
- To find which engines have Hebrew, open each engine one time and ask
  `isLanguageAvailable(he-IL)`.
- If `setLanguage(he-IL)` returns `LANG_MISSING_DATA` or `LANG_NOT_SUPPORTED`, the Hebrew voice is
  missing. Show a message and a button that opens `ACTION_INSTALL_TTS_DATA`.
- Read the voices again when the app comes back to the front (`onResume`). New voice data from
  the system settings then shows at once.
- Use an `UtteranceProgressListener` to catch errors. A broken Google Hebrew voice pack once gave
  `Synthesis failure with error status code: -4` and no sound. Show a message to the user.
- Java can give the old language code `iw` for Hebrew. Accept `he` and `iw`.
- Rate and pitch: from 0.5 to 2.0, default 1.0.

## Google Hebrew voices (measured on a Samsung phone with Android 16, 2026-12-02)

| Voice | Network | Quality |
|---|---|---|
| `he-il-language` | no | 400 (high) |
| `he-il-x-heb-local` | no | 400 |
| `he-il-x-heb-network` | yes | 400 |
| `he-il-x-hec-local` | no | 400 |
| `he-il-x-hec-network` | yes | 400 |
| `he-il-x-hed-local` | no | 400 |
| `he-il-x-hed-network` | yes | 400 |
| `he-il-x-hee-local` | no | 400 |
| `he-il-x-hee-network` | yes | 400 |

Use a voice with "local" in the name. The app must work offline.
