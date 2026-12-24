package si.sekcijsko.sekcijsko_merjenje.car

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Looper
import androidx.car.app.model.PaneTemplate
import androidx.car.app.testing.ScreenController
import androidx.car.app.testing.TestCarContext
import androidx.car.app.validation.HostValidator
import androidx.lifecycle.Lifecycle
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.time.Duration
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class DriveCarScreenTest {
    private lateinit var context: TestCarContext

    private fun view(
        phase: String, average: Int? = 97, current: Int? = 102, over: Boolean = false,
        section: Boolean = true, language: String = "sl",
    ) = mapOf(
        "phase" to phase, "status" to "Merjenje poteka", "language" to language,
        "sectionName" to if (section) "A1 Logatec – Vrhnika" else null,
        "limitKmh" to if (section) 100 else null, "averageKmh" to average,
        "sectionAverage" to section, "currentKmh" to current,
        "remaining" to if (section) "7,2 km" else null, "overLimit" to over,
    )

    @Before fun setUp() {
        CarFeed.end(null)
        val app = RuntimeEnvironment.getApplication()
        // The language chosen in the app, where Flutter's shared_preferences keeps it.
        app.getSharedPreferences("FlutterSharedPreferences", 0).edit().putBoolean("flutter.tempoSl", true).commit()
        context = TestCarContext.createCarContext(app)
    }

    private fun render(screen: DriveCarScreen) = screen.onGetTemplate() as PaneTemplate
    private fun titles(t: PaneTemplate) =
        listOf(t.header?.title.toString()) + t.pane.rows.map { it.title.toString() }
    private fun texts(t: PaneTemplate) =
        t.pane.rows.map { row -> row.texts.joinToString(" | ") { it.toString() } }

    /** A changed title or row count makes a new template, and the host closes the app after five. */
    @Test fun titlesAndRowsNeverChange() {
        val screen = DriveCarScreen(context)
        val first = titles(render(screen))
        val phases = listOf("noSignal", "waiting", "approaching", "measuring", "over", "completed")
        for (phase in phases) for (section in listOf(true, false)) for (average in listOf(null, 0, 97)) {
            CarFeed.update(view(phase, average, average, phase == "over", section, "en"))
            assertEquals(phase, first, titles(render(screen)))
        }
        CarFeed.end(null)
        assertEquals(first, titles(render(screen)))
        assertEquals("Tempo", first.first())
        @Suppress("DEPRECATION") // What car hosts older than the header API read.
        assertEquals("Tempo", render(screen).title.toString())
    }

    @Test fun averageComesFirstAndCurrentSecond() {
        CarFeed.update(view("measuring"))
        val rows = texts(render(DriveCarScreen(context)))
        assertEquals("97 km/h · odsek", rows[0])
        assertEquals("102 km/h", rows[1])
        assertEquals("100 km/h", rows[2])
        assertEquals("Merjenje poteka | A1 Logatec – Vrhnika · 7,2 km", rows[3])
    }

    @Test fun unknownIsADashAndAStandstillIsZero() {
        CarFeed.update(view("noSignal", null, null, section = false))
        assertEquals(listOf("—", "—", "—", "Merjenje poteka"), texts(render(DriveCarScreen(context))))
        CarFeed.update(view("measuring", 40, 0))
        assertEquals("0 km/h", texts(render(DriveCarScreen(context)))[1])
    }

    @Test fun aTripAverageIsNamed() {
        CarFeed.update(view("waiting", 74, 82, section = false))
        assertEquals("74 km/h · vožnja", texts(render(DriveCarScreen(context)))[0])
    }

    @Test fun afterADriveTheResultStaysAndSpeedsGo() {
        CarFeed.update(view("measuring"))
        CarFeed.end(view("completed", 99, 60))
        val done = texts(render(DriveCarScreen(context)))
        assertEquals("99 km/h · odsek", done[0])
        assertEquals("—", done[1])
        CarFeed.update(view("measuring"))
        CarFeed.end(null)
        val none = texts(render(DriveCarScreen(context)))
        assertEquals(listOf("—", "—", "—"), none.take(3))
        assertEquals("Ni aktivne vožnje", none[3])
    }

    @Test fun anOldResultDoesNotWaitForTheNextTrip() {
        CarFeed.update(view("measuring"))
        CarFeed.end(view("completed", 99))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(59))
        assertEquals("99 km/h · odsek", texts(render(DriveCarScreen(context)))[0])
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals("—", texts(render(DriveCarScreen(context)))[0])
    }

    @Test fun aNewDriveIsNotClearedByTheOldResult() {
        CarFeed.end(view("completed", 99))
        CarFeed.update(view("measuring", 90))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(61))
        assertEquals("90 km/h · odsek", texts(render(DriveCarScreen(context)))[0])
    }

    /** The drive shares this process, so an uncaught host error would end it. */
    @Test fun aHostThatRefusesARedrawCannotEndTheDrive() {
        var asked = 0
        val screen = DriveCarScreen(context) { asked++; throw IllegalStateException("host") }
        val controller = ScreenController(screen)
        controller.moveToState(Lifecycle.State.STARTED)
        CarFeed.update(view("measuring", 90))
        CarFeed.update(view("measuring", 91))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(3))
        CarFeed.end(null)
        assertTrue("asked $asked times", asked >= 4)
        controller.moveToState(Lifecycle.State.DESTROYED)
    }

    @Test fun aFailingObserverStopsNeitherTheOthersNorTheClearing() {
        var seen = 0
        val broken: () -> Unit = { throw IllegalStateException("screen") }
        val healthy: () -> Unit = { seen++ }
        CarFeed.listen(broken)
        CarFeed.listen(healthy)
        try {
            CarFeed.end(view("completed", 99))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(61))
            assertEquals(2, seen)
            assertNull(CarFeed.view)
        } finally {
            CarFeed.forget(broken)
            CarFeed.forget(healthy)
        }
    }

    @Test fun overTheLimitIsAlwaysSaidInWords() {
        CarFeed.update(view("completed", 104, over = true))
        assertTrue(texts(render(DriveCarScreen(context)))[3].startsWith("Merjenje poteka · čez omejitev"))
        CarFeed.update(view("over", 104, over = true)) // Its status already says so.
        assertTrue(texts(render(DriveCarScreen(context)))[3].startsWith("Merjenje poteka |"))
    }

    @Test fun badDataNeverThrows() {
        for (bad in listOf(null, "x", emptyMap<String, Any>(), mapOf("phase" to 3), mapOf("phase" to "over", "averageKmh" to "x"))) {
            CarFeed.update(bad)
            assertEquals(4, render(DriveCarScreen(context)).pane.rows.size)
        }
    }

    @Test fun aVisibleScreenFollowsTheFeedAndAClosedOneDoesNot() {
        val screen = DriveCarScreen(context)
        val controller = ScreenController(screen)
        controller.moveToState(Lifecycle.State.STARTED)
        assertEquals(1, CarFeed.listeners)
        controller.moveToState(Lifecycle.State.DESTROYED)
        assertEquals(0, CarFeed.listeners)
    }

    @Test fun onlyDebugBuildsAcceptAnyHost() {
        val service = Robolectric.buildService(SekcijskoCarAppService::class.java, Intent()).get()
        val app = service.applicationInfo
        app.flags = app.flags or ApplicationInfo.FLAG_DEBUGGABLE
        assertSame(HostValidator.ALLOW_ALL_HOSTS_VALIDATOR, service.createHostValidator())
        app.flags = app.flags and ApplicationInfo.FLAG_DEBUGGABLE.inv()
        val strict = service.createHostValidator()
        assertNotSame(HostValidator.ALLOW_ALL_HOSTS_VALIDATOR, strict)
        assertTrue("com.google.android.projection.gearhead" in strict.allowedHosts)
    }
}
