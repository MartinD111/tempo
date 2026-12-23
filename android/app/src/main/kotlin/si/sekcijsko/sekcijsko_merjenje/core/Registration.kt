package si.sekcijsko.sekcijsko_merjenje.core

/** What an attempt to register the wake triggers achieved. */
internal data class Registration(val status: String, val armed: Boolean) {
    companion object {
        fun of(motion: Boolean, region: Boolean) = Registration(
            when {
                motion && region -> "motion+region"
                motion -> "motion"
                region -> "region"
                else -> "noTrigger"
            },
            // Motion alone wakes only once the phone notices a vehicle.
            region,
        )
    }
}
