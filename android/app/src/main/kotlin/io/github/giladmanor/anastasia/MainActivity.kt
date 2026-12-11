package io.github.giladmanor.anastasia

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The main activity. It also has the channel that opens the system screens for the Hebrew
 * voice. The logic comes from reference/hebrew_tts/android/TtsSettingsIntents.kt.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "openGoogleTtsStore" -> result.success(
                    open(
                        Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$GOOGLE_ENGINE")),
                        Intent(
                            Intent.ACTION_VIEW,
                            Uri.parse("https://play.google.com/store/apps/details?id=$GOOGLE_ENGINE"),
                        ),
                    ),
                )
                "openVoiceInstaller" -> result.success(
                    open(
                        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA).setPackage(GOOGLE_ENGINE),
                        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                        Intent("com.android.settings.TTS_SETTINGS"),
                    ),
                )
                "openTtsSettings" -> result.success(
                    open(
                        Intent("com.android.settings.TTS_SETTINGS"),
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$GOOGLE_ENGINE")),
                        Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                    ),
                )
                else -> result.notImplemented()
            }
        }
    }

    /** Open the first intent that has an activity. Return false if no intent opens. */
    private fun open(vararg intents: Intent): Boolean {
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                Log.w(TAG, "cannot open ${intent.action}: $e")
            }
        }
        return false
    }

    private companion object {
        const val CHANNEL = "io.github.giladmanor.anastasia/tts_settings"
        const val GOOGLE_ENGINE = "com.google.android.tts"
        const val TAG = "HebrewTts"
    }
}
