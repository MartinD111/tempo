package si.sekcijsko.sekcijsko_merjenje.core

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class ApproachesTest {
    @Test fun readsEveryRegionFromTheBundledCatalog() {
        val regions = Approaches.parse(File("../../assets/data/catalog.json").readText())
        assertEquals(10, regions.size)
        assertEquals(10, regions.map { it.id }.toSet().size)
        val near = regions.single { it.id == "a1-logatec-vrhnika-lj/near" }
        assertEquals(45.89926, near.lat, 1e-9)
        assertEquals(14.25576, near.lon, 1e-9)
        assertEquals(2500f, near.radius, 0f)
    }

    @Test fun skipsSectionsWithoutAnApproach() {
        val regions = Approaches.parse(
            """{"sections":[{"id":"y"},{"id":"x","approach":{"regions":
               [{"id":"near","center":[1,2],"radiusMeters":2500}]}}]}""",
        )
        assertEquals(listOf("x/near"), regions.map { it.id })
    }

    @Test fun badInputGivesNoRegions() {
        assertTrue(Approaches.parse("not json").isEmpty())
        assertTrue(Approaches.parse("{}").isEmpty())
        assertTrue(
            Approaches.parse("""{"sections":[{"id":"x","approach":{"regions":[{"id":"far"}]}}]}""")
                .isEmpty(),
        )
    }
}
