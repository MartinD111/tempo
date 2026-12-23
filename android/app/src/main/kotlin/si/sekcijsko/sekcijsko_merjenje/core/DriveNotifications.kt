package si.sekcijsko.sekcijsko_merjenje.core

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import si.sekcijsko.sekcijsko_merjenje.MainActivity
import si.sekcijsko.sekcijsko_merjenje.R

internal object DriveNotifications {
    private const val DRIVE = "tempo_active_drive_channel"
    private const val ALERT = "tempo_alerts"
    private var lastKind = ""
    private var lastAt = 0L

    private fun manager(context: Context): NotificationManager {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannels(listOf(
            NotificationChannel(DRIVE, context.getString(R.string.trip_channel),
                NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) },
            NotificationChannel(ALERT, context.getString(R.string.warning_channel),
                NotificationManager.IMPORTANCE_HIGH),
        ))
        return manager
    }

    fun enabled(context: Context): Boolean {
        val manager = manager(context)
        return manager.areNotificationsEnabled() &&
            manager.getNotificationChannel(ALERT).importance != NotificationManager.IMPORTANCE_NONE
    }

    private fun base(context: Context, channel: String): Notification.Builder {
        val open = PendingIntent.getActivity(context, 0,
            Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        return Notification.Builder(context, channel)
            .setContentTitle("Tempo")
            .setContentIntent(open)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
    }

    fun active(context: Context, automatic: Boolean, section: String? = null): Notification {
        manager(context)
        val stop = PendingIntent.getService(context, 1,
            Intent(context, TempoLocationService::class.java).setAction(TempoLocationService.STOP),
            PendingIntent.FLAG_IMMUTABLE)
        return base(context, DRIVE)
            .setContentText(
                if (section != null) context.getString(R.string.drive_status, section)
                else context.getString(if (automatic) R.string.wake_status else R.string.manual_status))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null, context.getString(R.string.stop_drive), stop).build())
            .build()
    }

    @SuppressLint("MissingPermission")
    fun alert(context: Context, kind: String, text: String): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (text.isBlank() || !enabled(context) ||
            (kind == lastKind && now - lastAt < if (kind == "fallback") 300000L else 5000L)) return false
        val alert = base(context, ALERT)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true)
            .setTimeoutAfter(15000)
            .build()
        return try {
            context.getSystemService(NotificationManager::class.java).notify(4102, alert)
            lastAt = now
            lastKind = kind
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
