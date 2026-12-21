package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/**
 * Native automotive sound notification manager using transient audio ducking
 * (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`) so music dips cleanly for a brief
 * synthesized chime without interrupting active Google Maps / Waze navigation.
 */
class TempoAudioAlertManager(context: Context) {
    private data class ToneStep(val freqHz: Double, val durationMs: Int)

    private val appContext = context.applicationContext
    private val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val executor = Executors.newSingleThreadExecutor()
    private var activeFocusRequest: AudioFocusRequest? = null
    private var activeTrack: AudioTrack? = null

    private val sampleRate = 44100

    private val alertAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    fun playAlert(kind: String = "enter"): Boolean {
        val steps = stepsForKind(kind)
        val pcm = synthesizeChime(steps)

        executor.execute {
            stopCurrentTrack()
            val focusReq = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(alertAttributes)
                .setAcceptsDelayedFocusGain(false)
                .setOnAudioFocusChangeListener { }
                .build()

            activeFocusRequest = focusReq
            audioManager.requestAudioFocus(focusReq)

            val track = try {
                AudioTrack.Builder()
                    .setAudioAttributes(alertAttributes)
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setSampleRate(sampleRate)
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build(),
                    )
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .setBufferSizeInBytes(pcm.size * 2)
                    .build()
            } catch (_: Exception) {
                abandonAudioFocus()
                return@execute
            }

            activeTrack = track
            track.write(pcm, 0, pcm.size)
            track.play()

            val totalMs = (pcm.size * 1000L) / sampleRate + 40L
            try {
                Thread.sleep(totalMs)
            } catch (_: InterruptedException) {
                // Interrupted during shutdown; clean up below.
            } finally {
                if (activeTrack === track) {
                    activeTrack = null
                }
                try {
                    track.stop()
                } catch (_: Exception) {
                }
                track.release()
                abandonAudioFocus()
            }
        }
        return true
    }

    private fun stepsForKind(kind: String): List<ToneStep> {
        return when (kind) {
            "warning" -> listOf(
                ToneStep(783.99, 100), // G5
                ToneStep(0.0, 55),
                ToneStep(659.25, 100), // E5
                ToneStep(0.0, 55),
                ToneStep(783.99, 150), // G5
            )
            "exit" -> listOf(
                ToneStep(659.25, 105), // E5
                ToneStep(0.0, 35),
                ToneStep(783.99, 230), // G5
            )
            else -> listOf(
                ToneStep(523.25, 110), // C5
                ToneStep(0.0, 35),
                ToneStep(659.25, 220), // E5
            )
        }
    }

    private fun synthesizeChime(steps: List<ToneStep>): ShortArray {
        val tailSilenceSamples = (sampleRate * 30) / 1000
        val totalSamples = steps.sumOf { (sampleRate * it.durationMs) / 1000 } + tailSilenceSamples
        val buffer = ShortArray(totalSamples)
        var offset = 0
        val amplitude = 0.45 * Short.MAX_VALUE

        for (step in steps) {
            val count = (sampleRate * step.durationMs) / 1000
            if (step.freqHz <= 0.0 || count <= 0) {
                offset += count
                continue
            }
            val attackSamples = min(count / 4, (sampleRate * 12) / 1000).coerceAtLeast(1)
            val releaseSamples = min(count / 2, (sampleRate * 45) / 1000).coerceAtLeast(1)

            for (i in 0 until count) {
                val t = i.toDouble() / sampleRate
                val env = when {
                    i < attackSamples -> i.toDouble() / attackSamples
                    i >= count - releaseSamples -> (count - i).toDouble() / releaseSamples
                    else -> 1.0
                }
                // Soft fundamental + subtle 2nd harmonic for a warm notification chime.
                val wave = 0.85 * sin(2.0 * PI * step.freqHz * t) +
                    0.15 * sin(2.0 * PI * step.freqHz * 2.0 * t)
                buffer[offset + i] = (wave * env * amplitude).toInt().toShort()
            }
            offset += count
        }
        return buffer
    }

    private fun stopCurrentTrack() {
        val track = activeTrack ?: return
        activeTrack = null
        try {
            track.stop()
        } catch (_: Exception) {
        }
        track.release()
        abandonAudioFocus()
    }

    private fun abandonAudioFocus() {
        val req = activeFocusRequest ?: return
        activeFocusRequest = null
        audioManager.abandonAudioFocusRequest(req)
    }

    fun shutdown() {
        stopCurrentTrack()
        executor.shutdownNow()
    }
}
