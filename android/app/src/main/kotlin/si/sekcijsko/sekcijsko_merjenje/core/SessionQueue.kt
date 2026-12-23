package si.sekcijsko.sekcijsko_merjenje.core

import java.util.UUID

/** Main-thread only. Never persisted, scoped to a single drive. */
internal class SessionQueue {
    companion object {
        // A jam can hold the car between the wake and the portal for a long time.
        // This is only the safety net: Dart ends a hopeless wait much sooner.
        const val MAX_WAKE_MS = 60 * 60 * 1000L
    }

    private val fixes = ArrayDeque<Map<String, Any>>()
    private var sequence = 0L
    var sessionId = ""
        private set
    var validating = false
        private set
    /** A wake that became a drive. */
    var promoted = false
        private set

    /** A drive is going on. A wake still waiting for its section is not one. */
    val driving get() = sessionId.isNotEmpty() && !validating

    fun begin(automatic: Boolean) {
        fixes.clear()
        sequence = 0
        sessionId = UUID.randomUUID().toString()
        validating = automatic
        promoted = false
    }

    fun promote(): Boolean {
        if (!validating) return false
        validating = false
        promoted = true
        return true
    }

    fun append(payload: Map<String, Any>): Map<String, Any> {
        val event = payload + mapOf(
            "version" to 1, "sessionId" to sessionId, "sequence" to ++sequence,
            "source" to if (validating || promoted) "automatic" else "manual",
        )
        if (fixes.size == 32) fixes.removeFirst()
        fixes.addLast(event)
        return event
    }

    fun after(last: Long) = fixes.filter { (it["sequence"] as Long) > last }

    fun end() {
        fixes.clear()
        validating = false
        promoted = false
        sessionId = ""
    }
}
