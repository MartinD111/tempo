package si.sekcijsko.sekcijsko_merjenje.car

import io.flutter.plugin.common.BinaryMessenger

/** The public app has no car display. Dart notices the missing channel and stops asking. */
internal object CarBridge {
    fun attach(messenger: BinaryMessenger) = Unit
}
