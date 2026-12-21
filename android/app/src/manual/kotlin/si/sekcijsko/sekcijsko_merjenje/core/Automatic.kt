package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context

/** Public/manual builds contain neither wake receivers nor automatic registration code. */
@Suppress("UNUSED_PARAMETER")
internal object Automatic {
    const val supported = false
    fun optedIn(context: Context) = false
    fun active(context: Context) = false
    fun allowed(context: Context) = false
    fun registration() = "unsupported"
    fun set(context: Context, enabled: Boolean, done: (Boolean) -> Unit) = done(!enabled)
    fun refresh(context: Context) = Unit
}
