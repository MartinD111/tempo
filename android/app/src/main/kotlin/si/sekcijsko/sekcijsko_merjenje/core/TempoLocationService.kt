package si.sekcijsko.sekcijsko_merjenje.core

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.location.FusedLocationProviderClient
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import io.flutter.plugin.common.EventChannel
import si.sekcijsko.sekcijsko_merjenje.MainActivity
import si.sekcijsko.sekcijsko_merjenje.R

/**
 * In-process dispatcher carrying 1 Hz navigation GPS fixes from [TempoLocationService]
 * directly into Flutter's `si.sekcijsko.app/location_stream` EventChannel.
 */
object NativeLocationDispatcher {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    var eventSink: EventChannel.EventSink? = null

    @Volatile
    var isRunning: Boolean = false

    fun emitLocation(location: Location) {
        val payload = mapOf(
            "latitude" to location.latitude,
            "longitude" to location.longitude,
            "speedMps" to if (location.hasSpeed()) location.speed.toDouble() else 0.0,
            "headingDeg" to if (location.hasBearing()) location.bearing.toDouble() else -1.0,
            "accuracyMeters" to location.accuracy.toDouble(),
            "timestampMs" to location.time,
            "provider" to (location.provider ?: "fused"),
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}

/**
 * Native Android ForegroundService (`foregroundServiceType="location"`) powering
 * TEMPO Phase 1 Manual Mode. Works reliably in the background with "While using the app"
 * permission alone (no ACCESS_BACKGROUND_LOCATION required).
 */
class TempoLocationService : Service() {
    companion object {
        const val ACTION_START = "si.sekcijsko.action.START_DRIVE"
        const val ACTION_STOP = "si.sekcijsko.action.STOP_DRIVE"
        const val ACTION_UPDATE_NOTIFICATION = "si.sekcijsko.action.UPDATE_NOTIFICATION"
        const val EXTRA_TITLE = "extra_title"
        const val EXTRA_BODY = "extra_body"

        private const val CHANNEL_ID = "tempo_active_drive_channel"
        private const val NOTIFICATION_ID = 4101

        fun start(context: Context) {
            val intent = Intent(context, TempoLocationService::class.java).apply {
                action = ACTION_START
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            if (!NativeLocationDispatcher.isRunning) return
            val intent = Intent(context, TempoLocationService::class.java).apply {
                action = ACTION_STOP
            }
            context.startService(intent)
        }

        fun updateNotification(context: Context, title: String, body: String) {
            if (!NativeLocationDispatcher.isRunning) return
            val intent = Intent(context, TempoLocationService::class.java).apply {
                action = ACTION_UPDATE_NOTIFICATION
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
            }
            context.startService(intent)
        }
    }

    private lateinit var fusedClient: FusedLocationProviderClient
    private var locationCallback: LocationCallback? = null

    override fun onCreate() {
        super.onCreate()
        fusedClient = LocationServices.getFusedLocationProviderClient(this)
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopTracking()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_NOTIFICATION -> {
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "TEMPO · Vožnja aktivna"
                val body = intent.getStringExtra(EXTRA_BODY) ?: "Spremljam odseke sekcijskega merjenja"
                val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                mgr.notify(NOTIFICATION_ID, buildNotification(title, body))
                return START_STICKY
            }
            else -> {
                val notification = buildNotification(
                    title = "TEMPO · Vožnja aktivna",
                    body = "Ročni način · GPS deluje 100 % na napravi",
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION,
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                startTracking()
                return START_STICKY
            }
        }
    }

    private fun startTracking() {
        if (NativeLocationDispatcher.isRunning) return
        val fineGranted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (!fineGranted) {
            stopSelf()
            return
        }

        val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 1000L)
            .setMinUpdateIntervalMillis(500L)
            .setWaitForAccurateLocation(false)
            .build()

        val callback = object : LocationCallback() {
            override fun onLocationResult(result: LocationResult) {
                for (loc in result.locations) {
                    NativeLocationDispatcher.emitLocation(loc)
                }
            }
        }
        locationCallback = callback
        fusedClient.requestLocationUpdates(request, callback, Looper.getMainLooper())
        NativeLocationDispatcher.isRunning = true
    }

    private fun stopTracking() {
        locationCallback?.let { fusedClient.removeLocationUpdates(it) }
        locationCallback = null
        NativeLocationDispatcher.isRunning = false
    }

    private fun ensureNotificationChannel() {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val existing = mgr.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "TEMPO Aktivna vožnja",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Stalno obvestilo med ročnim spremljanjem sekcijskega merjenja hitrosti."
            setShowBadge(false)
        }
        mgr.createNotificationChannel(channel)
    }

    private fun buildNotification(title: String, body: String): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_NAVIGATION)
            .setContentIntent(pendingIntent)
            .build()
    }

    override fun onDestroy() {
        stopTracking()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
