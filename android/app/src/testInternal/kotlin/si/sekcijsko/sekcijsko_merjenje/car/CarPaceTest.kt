package si.sekcijsko.sekcijsko_merjenje.car

import org.junit.Assert.*
import org.junit.Test

class CarPaceTest {
    @Test fun refreshesAtMostEveryTwoSeconds() {
        val pace = CarPace()
        assertEquals(0L, pace.wait("measuring", 10_000))
        pace.shown("measuring", 10_000)
        assertEquals(2000L, pace.wait("measuring", 10_000))
        assertEquals(500L, pace.wait("measuring", 11_500))
        assertEquals(0L, pace.wait("measuring", 12_000))
        assertEquals(0L, pace.wait("measuring", 60_000))
    }

    @Test fun aPhaseChangeDoesNotWait() {
        val pace = CarPace()
        pace.shown("measuring", 10_000)
        assertEquals(0L, pace.wait("over", 10_001))
    }
}
