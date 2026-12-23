package si.sekcijsko.sekcijsko_merjenje.core

import android.Manifest.permission.*
import android.content.Context
import android.location.LocationManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** What only a screen can do. Absent while Tempo runs in the background. */
interface ActivityHost {
    val visible: Boolean
    val requestPending: Boolean
    fun request(name: String, result: MethodChannel.Result)
    fun openSettings(): Boolean
    fun testSpeech(text: String, result: MethodChannel.Result)
    fun stopSpeech()
    fun explainsLocation(): Boolean
}

/** The Dart contract. It belongs to the engine, not to a screen. */
internal object TempoChannels {
    var host: ActivityHost? = null

    fun attach(app: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "si.sekcijsko.app/native_engine").setMethodCallHandler { call, result ->
            val screen = host
            when (call.method) {
                "checkPermission" -> result.success(permission(app))
                "snapshot" -> result.success(snapshot(app))
                "requestPermission", "requestNotifications", "requestBackground", "requestMotion" -> {
                    if (screen == null) result.success(false) else screen.request(call.method, result)
                }
                "startManualDrive" -> {
                    if (screen == null || !screen.visible || screen.requestPending) result.success(false)
                    else {
                        screen.stopSpeech()
                        TempoLocationService.start(app) { result.success(it) }
                    }
                }
                "stopManualDrive" -> {
                    if (mode() != "automatic" && mode() != "validating") TempoLocationService.stop(app)
                    result.success(true)
                }
                "isManualDriveRunning" -> result.success(mode() == "manual")
                "promoteAutomatic" ->
                    result.success(TempoLocationService.promote(call.arguments as? String ?: ""))
                "endAutomatic" ->
                    result.success(TempoLocationService.end(app, call.arguments as? String ?: ""))
                "setAutomaticMonitoring" -> {
                    val enable = call.arguments == true
                    if (enable && (screen?.visible != true || Capture.active)) result.success(false)
                    else Automatic.set(app, enable) { result.success(it) }
                }
                "openAppSettings" -> result.success(screen?.openSettings() ?: false)
                "recover" -> result.success(Capture.queue.after((call.arguments as? Number)?.toLong() ?: 0))
                "notify" -> result.success(DriveNotifications.alert(app,
                    call.argument<String>("kind") ?: "test", call.argument<String>("text").orEmpty()))
                "testSpeech" -> {
                    if (screen == null) result.success(false)
                    else screen.testSpeech(call.arguments as? String ?: "", result)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "si.sekcijsko.app/location_stream")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    Capture.sink = events
                }
                override fun onCancel(arguments: Any?) {
                    Capture.sink = null
                }
            })
    }

    fun reconcile(app: Context) {
        if (Capture.active && (!app.canLocate() || (Capture.queue.validating && !Automatic.allowed(app)))) {
            TempoLocationService.stop(app, "accessLost")
        }
    }

    private fun mode() = when {
        Capture.active && Capture.queue.validating -> "validating"
        !Capture.running -> "idle"
        Capture.queue.promoted -> "automatic"
        else -> "manual"
    }

    fun permission(app: Context) = when {
        !app.getSystemService(LocationManager::class.java).isLocationEnabled -> "serviceDisabled"
        app.has(ACCESS_FINE_LOCATION) -> "granted"
        app.has(ACCESS_COARSE_LOCATION) -> "approximate"
        app.getSharedPreferences("tempo_requests", Context.MODE_PRIVATE)
            .getBoolean("locationDenied", false) && host?.explainsLocation() == false -> "deniedForever"
        else -> "denied"
    }

    private fun snapshot(app: Context): Map<String, Any?> {
        reconcile(app)
        val play = app.hasPlayServices()
        return mapOf(
            "permission" to permission(app),
            "running" to (Capture.running && !Capture.queue.validating),
            "validating" to (Capture.active && Capture.queue.validating),
            "mode" to mode(),
            "automatic" to Automatic.active(app),
            "optedIn" to Automatic.optedIn(app),
            "registration" to Automatic.registration(),
            "background" to app.has(ACCESS_BACKGROUND_LOCATION),
            "backgroundLabel" to if (Build.VERSION.SDK_INT >= 30)
                app.packageManager.backgroundPermissionOptionLabel.toString() else null,
            "notifications" to DriveNotifications.enabled(app),
            "motion" to app.has(ACTIVITY_RECOGNITION),
            "supported" to (Automatic.supported && play),
            "playServices" to play,
            "sessionId" to Capture.queue.sessionId,
            "wake" to Capture.wake, "wakeMs" to Capture.wakeMs,
            "latencyMs" to Capture.latencyMs, "health" to Capture.health,
        )
    }
}
