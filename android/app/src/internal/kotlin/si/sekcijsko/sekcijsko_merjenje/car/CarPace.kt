package si.sekcijsko.sekcijsko_merjenje.car

/** Limits how often the car redraws. A new phase never waits. */
internal class CarPace {
    private var phase: String? = null
    private var at = Long.MIN_VALUE / 2

    fun wait(next: String?, nowMs: Long): Long =
        if (next != phase) 0 else (at + INTERVAL_MS - nowMs).coerceIn(0, INTERVAL_MS)

    fun shown(next: String?, nowMs: Long) {
        phase = next
        at = nowMs
    }

    private companion object { const val INTERVAL_MS = 2000L }
}
