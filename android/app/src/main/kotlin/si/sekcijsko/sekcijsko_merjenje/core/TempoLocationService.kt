package si.sekcijsko.sekcijsko_merjenje.core

import android.annotation.SuppressLint
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import io.flutter.plugin.common.EventChannel
import si.sekcijsko.sekcijsko_merjenje.R

/** All state transitions and sensor callbacks are serialized on the main looper. */
internal object Capture {
    val queue = SessionQueue()
    var sink: EventChannel.EventSink? = null
    var running = false
    var health = "idle"
    var wake: String? = null
    var wakeMs: Long? = null
    var latencyMs: Long? = null
    var wakeClock = 0L
    var startReply: ((Boolean) -> Unit)? = null
    var promoter: ((String) -> Boolean)? = null
    val active get() = queue.sessionId.isNotEmpty()

    fun started() {
        running = true
        health = "listening"
        startReply?.invoke(true)
        startReply = null
    }

    fun finish(reason: String) {
        health = reason
        if (!active) return
        val event = queue.append(mapOf("kind" to "stopped", "receivedMs" to System.currentTimeMillis(),
            "reason" to reason))
        running = false
        queue.end()
        startReply?.invoke(false)
        startReply = null
        sink?.success(event)
    }
}

class TempoLocationService : Service() {
    companion object {
        const val STOP = "si.sekcijsko.action.STOP_DRIVE"
        private const val START = "si.sekcijsko.action.START_DRIVE"
        private const val MAX_DRIVE_MS = 6 * 60 * 60 * 1000L
        // A wake comes minutes before the portal; Dart normally decides sooner.
        private const val MAX_WAKE_MS = 20 * 60 * 1000L
        private const val MAX_AUTOMATIC_MS = 90 * 60 * 1000L
        private const val LISTENER_MS = 30_000L

        fun start(context: Context, wake: String? = null, reply: ((Boolean) -> Unit)? = null) {
            val validating = wake != null
            if (Capture.active || !context.canLocate() || !context.hasPlayServices() ||
                (validating && (!Automatic.allowed(context) || Automatic.blocked(context)))) {
                reply?.invoke(false)
                return
            }
            if (validating) {
                Capture.wake = wake
                Capture.wakeMs = System.currentTimeMillis()
                Capture.wakeClock = SystemClock.elapsedRealtime()
                Capture.latencyMs = null
            }
            Capture.queue.begin(validating)
            Capture.startReply = reply
            Capture.health = "starting"
            try {
                context.startForegroundService(Intent(context, TempoLocationService::class.java)
                    .setAction(START).putExtra("session", Capture.queue.sessionId))
            } catch (error: RuntimeException) {
                // Includes ForegroundServiceStartNotAllowedException and SecurityException.
                Capture.finish(error.javaClass.simpleName)
                if (validating) fallback(context)
            }
        }

        private fun fallback(context: Context) {
            DriveNotifications.alert(context, "fallback", context.getString(R.string.manual_fallback))
        }

        fun promote(title: String): Boolean = Capture.promoter?.invoke(title) ?: false

        /** Ends a waiting wake or an automatic drive. Manual drives are untouched. */
        fun end(context: Context, reason: String): Boolean {
            if (!Capture.active || !(Capture.queue.validating || Capture.queue.promoted)) return false
            if (reason == "user") Automatic.block(context)
            stop(context, reason)
            return true
        }

        fun stop(context: Context, reason: String = "stopped") {
            if (!Capture.active) return
            Capture.finish(reason)
            context.stopService(Intent(context, TempoLocationService::class.java))
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var session = ""
    private var callback: LocationCallback? = null
    private var promoter: ((String) -> Boolean)? = null
    private val client by lazy { LocationServices.getFusedLocationProviderClient(this) }
    private fun ownsSession() = session.isNotEmpty() && Capture.queue.sessionId == session

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) {
            if (Capture.queue.validating || Capture.queue.promoted) Automatic.block(this)
            Capture.finish("stopped")
            stopSelf()
        } else if (intent?.action != START || intent.getStringExtra("session") != Capture.queue.sessionId) {
            stopSelf(startId)
        } else {
            session = Capture.queue.sessionId
            val automatic = Capture.queue.validating
            try {
                startForeground(4101, DriveNotifications.active(this, automatic), ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
                if (!canLocate() || (automatic && !Automatic.allowed(this))) {
                    fail("accessLost")
                } else {
                    subscribe(automatic)
                    // Dart measures and decides, also when no screen exists.
                    if (automatic) TempoEngine.obtain(applicationContext)
                }
            } catch (error: RuntimeException) {
                fail(error.javaClass.simpleName)
            }
        }
        return START_NOT_STICKY
    }

    private fun fail(reason: String) {
        if (!ownsSession()) return
        if (Capture.queue.validating) fallback(this)
        stop(this, reason)
    }

    @SuppressLint("MissingPermission")
    private fun subscribe(automatic: Boolean) {
        val duration = if (automatic) MAX_WAKE_MS + MAX_AUTOMATIC_MS else MAX_DRIVE_MS
        val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 1000)
            .setMinUpdateIntervalMillis(500)
            .setMaxUpdateAgeMillis(0)
            .setDurationMillis(duration)
            .build()
        val listener = object : LocationCallback() {
            override fun onLocationResult(result: LocationResult) {
                if (!ownsSession()) return
                if (!canLocate() ||
                    (Capture.queue.validating && !Automatic.allowed(this@TempoLocationService))) {
                    fail("accessLost")
                    return
                }
                for (location in result.locations) {
                    val measured = location.elapsedRealtimeNanos / 1_000_000L
                    val age = SystemClock.elapsedRealtime() - measured
                    if (automatic && Capture.latencyMs == null && measured >= Capture.wakeClock &&
                        age in 0..5000L && location.hasAccuracy() && location.accuracy in 0.1f..20f) {
                        Capture.latencyMs = SystemClock.elapsedRealtime() - Capture.wakeClock
                    }
                    val event = Capture.queue.append(mapOf(
                        "kind" to "fix", "latitude" to location.latitude, "longitude" to location.longitude,
                        "speedMps" to if (location.hasSpeed()) location.speed.toDouble() else -1.0,
                        "headingDeg" to if (location.hasBearing()) location.bearing.toDouble() else -1.0,
                        "accuracyMeters" to if (location.hasAccuracy()) location.accuracy.toDouble() else -1.0,
                        "timestampMs" to location.time, "monotonicMs" to measured,
                        "receivedMs" to System.currentTimeMillis(), "provider" to (location.provider ?: "fused"),
                    ))
                    Capture.sink?.success(event)
                }
            }
        }
        callback = listener
        client.requestLocationUpdates(request, listener, mainLooper)
            .addOnSuccessListener { if (ownsSession()) Capture.started() }
            .addOnFailureListener { fail(it.javaClass.simpleName) }
        handler.postDelayed({ if (!Capture.running) fail("startTimeout") }, 10000)
        val expiry = Runnable { if (ownsSession()) stop(this, "expired") }
        handler.postDelayed(expiry, if (automatic) MAX_WAKE_MS else MAX_DRIVE_MS)
        if (!automatic) return
        handler.postDelayed({
            if (ownsSession() && Capture.queue.validating && Capture.sink == null) stop(this, "noListener")
        }, LISTENER_MS)
        promoter = { title ->
            if (!ownsSession() || !Capture.queue.promote()) false
            else {
                handler.removeCallbacks(expiry)
                handler.postDelayed(expiry, MAX_AUTOMATIC_MS)
                getSystemService(NotificationManager::class.java)
                    .notify(4101, DriveNotifications.active(this, true, title))
                true
            }
        }
        Capture.promoter = promoter
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        try {
            callback?.let { client.removeLocationUpdates(it) }
        } catch (_: SecurityException) {
            Capture.health = "accessLost"
        }
        callback = null
        if (Capture.promoter === promoter) Capture.promoter = null
        if (ownsSession()) Capture.finish("serviceEnded")
        stopForeground(STOP_FOREGROUND_REMOVE)
        Automatic.rearm(applicationContext)
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiping the app away ends a manual drive. Automatic drives carry on.
        if (ownsSession() && !Capture.queue.validating && !Capture.queue.promoted) {
            stop(this, "taskRemoved")
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
