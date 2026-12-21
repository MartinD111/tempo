package si.sekcijsko.sekcijsko_merjenje.car

import android.os.Handler
import android.os.Looper
import java.util.concurrent.CopyOnWriteArraySet

data class CarTelemetrySnapshot(
    val phase: String = "standby",
    val status: String = "idle",
    val gpsLabel: String = "Iščem GPS...",
    val inTunnel: Boolean = false,
    val currentSpeedKmh: Int = 0,
    val averageSpeedKmh: Int = 0,
    val sectionHighway: String = "",
    val sectionName: String = "",
    val sectionLengthKm: String = "",
    val speedLimitKmh: Int = 0,
    val pacingLabel: String = "Pripravljenost · ni aktivnega odseka",
    val remainingKmText: String = "",
    val remainingTimeText: String = "",
    val progressPercent: Int = 0,
    val approachText: String = "",
    val isOverLimit: Boolean = false,
)

data class CarSectionItem(
    val id: String,
    val highway: String,
    val name: String,
    val direction: String,
    val speedLimitKmh: Int,
    val lengthKm: Double,
)

/**
 * In-process reactive bridge fed by Flutter's `si.sekcijsko.app/car_bridge` MethodChannel
 * and observed by Android Auto [DriveCarScreen] & [SectionsCarScreen].
 */
object CarTelemetryStore {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val listeners = CopyOnWriteArraySet<() -> Unit>()

    @Volatile
    var telemetry: CarTelemetrySnapshot = CarTelemetrySnapshot()
        private set

    @Volatile
    var sections: List<CarSectionItem> = emptyList()
        private set

    fun addListener(listener: () -> Unit) {
        listeners.add(listener)
    }

    fun removeListener(listener: () -> Unit) {
        listeners.remove(listener)
    }

    fun updateTelemetry(map: Map<*, *>) {
        telemetry = CarTelemetrySnapshot(
            phase = map["phase"] as? String ?: "standby",
            status = map["status"] as? String ?: "idle",
            gpsLabel = map["gpsLabel"] as? String ?: "Iščem GPS...",
            inTunnel = map["inTunnel"] as? Boolean ?: false,
            currentSpeedKmh = (map["currentSpeedKmh"] as? Number)?.toInt() ?: 0,
            averageSpeedKmh = (map["averageSpeedKmh"] as? Number)?.toInt() ?: 0,
            sectionHighway = map["sectionHighway"] as? String ?: "",
            sectionName = map["sectionName"] as? String ?: "",
            sectionLengthKm = map["sectionLengthKm"] as? String ?: "",
            speedLimitKmh = (map["speedLimitKmh"] as? Number)?.toInt() ?: 0,
            pacingLabel = map["pacingLabel"] as? String ?: "Pripravljenost · ni aktivnega odseka",
            remainingKmText = map["remainingKmText"] as? String ?: "",
            remainingTimeText = map["remainingTimeText"] as? String ?: "",
            progressPercent = (map["progressPercent"] as? Number)?.toInt() ?: 0,
            approachText = map["approachText"] as? String ?: "",
            isOverLimit = map["isOverLimit"] as? Boolean ?: false,
        )
        notifyListeners()
    }

    fun updateSections(rawList: List<*>) {
        val parsed = rawList.mapNotNull { entry ->
            val map = entry as? Map<*, *> ?: return@mapNotNull null
            CarSectionItem(
                id = map["id"] as? String ?: "",
                highway = map["highway"] as? String ?: "",
                name = map["name"] as? String ?: "",
                direction = map["direction"] as? String ?: "",
                speedLimitKmh = (map["speedLimitKmh"] as? Number)?.toInt() ?: 100,
                lengthKm = (map["lengthKm"] as? Number)?.toDouble() ?: 0.0,
            )
        }
        sections = parsed
        notifyListeners()
    }

    private fun notifyListeners() {
        mainHandler.post {
            for (listener in listeners) {
                listener()
            }
        }
    }
}
