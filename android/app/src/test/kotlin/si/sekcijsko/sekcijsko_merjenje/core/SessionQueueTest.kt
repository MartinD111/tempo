package si.sekcijsko.sekcijsko_merjenje.core

import org.junit.Assert.*
import org.junit.Test

class SessionQueueTest {
    @Test fun boundedOrderedAndIdempotent() {
        val queue = SessionQueue()
        queue.begin(false)
        repeat(50) { queue.append(mapOf("i" to it)) }
        assertEquals(32, queue.after(0).size)
        assertEquals(listOf(49L, 50L), queue.after(48).map { it["sequence"] })
        assertEquals(queue.after(48), queue.after(48))
        assertEquals("manual", queue.after(49).single()["source"])
    }

    @Test fun stopClearsPositionsAndNewSessionResetsCursor() {
        val queue = SessionQueue()
        queue.begin(true)
        val old = queue.sessionId
        queue.append(mapOf("latitude" to 0))
        assertEquals("automatic", queue.after(0).single()["source"])
        queue.end()
        assertTrue(queue.after(0).isEmpty())
        queue.begin(false)
        assertNotEquals(old, queue.sessionId)
        assertEquals(1L, queue.append(emptyMap())["sequence"])
    }

    @Test fun aWaitingWakeOutlastsAJamBeforeThePortal() {
        assertTrue(SessionQueue.MAX_WAKE_MS >= 45 * 60 * 1000L)
    }

    @Test fun aWaitingWakeIsNotADrive() {
        val queue = SessionQueue()
        assertFalse(queue.driving)
        queue.begin(true)
        assertFalse(queue.driving)
        queue.promote()
        assertTrue(queue.driving)
        queue.end()
        assertFalse(queue.driving)
        queue.begin(false)
        assertTrue(queue.driving)
    }

    @Test fun promotionKeepsSessionAndSequence() {
        val queue = SessionQueue()
        queue.begin(true)
        val id = queue.sessionId
        queue.append(emptyMap())
        assertTrue(queue.promote())
        assertFalse(queue.validating)
        assertTrue(queue.promoted)
        assertEquals(id, queue.sessionId)
        val next = queue.append(emptyMap())
        assertEquals(2L, next["sequence"])
        assertEquals("automatic", next["source"])
        assertFalse(queue.promote())
        queue.end()
        assertFalse(queue.promoted)
        queue.begin(false)
        assertFalse(queue.promote())
    }
}
