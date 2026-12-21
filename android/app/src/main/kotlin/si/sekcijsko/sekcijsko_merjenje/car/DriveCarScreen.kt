package si.sekcijsko.sekcijsko_merjenje.car

import androidx.car.app.CarContext
import androidx.car.app.Screen
import androidx.car.app.model.Action
import androidx.car.app.model.ActionStrip
import androidx.car.app.model.CarColor
import androidx.car.app.model.Pane
import androidx.car.app.model.PaneTemplate
import androidx.car.app.model.Row
import androidx.car.app.model.Template
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner

/**
 * Primary Android Auto dashboard screen showing live Slovenian section-control
 * telemetry (average speed, limit, smart pacing guidance, remaining distance, tunnel hint).
 */
class DriveCarScreen(carContext: CarContext) : Screen(carContext), DefaultLifecycleObserver {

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
        val t = CarTelemetryStore.telemetry
        val paneBuilder = Pane.Builder()

        val title = when (t.phase) {
            "active" -> "${t.sectionHighway} ${t.sectionName}".trim().ifEmpty { "Aktivni odsek" }
            "completed" -> "Odsek zaključen · ${t.sectionHighway}"
            else -> "TEMPO"
        }

        if (t.phase == "active" || t.phase == "completed") {
            val speedHeadline = if (t.phase == "completed") {
                "Končno povprečje: ${t.averageSpeedKmh} km/h (omejitev ${t.speedLimitKmh} km/h)"
            } else {
                "Povprečje: ${t.averageSpeedKmh} km/h · Omejitev ${t.speedLimitKmh} km/h"
            }

            val currentLine = if (t.inTunnel) {
                "Tunel · čakam GPS (merjenje časa teče)"
            } else {
                "Trenutna hitrost: ${t.currentSpeedKmh} km/h"
            }

            paneBuilder.addRow(
                Row.Builder()
                    .setTitle(speedHeadline)
                    .addText(currentLine)
                    .build()
            )

            paneBuilder.addRow(
                Row.Builder()
                    .setTitle(t.pacingLabel)
                    .addText("${t.remainingKmText} · ${t.remainingTimeText} (${t.progressPercent} %)")
                    .build()
            )
        } else {
            paneBuilder.addRow(
                Row.Builder()
                    .setTitle("Trenutna hitrost: ${t.currentSpeedKmh} km/h")
                    .addText(t.gpsLabel)
                    .build()
            )

            val nextSectionTitle = if (t.sectionName.isNotEmpty()) {
                "Naslednji: ${t.sectionHighway} ${t.sectionName}"
            } else {
                "Pripravljenost · ni aktivnega odseka"
            }
            val nextSubtitle = if (t.speedLimitKmh > 0) {
                "${t.approachText.ifEmpty { "Slovenija" }} · Omejitev ${t.speedLimitKmh} km/h"
            } else {
                "100 % brez povezave · lokalno shranjevanje"
            }

            paneBuilder.addRow(
                Row.Builder()
                    .setTitle(nextSectionTitle)
                    .addText(nextSubtitle)
                    .build()
            )
        }

        val statusActionColor = when (t.status) {
            "over" -> CarColor.RED
            "warn" -> CarColor.YELLOW
            "safe" -> CarColor.GREEN
            else -> CarColor.DEFAULT
        }

        paneBuilder.addAction(
            Action.Builder()
                .setTitle("Odseki (${CarTelemetryStore.sections.size})")
                .setBackgroundColor(statusActionColor)
                .setOnClickListener {
                    screenManager.push(SectionsCarScreen(carContext))
                }
                .build()
        )

        val actionStrip = ActionStrip.Builder()
            .addAction(
                Action.Builder()
                    .setTitle("Odseki")
                    .setOnClickListener {
                        screenManager.push(SectionsCarScreen(carContext))
                    }
                    .build()
            )
            .build()

        return PaneTemplate.Builder(paneBuilder.build())
            .setTitle(title)
            .setHeaderAction(Action.APP_ICON)
            .setActionStrip(actionStrip)
            .build()
    }
}
