package si.sekcijsko.sekcijsko_merjenje.car

import android.os.Handler
import android.os.Looper
import android.util.Log

/** One view of a drive, exactly as Dart sent it. Unknown values stay null. */
internal data class CarView(
    val phase: String,
    val status: String,
    val sectionName: String?,
    val limitKmh: Int?,
    val averageKmh: Int?,
    val sectionAverage: Boolean,
    val currentKmh: Int?,
    val remaining: String?,
    val overLimit: Boolean,
) {
    companion object {
        fun parse(raw: Any?): CarView? {
            val map = raw as? Map<*, *> ?: return null
            return CarView(
                phase = map["phase"] as? String ?: return null,
                status = map["status"] as? String ?: "",
                sectionName = map["sectionName"] as? String,
                limitKmh = (map["limitKmh"] as? Number)?.toInt(),
                averageKmh = (map["averageKmh"] as? Number)?.toInt(),
                sectionAverage = map["sectionAverage"] == true,
                currentKmh = (map["currentKmh"] as? Number)?.toInt(),
                remaining = map["remaining"] as? String,
                overLimit = map["overLimit"] == true,
            )
        }
    }
}

/** The latest view of this process. Main thread only. */
internal object CarFeed {
    private const val RESULT_STAYS_MS = 60_000L
    private val main = Handler(Looper.getMainLooper())
    private val clear = Runnable { set(null) }
    private val observers = LinkedHashSet<() -> Unit>()

    /** Null without a drive. */
    var view: CarView? = null
        private set
    val listeners get() = observers.size

    fun update(raw: Any?) {
        set(CarView.parse(raw) ?: return)
    }

    /** The last result stays for a minute, without a speed to mistake for a live one. */
    fun end(raw: Any?) {
        set(CarView.parse(raw)?.copy(currentKmh = null))
        if (view != null) main.postDelayed(clear, RESULT_STAYS_MS)
    }

    fun listen(observer: () -> Unit) { observers += observer }
    fun forget(observer: () -> Unit) { observers -= observer }

    private fun set(next: CarView?) {
        main.removeCallbacks(clear)
        if (next == view) return
        view = next
        observers.toList().forEach {
            try { it() } catch (e: RuntimeException) { Log.w("TempoCar", "Observer failed", e) }
        }
    }
}
