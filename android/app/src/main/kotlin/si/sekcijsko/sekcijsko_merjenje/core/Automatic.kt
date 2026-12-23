package si.sekcijsko.sekcijsko_merjenje.core

import android.Manifest.permission.ACTIVITY_RECOGNITION
import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.Location
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.ActivityTransition
import com.google.android.gms.location.ActivityTransitionRequest
import com.google.android.gms.location.ActivityTransitionResult
import com.google.android.gms.location.CurrentLocationRequest
import com.google.android.gms.location.DetectedActivity
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import com.google.android.gms.tasks.CancellationTokenSource
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks

/** Wakes Tempo ahead of a section. Dart decides what the wake becomes. */
@SuppressLint("MissingPermission")
internal object Automatic {
    const val supported = true
    const val MOTION = "si.sekcijsko.action.MOTION"
    const val REGION = "si.sekcijsko.action.REGION"
    private const val RETRY = "si.sekcijsko.action.RETRY"
    private const val STATIONARY = "stationary"
    private const val ENTER = ActivityTransition.ACTIVITY_TRANSITION_ENTER
    private const val EXIT = ActivityTransition.ACTIVITY_TRANSITION_EXIT
    private var generation = 0
    private var probe: CancellationTokenSource? = null
    private var pending = false
    private var registered = false
    private var motionGranted = false
    private var status = "off"

    private const val COOLDOWN_MS = 10 * 60 * 1000L

    private fun approaches(context: Context) = Approaches.load(context).map {
        Geofence.Builder().setRequestId(it.id)
            .setCircularRegion(it.lat, it.lon, it.radius)
            .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER)
            .setNotificationResponsiveness(0)
            .setExpirationDuration(Geofence.NEVER_EXPIRE).build()
    }

    private fun prefs(context: Context) = context.getSharedPreferences("tempo_wake", Context.MODE_PRIVATE)
    fun optedIn(context: Context) = prefs(context).getBoolean("optedIn", false)
    fun allowed(context: Context) = optedIn(context) && context.canWake()
    fun active(context: Context) = registered && allowed(context)
    fun registration() = status

    /** The driver stopped a drive: do not start another one straight away. */
    fun block(context: Context) = prefs(context).edit()
        .putLong("blockedUntil", System.currentTimeMillis() + COOLDOWN_MS).apply()
    fun blocked(context: Context) =
        System.currentTimeMillis() < prefs(context).getLong("blockedUntil", 0)

    /** Registers again, so the parking region moves to where the drive ended. */
    fun rearm(context: Context) {
        registered = false
        refresh(context)
    }

    private fun token(context: Context, action: String): PendingIntent {
        // Play services populates extras. Mutable intents are explicit and target a private receiver.
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
        return PendingIntent.getBroadcast(context, 0,
            Intent(context, WakeReceiver::class.java).setAction(action), flags)
    }

    private fun retry(context: Context) = PendingIntent.getBroadcast(context, 1,
        Intent(context, WakeReceiver::class.java).setAction(RETRY),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /**
     * Nothing tells a closed app that location is back on, so it has to look again.
     * The alarm is inexact, which needs no permission.
     */
    fun retryLater(context: Context) = context.getSystemService(AlarmManager::class.java)
        .setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + AlarmManager.INTERVAL_FIFTEEN_MINUTES, retry(context))

    /** Play services drops the geofences, typically when location is switched off. */
    fun noteDropped(context: Context, intent: Intent) {
        if (intent.action != REGION) return
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (!event.hasError()) return
        registered = false
        status = "geofenceError-${event.errorCode}"
    }

    private fun remove(context: Context) {
        registered = false
        pending = false
        generation++
        probe?.cancel()
        probe = null
        val region = token(context, REGION)
        val motion = token(context, MOTION)
        // Invalidate delivery locally even if Play services or a permission disappeared.
        try {
            LocationServices.getGeofencingClient(context).removeGeofences(region)
            ActivityRecognition.getClient(context).removeActivityTransitionUpdates(motion)
        } catch (_: RuntimeException) {
            status = "revoked"
        } finally {
            region.cancel()
            motion.cancel()
        }
    }

    fun set(context: Context, enabled: Boolean, done: (Boolean) -> Unit) {
        val app = context.applicationContext
        if (!enabled) {
            prefs(app).edit().putBoolean("optedIn", false).apply()
            remove(app)
            context.getSystemService(AlarmManager::class.java).cancel(retry(app))
            status = "off"
            if (Capture.queue.validating) TempoLocationService.stop(app, "optOut")
            done(true)
        } else if (!app.canWake()) {
            done(false)
        } else {
            prefs(app).edit().putBoolean("optedIn", true).apply()
            register(app, done)
        }
    }

    fun refresh(context: Context) {
        if (!optedIn(context)) return
        if (!allowed(context)) {
            remove(context)
            status = "unavailable"
            retryLater(context)
            if (Capture.queue.validating) TempoLocationService.stop(context, "accessLost")
        } else if (!pending && !Capture.active &&
            (!registered || motionGranted != context.has(ACTIVITY_RECOGNITION))) {
            register(context.applicationContext) {}
        }
    }

    private fun motionTask(context: Context): Task<Void>? {
        if (!context.has(ACTIVITY_RECOGNITION)) return null
        val transitions = listOf(ENTER, EXIT).map {
            ActivityTransition.Builder().setActivityType(DetectedActivity.IN_VEHICLE)
                .setActivityTransition(it).build()
        }
        return ActivityRecognition.getClient(context).requestActivityTransitionUpdates(
            ActivityTransitionRequest(transitions), token(context, MOTION))
    }

    private fun stationary(fix: Location?): Geofence? {
        if (fix == null || !fix.hasAccuracy() || fix.accuracy !in 0.1f..35f ||
            !fix.hasSpeed() || fix.speed !in 0f..1.0f ||
            SystemClock.elapsedRealtime() - fix.elapsedRealtimeNanos / 1_000_000L !in 0L..30000L) return null
        return Geofence.Builder().setRequestId(STATIONARY)
            .setCircularRegion(fix.latitude, fix.longitude, 200f)
            .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_EXIT)
            .setExpirationDuration(Geofence.NEVER_EXPIRE).build()
    }

    private fun regionTask(context: Context, fix: Location?): Task<Void>? {
        val regions = approaches(context) + listOfNotNull(stationary(fix))
        if (regions.isEmpty()) return null
        return LocationServices.getGeofencingClient(context).addGeofences(
            GeofencingRequest.Builder().setInitialTrigger(0).addGeofences(regions).build(),
            token(context, REGION))
    }

    fun register(context: Context, done: (Boolean) -> Unit) {
        if (!allowed(context) || pending) {
            done(active(context))
            return
        }
        motionGranted = context.has(ACTIVITY_RECOGNITION)
        val ticket = ++generation
        pending = true
        registered = false
        status = "registering"
        val timeout = Handler(Looper.getMainLooper())
        fun finish(result: String, armed: Boolean) {
            timeout.removeCallbacksAndMessages(null)
            if (ticket != generation) {
                done(false)
                return
            }
            generation++
            pending = false
            registered = armed && allowed(context)
            status = result
            if (!registered && optedIn(context)) retryLater(context)
            done(registered)
        }
        timeout.postDelayed({
            if (ticket == generation) probe?.cancel()
            finish("timeout", false)
        }, 8000)
        val cancellation = CancellationTokenSource()
        probe = cancellation
        try {
            val motion = motionTask(context)
            val request = CurrentLocationRequest.Builder().setPriority(Priority.PRIORITY_HIGH_ACCURACY)
                .setMaxUpdateAgeMillis(10000L).setDurationMillis(5000L).build()
            LocationServices.getFusedLocationProviderClient(context).getCurrentLocation(request, cancellation.token)
                .addOnCompleteListener { fix ->
                    if (ticket != generation || !allowed(context)) {
                        if (ticket == generation) finish("unavailable", false)
                        return@addOnCompleteListener
                    }
                    val region = try {
                        regionTask(context, if (fix.isSuccessful) fix.result else null)
                    } catch (_: RuntimeException) { null }
                    Tasks.whenAllComplete(listOfNotNull(motion, region)).addOnCompleteListener {
                        if (ticket == generation) {
                            val outcome = Registration.of(
                                motion?.isSuccessful == true, region?.isSuccessful == true)
                            finish(outcome.status, outcome.armed)
                        }
                    }
                }
        } catch (error: RuntimeException) {
            finish(error.javaClass.simpleName, false)
        }
    }

    fun reason(context: Context, intent: Intent): String? {
        if (!allowed(context)) return null
        when (intent.action) {
            MOTION -> {
                if (!context.has(ACTIVITY_RECOGNITION)) return null
                val event = ActivityTransitionResult.extractResult(intent)?.transitionEvents?.lastOrNull()
                    ?: return null
                if (event.activityType != DetectedActivity.IN_VEHICLE ||
                    SystemClock.elapsedRealtime() - event.elapsedRealTimeNanos / 1_000_000L !in 0L..180000L) return null
                if (event.transitionType == EXIT) {
                    if (Capture.queue.validating) TempoLocationService.stop(context, "vehicleExit")
                    registered = false
                } else if (event.transitionType == ENTER) return "vehicleEnter"
            }
            REGION -> {
                val event = GeofencingEvent.fromIntent(intent) ?: return null
                if (event.hasError()) return null
                val ids = event.triggeringGeofences?.map { it.requestId } ?: return null
                if (event.geofenceTransition == Geofence.GEOFENCE_TRANSITION_EXIT && STATIONARY in ids)
                    return "stationaryExit"
                if (event.geofenceTransition == Geofence.GEOFENCE_TRANSITION_ENTER &&
                    ids.any { it != STATIONARY }) return "approach"
            }
        }
        return null
    }
}

class WakeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        if (!Automatic.optedIn(app)) return
        // First: the error arrives just when the app is no longer allowed to wake.
        Automatic.noteDropped(app, intent)
        if (!Automatic.allowed(app)) {
            Automatic.retryLater(app)
            return
        }
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            val pending = goAsync()
            Automatic.register(app) { pending.finish() }
            return
        }
        val reason = Automatic.reason(app, intent)
        if (reason != null) {
            TempoLocationService.start(app, wake = reason)
        } else if (!Capture.active && !Automatic.active(app)) {
            // Re-arm at rest after an exit, including a one-shot retry for region errors.
            val pending = goAsync()
            Automatic.register(app) { pending.finish() }
        }
    }
}
