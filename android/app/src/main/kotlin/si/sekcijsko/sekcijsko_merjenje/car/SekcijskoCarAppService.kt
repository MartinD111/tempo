package si.sekcijsko.sekcijsko_merjenje.car

import android.content.Intent
import androidx.car.app.CarAppService
import androidx.car.app.Screen
import androidx.car.app.Session
import androidx.car.app.validation.HostValidator

/**
 * Android Auto entry point serving live Slovenian average-speed templates.
 */
class SekcijskoCarAppService : CarAppService() {
    override fun createHostValidator(): HostValidator {
        // Allows Android Auto DHU and head units during development & testing.
        // For Play Store release, replace with HostValidator.Builder using official allowlist.
        return HostValidator.ALLOW_ALL_HOSTS_VALIDATOR
    }

    override fun onCreateSession(): Session = SekcijskoCarSession()
}

class SekcijskoCarSession : Session() {
    override fun onCreateScreen(intent: Intent): Screen {
        return DriveCarScreen(carContext)
    }
}
