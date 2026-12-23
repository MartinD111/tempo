package si.sekcijsko.sekcijsko_merjenje.core

import android.content.Context
import java.io.IOException
import org.json.JSONException
import org.json.JSONObject

internal data class Region(val id: String, val lat: Double, val lon: Double, val radius: Float)

/** Wake regions upstream of each section, read from the catalog that Dart uses. */
internal object Approaches {
    // Fixed Flutter asset location. Readable without booting an engine.
    private const val ASSET = "flutter_assets/assets/data/catalog.json"

    fun parse(json: String): List<Region> = try {
        val sections = JSONObject(json).getJSONArray("sections")
        (0 until sections.length()).flatMap { i ->
            val section = sections.getJSONObject(i)
            val regions = section.optJSONObject("approach")?.getJSONArray("regions")
                ?: return@flatMap emptyList<Region>()
            (0 until regions.length()).map { j ->
                val region = regions.getJSONObject(j)
                val center = region.getJSONArray("center")
                Region(
                    section.getString("id") + "/" + region.getString("id"),
                    center.getDouble(0), center.getDouble(1),
                    region.getDouble("radiusMeters").toFloat(),
                )
            }
        }
    } catch (_: JSONException) {
        emptyList()
    }

    fun load(context: Context): List<Region> = try {
        context.assets.open(ASSET).bufferedReader().use { parse(it.readText()) }
    } catch (_: IOException) {
        emptyList()
    }
}
