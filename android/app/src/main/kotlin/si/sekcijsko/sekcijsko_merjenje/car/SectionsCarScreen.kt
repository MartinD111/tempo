package si.sekcijsko.sekcijsko_merjenje.car

import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.ItemList
import androidx.car.app.model.ListTemplate
import androidx.car.app.model.Row
import androidx.car.app.model.Template
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import java.util.Locale

/**
 * Android Auto template screen listing Slovenian highway average-speed sections.
 */
class SectionsCarScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

    private val onStoreChanged: () -> Unit = { invalidate() }

    init {
        lifecycle.addObserver(this)
    }

    override fun onStart(owner: LifecycleOwner) {
        CarTelemetryStore.addListener(onStoreChanged)
        invalidate()
    }

    override fun onStop(owner: LifecycleOwner) {
        CarTelemetryStore.removeListener(onStoreChanged)
    }

    override fun onGetTemplate(): Template {
        val listBuilder = ItemList.Builder()
            .setNoItemsMessage("Nalagam slovenske odseke...")

        // Android Auto enforces a maximum visible list limit per template (typically 6–12 items).
        val items = CarTelemetryStore.sections.take(6)
        for (sec in items) {
            val kmFormatted = String.format(Locale.US, "%.1f", sec.lengthKm).replace('.', ',')
            listBuilder.addItem(
                Row.Builder()
                    .setTitle("${sec.highway} ${sec.name}")
                    .addText("${sec.direction} · $kmFormatted km · Omejitev ${sec.speedLimitKmh} km/h")
                    .build()
            )
        }

        return ListTemplate.Builder()
            .setTitle("Odseki (Slovenija)")
            .setHeaderAction(Action.BACK)
            .setSingleList(listBuilder.build())
            .build()
    }
}
