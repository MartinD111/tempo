package si.sekcijsko.sekcijsko_merjenje.car

import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Receives the drive from Dart. It shares the drive's process, so nothing may escape it. */
internal object CarBridge {
    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, "si.sekcijsko.app/car_bridge").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "update" -> CarFeed.update(call.arguments)
                    "end" -> CarFeed.end(call.arguments)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
            } catch (e: RuntimeException) {
                Log.w("TempoCar", "Dropped a ${call.method}", e)
            }
            result.success(null)
        }
    }
}
