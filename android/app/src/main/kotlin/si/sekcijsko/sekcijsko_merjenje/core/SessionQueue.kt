package si.sekcijsko.sekcijsko_merjenje.core

import java.util.UUID

/** Main-thread only. Never persisted, scoped to a single drive. */
internal class SessionQueue {
    private val fixes = ArrayDeque<Map<String, Any>>()
    private var sequence = 0L
    var sessionId = ""
        private set
    var validating = false
        private set

    fun begin(automatic: Boolean) {
        fixes.clear()
        sequence = 0
        sessionId = UUID.randomUUID().toString()
        validating = automatic
    }

    fun append(payload: Map<String, Any>): Map<String, Any> {
        val event = payload + mapOf(
            "version" to 1, "sessionId" to sessionId, "sequence" to ++sequence,
            "source" to if (validating) "automatic" else "manual",
        )
        if (fixes.size == 32) fixes.removeFirst()
        fixes.addLast(event)
        return event
    }

    fun after(last: Long) = fixes.filter { (it["sequence"] as Long) > last }

    fun end() {
        fixes.clear()
        validating = false
        sessionId = ""
    }
}
