package app.lrvdlinden.routevrij

import org.json.JSONArray

/** Een tekstbord boven of langs de weg, met wat er nu op staat (NDW). De server leest het plaatje. Zelfde regels als ios/App/Kern/Borden.swift. */
data class BordTijd(val weg: String, val naar: String, val min: Int?)
data class NaviBord(val id: String, val soort: String, val regels: List<String>, val lat: Double, val lon: Double, val op: Int = 0, val koers: Int? = null, val zin: String? = null, val beeld: String? = null, val tijden: List<BordTijd> = emptyList()) {
    /** Weg dicht, omleiding of werk. */
    val letOp get() = soort == "letop"
    val kort get() = zin ?: regels.joinToString(" ")
}
fun leesBorden(a: JSONArray?, bij: Int = 0): List<NaviBord> = if (a == null) emptyList() else (0 until a.length()).mapNotNull { i -> runCatching { val o = a.getJSONObject(i); val r = o.optJSONArray("regels"); val t = o.optJSONArray("tijden")
    NaviBord(o.getString("id"), o.optString("bord", "info"), if (r == null) emptyList() else (0 until r.length()).map { r.getString(it) }, o.getDouble("lat"), o.getDouble("lon"), o.optInt("op") + bij, if (o.isNull("koers")) null else o.optInt("koers"),
        if (o.isNull("zin")) null else o.optString("zin").ifEmpty { null }, if (o.isNull("beeld")) null else o.optString("beeld").ifEmpty { null },
        if (t == null) emptyList() else (0 until t.length()).map { n -> t.getJSONObject(n).let { BordTijd(it.optString("weg"), it.optString("naar"), if (it.isNull("min")) null else it.optInt("min")) } }) }.getOrNull() }

/** Welke borden je wilt zien: alleen wat belangrijk is, alles, of niets. */
val BORDKEUZES = listOf("belangrijk", "alles", "uit")
fun bordKeuze(k: String) = when (k) { "alles" -> tr("Alle borden"); "uit" -> tr("Uit"); else -> tr("Alleen als het belangrijk is") }
fun NaviKeuzes.toont(b: NaviBord) = borden == "alles" || borden == "belangrijk" && b.letOp

/** Wat de stem zegt. Alleen bij een waarschuwing waarvan elk teken gelezen is. */
fun bordZin(b: NaviBord, d: Double): String? = if (b.letOp && b.zin != null) tr("Let op. Over %1 staat op het bord: %2.", NaviTekst.gesproken(d), b.zin) else null
/** Het eerstvolgende bord dat je wilt zien. Een waarschuwing tonen we eerder dan een reistijd. */
fun NaviRoute.bord(op: Double, k: NaviKeuzes): NaviBord? = borden.firstOrNull { val d = it.op - op; d > -15 && d < (if (it.letOp) 2500 else 1200) && k.toont(it) }
/** Over welke weg van het bord jouw route gaat. Alleen als dat er precies één is. */
fun NaviRoute.rij(b: NaviBord, s: Spoor): Int? {
    val w = stappen.indices.filter { it < s.stapOp.size && s.stapOp[it] < b.op + 25_000 && (it + 1 >= s.stapOp.size || s.stapOp[it + 1] > b.op) }.flatMap { listOf(stappen[it].weg, stappen[it].bord.orEmpty()) }.map { it.uppercase() }.toSet()
    return b.tijden.indices.filter { b.tijden[it].weg.isNotEmpty() && b.tijden[it].weg.uppercase() in w }.singleOrNull() }
