package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import si.sekcijsko.sekcijsko_merjenje.car.CarBridge

/**
 * The one Dart session of this process. It runs with or without a screen, so a
 * wake with the app closed and a later launch share one drive, alert and record.
 * Main thread only.
 */
internal object TempoEngine {
    private const val ID = "tempo"

    fun obtain(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ID)?.let { return it }
        val app = context.applicationContext
        val engine = FlutterEngine(app) // The constructor registers the plugins.
        TempoChannels.attach(app, engine.dartExecutor.binaryMessenger)
        CarBridge.attach(engine.dartExecutor.binaryMessenger)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        cache.put(ID, engine)
        return engine
    }
}
