package si.sekcijsko.sekcijsko_merjenje

import android.Manifest.permission.*
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import si.sekcijsko.sekcijsko_merjenje.core.*

/** The screen over the process-wide engine. Closing it keeps the Dart session. */
class MainActivity : FlutterActivity(), ActivityHost {
    override var visible = false
        private set
    private var pending: MethodChannel.Result? = null
    override val requestPending get() = pending != null
    private var afterResume: (() -> Unit)? = null
    private var speech: SpeechTest? = null
    private val permissions by lazy { getSharedPreferences("tempo_requests", MODE_PRIVATE) }

    override fun provideFlutterEngine(context: Context): FlutterEngine = TempoEngine.obtain(context)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        TempoChannels.host = this
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        afterResume = null
        pending?.error("detached", "Activity closed", null)
        pending = null
        if (TempoChannels.host === this) TempoChannels.host = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        visible = true
        TempoChannels.reconcile(applicationContext)
        Automatic.refresh(applicationContext)
        afterResume?.invoke()
        afterResume = null
    }

    override fun onPause() {
        visible = false
        stopSpeech()
        super.onPause()
    }

    private fun permission() = TempoChannels.permission(applicationContext)

    override fun explainsLocation() = shouldShowRequestPermissionRationale(ACCESS_FINE_LOCATION)

    override fun stopSpeech() {
        speech?.finish(false)
    }

    override fun testSpeech(text: String, result: MethodChannel.Result) {
        if (!visible || Capture.queue.driving || speech != null) return result.success(false)
        val test = SpeechTest(this) { speech = null; result.success(it) }
        speech = test
        test.start(text)
    }

    override fun openSettings(): Boolean {
        if (!visible || Capture.queue.driving) return false
        return try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null)))
            true
        } catch (_: RuntimeException) { false }
    }

    override fun request(name: String, result: MethodChannel.Result) {
        if (!visible || pending != null || Capture.queue.driving) {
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
