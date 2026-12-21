package si.sekcijsko.sekcijsko_merjenje

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import si.sekcijsko.sekcijsko_merjenje.car.CarTelemetryStore
import si.sekcijsko.sekcijsko_merjenje.core.NativeLocationDispatcher
import si.sekcijsko.sekcijsko_merjenje.core.TempoAudioAlertManager
import si.sekcijsko.sekcijsko_merjenje.core.TempoLocationService

class MainActivity : FlutterActivity() {
    companion object {
        private const val CAR_BRIDGE_CHANNEL = "si.sekcijsko.app/car_bridge"
        private const val NATIVE_ENGINE_CHANNEL = "si.sekcijsko.app/native_engine"
        private const val LOCATION_STREAM_CHANNEL = "si.sekcijsko.app/location_stream"
        private const val REQ_LOCATION_CODE = 4201
    }

    private var audioAlerts: TempoAudioAlertManager? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        audioAlerts = TempoAudioAlertManager(applicationContext)

        // 1. Android Auto telemetry & section catalog bridge
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CAR_BRIDGE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateTelemetry" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args != null) {
                        CarTelemetryStore.updateTelemetry(args)
                        if (NativeLocationDispatcher.isRunning) {
                            val phase = args["phase"] as? String ?: "standby"
                            val title = if (phase == "active") {
                                "TEMPO · ${args["sectionHighway"]} ${args["sectionName"]}"
                            } else {
                                "TEMPO · Vožnja aktivna"
                            }
                            val body = if (phase == "active") {
                                "Povprečje ${args["averageSpeedKmh"]} / ${args["speedLimitKmh"]} km/h · ${args["pacingLabel"]}"
                            } else {
                                "Pripravljenost · GPS aktiven na napravi"
                            }
                            TempoLocationService.updateNotification(applicationContext, title, body)
                        }
                    }
                    result.success(null)
                }
                "updateSections" -> {
                    val args = call.arguments as? Map<*, *>
                    val list = args?.get("sections") as? List<*>
                    if (list != null) {
                        CarTelemetryStore.updateSections(list)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // 2. Native GPS ForegroundService, permission & Audio Ducking engine
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NATIVE_ENGINE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermission" -> {
                    result.success(currentPermissionState())
                }
                "requestPermission" -> {
                    val current = currentPermissionState()
                    if (current == "granted" || current == "serviceDisabled") {
                        result.success(current)
                    } else {
                        pendingPermissionResult?.success("denied")
                        pendingPermissionResult = result
                        val perms = mutableListOf(
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION,
                        )
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            perms.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        ActivityCompat.requestPermissions(
                            this,
                            perms.toTypedArray(),
                            REQ_LOCATION_CODE,
                        )
                    }
                }
                "startManualDrive" -> {
                    if (currentPermissionState() != "granted") {
                        result.success(false)
                    } else {
                        TempoLocationService.start(applicationContext)
                        result.success(true)
                    }
                }
                "stopManualDrive" -> {
                    TempoLocationService.stop(applicationContext)
                    result.success(true)
                }
                "isManualDriveRunning" -> {
                    result.success(NativeLocationDispatcher.isRunning)
                }
                "speakAlert" -> {
                    val kind = call.argument<String>("kind") ?: "enter"
                    val ok = audioAlerts?.playAlert(kind) ?: false
                    result.success(ok)
                }
                "openAppSettings" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    )
                    startActivity(intent)
                    result.success(true)
                }
                "openBatterySettings" -> {
                    // Direct user to app settings without ever requesting REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    )
                    startActivity(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // 3. Live 1 Hz GPS EventChannel
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            LOCATION_STREAM_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                NativeLocationDispatcher.eventSink = events
            }

            override fun onCancel(arguments: Any?) {
                NativeLocationDispatcher.eventSink = null
            }
        })
    }

    private fun currentPermissionState(): String {
        val locMgr = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val gpsEnabled = locMgr.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
            locMgr.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        if (!gpsEnabled) return "serviceDisabled"

        val fine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        if (fine) return "granted"

        return "denied"
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_LOCATION_CODE) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            if (pending != null) {
                val fineGranted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.ACCESS_FINE_LOCATION,
                ) == PackageManager.PERMISSION_GRANTED
                val state = when {
                    fineGranted -> currentPermissionState()
                    !ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.ACCESS_FINE_LOCATION,
                    ) -> "deniedForever"
                    else -> "denied"
                }
                pending.success(state)
            }
        }
    }

    override fun onDestroy() {
        audioAlerts?.shutdown()
        super.onDestroy()
    }
}
