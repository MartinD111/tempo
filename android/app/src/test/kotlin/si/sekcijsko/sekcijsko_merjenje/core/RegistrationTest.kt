package si.sekcijsko.sekcijsko_merjenje.core

import org.junit.Assert.*
import org.junit.Test

class RegistrationTest {
    @Test fun motionAloneDoesNotArmAutomaticStart() {
        assertEquals(Registration("motion", false), Registration.of(motion = true, region = false))
        assertEquals(Registration("region", true), Registration.of(motion = false, region = true))
        assertEquals(Registration("motion+region", true), Registration.of(motion = true, region = true))
        assertEquals(Registration("noTrigger", false), Registration.of(motion = false, region = false))
    }
}
