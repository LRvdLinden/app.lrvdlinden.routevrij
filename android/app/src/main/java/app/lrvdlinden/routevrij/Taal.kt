package app.lrvdlinden.routevrij

import org.json.JSONObject
import java.util.Locale

/**
 * Teksten in vier talen. De sleutel is de Nederlandse zin, met %1, %2 voor wat ingevuld wordt; de vertalingen staan in assets/talen.json.
 * iPhone en Android gebruiken hetzelfde bestand (talen/talen.json in de repo, verspreid door talen/verdeel.py).
 */
object Taal {
    val TALEN = listOf("nl", "de", "fr", "en")
    private var boek: Map<String, Map<String, String>> = emptyMap()
    /** Vaste taal voor tests en schermafbeeldingen. */
    var vast: String? = null
    val code: String get() = vast ?: Locale.getDefault().language.let { if (it in TALEN) it else "en" }
    val locale: Locale get() = if (Locale.getDefault().language == code) Locale.getDefault() else Locale.forLanguageTag(code)
    /** Voor de stem: een taal met land, want sommige spraakmotoren willen dat. */
    val stem: Locale get() = when (code) { "nl" -> Locale("nl", "NL"); "de" -> Locale.GERMANY; "fr" -> Locale.FRANCE; else -> Locale.UK }
    /** Waar adressen standaard gezocht worden. */
    val land: String get() = Locale.getDefault().country.takeIf { it in LANDEN } ?: when (code) { "de" -> "DE"; "fr" -> "BE"; else -> "NL" }
    fun laad(json: String) { val o = JSONObject(json); boek = o.keys().asSequence().associateWith { k -> o.getJSONObject(k).let { v -> v.keys().asSequence().associateWith { v.getString(it) } } } }
    fun zoek(nl: String): String = if (code == "nl") nl else boek[nl]?.get(code) ?: nl
}
private val PLEK = Regex("%([1-9])")
fun tr(nl: String, vararg x: Any?): String = Taal.zoek(nl).let { t -> if (x.isEmpty()) t else PLEK.replace(t) { m -> x.getOrNull(m.groupValues[1].toInt() - 1)?.toString() ?: "" } }
