package si.sekcijsko.sekcijsko_merjenje

import android.Manifest.permission.*
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import si.sekcijsko.sekcijsko_merjenje.core.*

class MainActivity : FlutterActivity() {
    private var visible = false
    private var pending: MethodChannel.Result? = null
    private var afterResume: (() -> Unit)? = null
    private var streamSink: EventChannel.EventSink? = null
    private var speech: SpeechTest? = null
    private val permissions by lazy { getSharedPreferences("tempo_requests", MODE_PRIVATE) }

    override fun onResume() {
        super.onResume()
        visible = true
        reconcile()
        Automatic.refresh(applicationContext)
        afterResume?.invoke()
        afterResume = null
    }

    override fun onPause() {
        visible = false
        speech?.finish(false)
        super.onPause()
    }

    private fun reconcile() {
        if (Capture.active && (!canLocate() || (Capture.queue.validating && !Automatic.allowed(this)))) {
            TempoLocationService.stop(this, "accessLost")
        }
    }

    private fun permission() = when {
        !getSystemService(LocationManager::class.java).isLocationEnabled -> "serviceDisabled"
        has(ACCESS_FINE_LOCATION) -> "granted"
        has(ACCESS_COARSE_LOCATION) -> "approximate"
        permissions.getBoolean("locationDenied", false) &&
            !shouldShowRequestPermissionRationale(ACCESS_FINE_LOCATION) -> "deniedForever"
        else -> "denied"
    }

    private fun snapshot(): Map<String, Any?> {
        reconcile()
        val play = hasPlayServices()
        return mapOf(
            "permission" to permission(),
            "running" to (Capture.running && !Capture.queue.validating),
            "validating" to (Capture.running && Capture.queue.validating),
            "automatic" to Automatic.active(this),
            "optedIn" to Automatic.optedIn(this),
            "registration" to Automatic.registration(),
            "background" to has(ACCESS_BACKGROUND_LOCATION),
            "backgroundLabel" to if (Build.VERSION.SDK_INT >= 30)
                packageManager.backgroundPermissionOptionLabel.toString() else null,
            "notifications" to DriveNotifications.enabled(this),
            "motion" to has(ACTIVITY_RECOGNITION),
            "supported" to (Automatic.supported && play),
            "playServices" to play,
            "sessionId" to Capture.queue.sessionId,
            "wake" to Capture.wake, "wakeMs" to Capture.wakeMs,
            "latencyMs" to Capture.latencyMs, "health" to Capture.health,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "si.sekcijsko.app/native_engine").setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermission" -> result.success(permission())
                "snapshot" -> result.success(snapshot())
                "requestPermission", "requestNotifications", "requestBackground", "requestMotion" ->
                    request(call.method, result)
                "startManualDrive" -> {
                    if (!visible || pending != null) result.success(false)
                    else {
                        speech?.finish(false)
                        TempoLocationService.start(applicationContext) { result.success(it) }
                    }
                }
                "stopManualDrive" -> {
                    TempoLocationService.stop(applicationContext)
                    result.success(true)
                }
                "isManualDriveRunning" -> result.success(Capture.running && !Capture.queue.validating)
                "setAutomaticMonitoring" -> {
                    val enable = call.arguments == true
                    if (enable && (!visible || Capture.active)) result.success(false)
                    else Automatic.set(applicationContext, enable) { result.success(it) }
                }
                "openAppSettings" -> result.success(openSettings())
                "recover" -> result.success(Capture.queue.after((call.arguments as? Number)?.toLong() ?: 0))
                "notify" -> result.success(DriveNotifications.alert(this,
                    call.argument<String>("kind") ?: "test", call.argument<String>("text").orEmpty()))
                "testSpeech" -> {
                    if (!visible || Capture.active || speech != null) result.success(false)
                    else {
                        val test = SpeechTest(this) { speech = null; result.success(it) }
                        speech = test
                        test.start(call.arguments as? String ?: "")
                    }
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "si.sekcijsko.app/location_stream")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    streamSink = events
                    Capture.sink = events
                }
                override fun onCancel(arguments: Any?) = clearSink()
            })
    }

    private fun clearSink() {
        if (Capture.sink === streamSink) Capture.sink = null
        streamSink = null
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        afterResume = null
        pending?.error("detached", "Activity closed", null)
        pending = null
        clearSink()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun openSettings(): Boolean {
        if (!visible || Capture.active) return false
        return try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null)))
            true
        } catch (_: RuntimeException) { false }
    }

    private fun request(name: String, result: MethodChannel.Result) {
        if (!visible || pending != null || Capture.active) {
            result.error("busy", "A visible idle activity is required", null)
            return
        }
        val wanted = when (name) {
            "requestPermission" -> {
                if (permission() != "denied") return result.success(permission())
                arrayOf(ACCESS_COARSE_LOCATION, ACCESS_FINE_LOCATION)
            }
            "requestNotifications" -> {
                if (Build.VERSION.SDK_INT < 33 || has(POST_NOTIFICATIONS)) {
                    return result.success(DriveNotifications.enabled(this))
                }
                arrayOf(POST_NOTIFICATIONS)
            }
            "requestBackground" -> {
                if (!Automatic.supported || !canLocate()) return result.success(false)
                if (has(ACCESS_BACKGROUND_LOCATION)) return result.success(true)
                if (Build.VERSION.SDK_INT >= 30) {
                    openSettings()
                    return result.success(false)
                }
                arrayOf(ACCESS_BACKGROUND_LOCATION)
            }
            else -> {
                if (!Automatic.supported || !canWake()) return result.success(false)
                if (has(ACTIVITY_RECOGNITION)) return result.success(true)
                arrayOf(ACTIVITY_RECOGNITION)
            }
        }
        pending = result
        requestPermissions(wanted, 4201)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 4201) return
        val reply = pending ?: return
        val location = ACCESS_FINE_LOCATION in permissions
        if (location) {
            this.permissions.edit().putBoolean("locationDenied",
                grantResults.isNotEmpty() && !has(ACCESS_FINE_LOCATION)).apply()
        }
        // The system can deliver the result before the activity becomes visible.
        val deliver = {
            pending = null
            if (location) reply.success(permission())
            else reply.success(permissions.isNotEmpty() && permissions.all { has(it) })
        }
        if (visible) deliver() else afterResume = deliver
    }
}
