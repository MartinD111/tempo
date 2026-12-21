package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import java.util.UUID

/**
 * Native Slovenian voice alert speaker using transient audio ducking
 * (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`) so music dips cleanly without
 * interrupting active Google Maps / Waze navigation prompts.
 */
class TempoAudioAlertManager(context: Context) : TextToSpeech.OnInitListener {
    private val appContext = context.applicationContext
    private val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var tts: TextToSpeech? = TextToSpeech(appContext, this)
    private var isReady = false
    private var activeFocusRequest: AudioFocusRequest? = null

    private val speechAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) return
        val engine = tts ?: return
        val slLocale = Locale.forLanguageTag("sl-SI")
        val res = engine.setLanguage(slLocale)
        if (res == TextToSpeech.LANG_MISSING_DATA || res == TextToSpeech.LANG_NOT_SUPPORTED) {
            engine.setLanguage(Locale.getDefault())
        }
        engine.setAudioAttributes(speechAttributes)
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) {}
            override fun onDone(utteranceId: String?) {
                abandonAudioFocus()
            }
            @Deprecated("Deprecated in Java")
            override fun onError(utteranceId: String?) {
                abandonAudioFocus()
            }
        })
        isReady = true
    }

    fun speak(message: String): Boolean {
        val engine = tts ?: return false
        if (!isReady || message.isBlank()) return false

        val focusReq = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(speechAttributes)
            .setAcceptsDelayedFocusGain(false)
            .setOnAudioFocusChangeListener { }
            .build()

        activeFocusRequest = focusReq
        audioManager.requestAudioFocus(focusReq)

        val utteranceId = "tempo_${UUID.randomUUID()}"
        engine.speak(message, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        return true
    }

    private fun abandonAudioFocus() {
        val req = activeFocusRequest ?: return
        activeFocusRequest = null
        audioManager.abandonAudioFocusRequest(req)
    }

    fun shutdown() {
        abandonAudioFocus()
        tts?.stop()
        tts?.shutdown()
        tts = null
        isReady = false
    }
}
