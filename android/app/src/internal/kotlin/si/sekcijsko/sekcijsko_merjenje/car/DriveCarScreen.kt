package si.sekcijsko.sekcijsko_merjenje.car

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.text.SpannableString
import android.text.Spanned
import android.util.Log
import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.CarColor
import androidx.car.app.model.ForegroundCarColorSpan
import androidx.car.app.model.Header
import androidx.car.app.model.Pane
import androidx.car.app.model.PaneTemplate
import androidx.car.app.model.Row
import androidx.car.app.model.Template
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner

/**
 * Shows the drive that runs on the phone. It cannot start one: Android starts a
 * manual drive only while the app is visible.
 *
 * The title, the row count and the row titles must never change. The host
 * counts such a change as a new template and closes the app after five.
 */
internal class DriveCarScreen(
    carContext: CarContext,
    private val refresh: (Screen) -> Unit = Screen::invalidate,
) : Screen(carContext), DefaultLifecycleObserver {
    // Read once, so that switching the language cannot change the row titles.
    private val slovene = carContext.getSharedPreferences("FlutterSharedPreferences", 0).let {
        val phone = carContext.resources.configuration.locales[0].language == "sl"
        try { it.getBoolean("flutter.tempoSl", phone) } catch (_: ClassCastException) { phone }
    }
    private val main = Handler(Looper.getMainLooper())
    private val pace = CarPace()
    private val redraw = Runnable { draw() }
    private val changed: () -> Unit = {
        main.removeCallbacks(redraw)
        val wait = pace.wait(CarFeed.view?.phase, SystemClock.elapsedRealtime())
        if (wait == 0L) draw() else main.postDelayed(redraw, wait)
    }

    init { lifecycle.addObserver(this) }

    override fun onStart(owner: LifecycleOwner) {
        CarFeed.listen(changed)
        draw()
    }

    override fun onStop(owner: LifecycleOwner) {
        CarFeed.forget(changed)
        main.removeCallbacks(redraw)
    }

    private fun draw() {
        pace.shown(CarFeed.view?.phase, SystemClock.elapsedRealtime())
        try {
            refresh(this)
        } catch (e: RuntimeException) {
            // The host refused. The drive runs in this process and must survive.
            Log.w("TempoCar", "Could not redraw", e)
        }
    }

    override fun onGetTemplate(): Template = try {
        template(CarFeed.view)
    } catch (e: RuntimeException) {
        Log.w("TempoCar", "Could not draw", e)
        template(null)
    }

    private fun template(view: CarView?): Template {
        val average = view?.averageKmh?.let {
            "$it km/h · " + if (view.sectionAverage) word("odsek", "section") else word("vožnja", "trip")
        }
        val section = listOfNotNull(view?.sectionName, view?.remaining.takeIf { view?.phase != "completed" })
        val status = when {
            view == null -> word("Ni aktivne vožnje", "No active drive")
            // Only the phase `over` says it in its own status.
            view.overLimit && view.phase != "over" -> "${view.status} · " + word("čez omejitev", "over the limit")
            else -> view.status
        }
        val pane = Pane.Builder()
            .addRow(row(word("Povprečje", "Average"), average.warnIf(view?.overLimit)))
            .addRow(row(word("Trenutna hitrost", "Current speed"), view?.currentKmh.kmh()))
            .addRow(row(word("Omejitev", "Limit"), view?.limitKmh.kmh()))
            .addRow(row(word("Stanje", "Status"), status.warnIf(view?.overLimit), section.joinToString(" · ")))
            .build()
        return PaneTemplate.Builder(pane)
            .setHeader(Header.Builder().setTitle("Tempo").setStartHeaderAction(Action.APP_ICON).build())
            .build()
    }

    private fun row(title: String, vararg texts: CharSequence) = Row.Builder().setTitle(title)
        .apply { texts.filter { it.isNotEmpty() }.forEach { addText(it) } }
        .build()

    private fun word(sl: String, en: String) = if (slovene) sl else en
    private fun Int?.kmh() = if (this == null) UNKNOWN else "$this km/h"

    /** Colour supports the status text. It never carries the warning alone. */
    private fun String?.warnIf(over: Boolean?): CharSequence {
        if (this == null) return UNKNOWN
        if (over != true) return this
        return SpannableString(this).apply {
            setSpan(ForegroundCarColorSpan.create(CarColor.RED), 0, length, Spanned.SPAN_INCLUSIVE_EXCLUSIVE)
        }
    }

    private companion object { const val UNKNOWN = "—" }
}
