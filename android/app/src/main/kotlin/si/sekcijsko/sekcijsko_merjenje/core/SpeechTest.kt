package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener

/** Foreground parked test only. Use a local voice or let Flutter try an ordinary notification. */
internal class SpeechTest(private val context: Context, private val done: (Boolean) -> Unit) {
    private val handler = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(AudioManager::class.java)
    private var speaker: TextToSpeech? = null
    private var finished = false
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        .setAudioAttributes(attributes)
        .setOnAudioFocusChangeListener({ if (it < 0) finish(false) }, handler).build()

    fun start(text: String) {
        if (text.isBlank() || audio.mode != AudioManager.MODE_NORMAL || audio.isMusicActive) {
            return finish(false)
        }
        handler.postDelayed({ finish(false) }, 8000)
        speaker = TextToSpeech(context.applicationContext) { status ->
            handler.post { if (!finished) speak(status, text) }
        }
    }

    private fun speak(status: Int, text: String) {
        val engine = speaker ?: return finish(false)
        if (status != TextToSpeech.SUCCESS || Capture.active || audio.mode != AudioManager.MODE_NORMAL ||
            audio.isMusicActive) return finish(false)
        val language = context.resources.configuration.locales[0].language
        val voice = engine.voices?.firstOrNull {
            !it.isNetworkConnectionRequired && it.locale.language == language
        } ?: return finish(false)
        if (engine.setVoice(voice) != TextToSpeech.SUCCESS ||
            audio.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) return finish(false)
        engine.setAudioAttributes(attributes)
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) = Unit
            override fun onDone(id: String?) { handler.post { finish(true) } }
            @Deprecated("Required by Android")
            override fun onError(id: String?) { handler.post { finish(false) } }
        })
        if (engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "test") != TextToSpeech.SUCCESS) {
            finish(false)
        }
    }

    fun finish(ok: Boolean) {
        if (finished) return
        finished = true
        handler.removeCallbacksAndMessages(null)
        speaker?.stop()
        speaker?.shutdown()
        speaker = null
        audio.abandonAudioFocusRequest(focus)
        done(ok)
    }
}
