package reference.hebrew_tts

// Excerpt. The functions that open the TTS settings and the voice installer of the system.

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.util.Log

/** Open the TTS settings of the system. If the phone does not have them, open the Google TTS app. */
fun openTtsSettings(context: Context) {
    val intents = listOf(
        Intent("com.android.settings.TTS_SETTINGS"),
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + VoiceSettings.GOOGLE_ENGINE)),
        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
    )
    for (intent in intents) {
        try {
            context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return
        } catch (e: ActivityNotFoundException) {
            Log.w("HebrewTts", "cannot open ${intent.action}: $e")
        }
    }
}

/**
 * Open the voice installer of the system. The original app showed this text with the button
 * "התקנת קול" when the Hebrew voice was missing (Speaker.State.MISSING_HEBREW):
 * "הקול העברי של המערכת חסר. התקינו את הקול העברי (he-IL) של Google: הגדרות ← מערכת ← שפות ← פלט טקסט לדיבור."
 */
fun openVoiceInstaller(context: Context) {
    context.startActivity(
        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
    )
}
