package app.lrvdlinden.routevrij

import java.net.URLDecoder

/** Wat een link, tegel of snelkoppeling mag vragen. Geen enkele opdracht plaatst een melding of begint te rijden: dat doet de gebruiker met een tik. */
sealed interface Opdracht {
    data object Huis : Opdracht; data object Werk : Opdracht; data object Meerijden : Opdracht; data object Melden : Opdracht; data object Auto : Opdracht
    /** De geplande rit uit de herinnering. */
    data object Gepland : Opdracht
    data class Naar(val plek: Plek, val modus: String = "auto", val vermijd: Set<String> = emptySet()) : Opdracht
    data class Zoek(val tekst: String, val modus: String = "auto", val vermijd: Set<String> = emptySet()) : Opdracht
}

object Links {
    private val VAST = mapOf("naar/huis" to Opdracht.Huis, "naar/werk" to Opdracht.Werk, "meerijden" to Opdracht.Meerijden, "melden" to Opdracht.Melden, "auto" to Opdracht.Auto, "gepland" to Opdracht.Gepland)
    private const val GETAL = """[+-]?\d{1,3}(?:\.\d{1,15})?"""
    private val PLEK = Regex("""^\s*(?:loc:)?($GETAL)\s*,\s*($GETAL)\s*(?:\((.*)\))?\s*$""", RegexOption.DOT_MATCHES_ALL)

    /** Alleen bekende paden en geldige coördinaten; al het andere is null. */
    fun lees(link: String?): Opdracht? {
        val u = link?.takeIf { it.length <= 2000 } ?: return null; val i = u.indexOf(':'); if (i < 0) return null
        val rest = u.substring(i + 1).substringBefore('#')
        return when (u.substring(0, i).lowercase()) { "routevrij" -> if (rest.startsWith("//")) VAST[rest.drop(2).trimEnd('/')] else null; "geo" -> geo(rest); "google.navigation" -> google(rest); else -> null }
    }
    /** geo:52.1,5.2 · geo:0,0?q=52.1,5.2(Naam) · geo:0,0?q=Marktplein 1, Apeldoorn */
    private fun geo(r: String): Opdracht? { val q = vragen(r.substringAfter('?', ""))["q"]
        if (!q.isNullOrBlank()) return doel(q, "auto", emptySet())
        return plek(r.substringBefore('?').substringBefore(';'))?.let { Opdracht.Naar(it) } }
    /** google.navigation:q=52.1,5.2&mode=w&avoid=tf */
    private fun google(r: String): Opdracht? { val v = vragen(r.removePrefix("//").removePrefix("/").removePrefix("?")); val q = v["q"] ?: v["ll"] ?: return null
        val a = v["avoid"].orEmpty(); return doel(q, when (v["mode"]) { "b" -> "fiets"; "w" -> "lopen"; else -> "auto" }, setOfNotNull("tol".takeIf { 't' in a }, "snelweg".takeIf { 'h' in a }, "veer".takeIf { 'f' in a })) }
    private fun doel(q: String, modus: String, vermijd: Set<String>): Opdracht? {
        // lijkt het op coördinaten, dan moeten ze ook kloppen: niet alsnog als adres opzoeken
        if (PLEK.matches(q)) return plek(q)?.let { Opdracht.Naar(it, modus, vermijd) }
        return schoon(q, 200).takeIf { it.length >= 2 }?.let { Opdracht.Zoek(it, modus, vermijd) } }
    private fun plek(t: String): Plek? { val m = PLEK.find(t) ?: return null; val la = m.groupValues[1].toDoubleOrNull() ?: return null; val lo = m.groupValues[2].toDoubleOrNull() ?: return null
        return if (geldig(la, lo)) Plek("adres", schoon(m.groupValues[3], 80).ifEmpty { tr("Gekozen plek") }, la, lo) else null }
    fun geldig(la: Double, lo: Double) = la.isFinite() && lo.isFinite() && la in -85.0..85.0 && lo in -180.0..180.0 && !(la == 0.0 && lo == 0.0)
    /** Geen regeleindes, stuurtekens of tekens die de leesrichting omdraaien. */
    fun schoon(t: String, max: Int) = t.map { if (it.isISOControl() || Character.getType(it) == Character.FORMAT.toInt()) ' ' else it }.joinToString("").replace(Regex("""\s+"""), " ").trim().take(max).trim()
    private fun vragen(t: String): Map<String, String> = t.split('&').filter { '=' in it }.associate { it.substringBefore('=') to (runCatching { URLDecoder.decode(it.substringAfter('='), "UTF-8") }.getOrNull() ?: "") }
}
