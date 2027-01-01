package app.lrvdlinden.routevrij

import android.content.Context
import java.io.InputStream
import java.util.zip.GZIPInputStream
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.roundToInt

/** Eén hectometerpaal: "A2 Li 173,5". Zonder zijde op wegen met één rijbaan; een letter hoort bij een op- of afrit. */
data class HectoPaal(val weg: String, val zijde: String, val letter: String, val gemeente: String, val hm: Int, val lat: Double, val lon: Double,
    /** Rijrichting bij deze paal, in graden. Zonder zijde de richting waarin de nummers oplopen. */
    val koers: Double?) {
    val getal get() = "${hm / 10},${hm % 10}"
    val naam get() = listOf(weg, zijde, getal, letter).filter { it.isNotEmpty() }.joinToString(" ")
    /** "A2, links, 173,5": zo noem je hem aan de telefoon. */
    val gesproken get() = listOf(weg, if (zijde == "Re") tr("rechts") else if (zijde == "Li") tr("links") else "", getal, if (letter.isEmpty()) "" else tr("letter %1", letter.uppercase())).filter { it.isNotEmpty() }.joinToString(", ")
    /** "rijrichting noordwest" */
    val richting: String? get() = if (zijde.isEmpty() || koers == null) null else listOf(tr("rijrichting noord"), tr("rijrichting noordoost"), tr("rijrichting oost"), tr("rijrichting zuidoost"), tr("rijrichting zuid"), tr("rijrichting zuidwest"), tr("rijrichting west"), tr("rijrichting noordwest"))[(koers / 45).roundToInt() % 8]
    val kop get() = listOfNotNull(weg, richting).joinToString(", ")
    val onder get() = if (gemeente.isEmpty()) "" else tr("Gemeente %1", gemeente)
    fun adres() = Adres(naam, lat, lon)
}

/**
 * Alle 159.000 hectometerpalen van Nederland, uit het Nationaal Wegenbestand van Rijkswaterstaat. Ze zitten in de app (res/raw/palen.gz, gemaakt door
 * tools/palen_nl.py), dus zoeken en "Waar ben ik?" werken zonder internet en er gaat geen plek naar een server. Zelfde regels als ios/App/Kern/Palen.swift.
 */
object Palen {
    private class Weg(val naam: String, val zijde: String, val letter: String, val van: Int, val tot: Int)
    private class Boek(val la: IntArray, val lo: IntArray, val hm: ShortArray, val weg: ShortArray, val gem: ShortArray, val wegen: List<Weg>, val gemeenten: List<String>, val cel: IntArray, val volg: IntArray)
    @Volatile private var boek: Boek? = null
    private var begonnen = false
    val klaar get() = boek != null

    /** Leest het bestand één keer, op de achtergrond. */
    @Synchronized fun laad(c: Context) { if (begonnen) return; begonnen = true; val a = c.applicationContext
        Thread { runCatching { lees(a.resources.openRawResource(R.raw.palen)) }.onFailure { begonnen = false } }.apply { priority = Thread.MIN_PRIORITY }.start() }
    suspend fun wacht(c: Context) { laad(c); var n = 0; while (!klaar && n++ < 200) kotlinx.coroutines.delay(50) }

    fun lees(s: InputStream) {
        val ruw = s.use { it.readBytes() }; val b = if (ruw.size > 1 && ruw[0] == 0x1f.toByte() && ruw[1] == 0x8b.toByte()) GZIPInputStream(ruw.inputStream()).use { it.readBytes() } else ruw
        val max = 170_000; val la = IntArray(max); val lo = IntArray(max); val hm = ShortArray(max); val weg = ShortArray(max); val gem = ShortArray(max); var aantal = 0
        val wegen = ArrayList<Weg>(2800); var gemeenten = emptyList<String>(); var i = 0; val v = IntArray(4)
        while (i < b.size) {
            var j = i; while (j < b.size && b[j] != 32.toByte()) j++
            val k = String(b, i, j - i, Charsets.UTF_8); i = j + 1
            if (k == "#") { var e = i; while (e < b.size && b[e] != 10.toByte()) e++; gemeenten = String(b, i, e - i, Charsets.UTF_8).split("|"); i = e + 1; continue }
            val van = aantal; var h = 0; var y = 0; var x = 0; var g = 0; var eind = false
            while (i < b.size && !eind) {
                v.fill(0); v[3] = -1; var a = 0
                while (true) {
                    var w = 0; var minus = false; if (i < b.size && b[i] == 45.toByte()) { minus = true; i++ }
                    while (i < b.size && b[i] in 48..57) { w = w * 10 + b[i] - 48; i++ }
                    if (a < 4) v[a] = if (minus) -w else w; a++
                    val t = if (i < b.size) b[i].toInt() else 10; i++
                    if (t != 44) { eind = t == 10; break }
                }
                h += v[0]; y += v[1]; x += v[2]; if (v[3] >= 0) g = v[3]
                la[aantal] = y; lo[aantal] = x; hm[aantal] = h.toShort(); weg[aantal] = wegen.size.toShort(); gem[aantal] = g.toShort(); aantal++
            }
            val d = k.split("|"); wegen += Weg(d[0], d.getOrElse(1) { "" }, d.getOrElse(2) { "" }, van, aantal)
        }
        // vakjes van ruwweg 550 bij 700 meter, elk met een ketting van palen
        val cel = IntArray(VAKKEN) { -1 }; val volg = IntArray(aantal)
        for (p in 0 until aantal) { val c = vak(la[p], lo[p]); volg[p] = cel[c]; cel[c] = p }
        boek = Boek(la.copyOf(aantal), lo.copyOf(aantal), hm.copyOf(aantal), weg.copyOf(aantal), gem.copyOf(aantal), wegen, gemeenten, cel, volg)
    }
    private const val VAKKEN = 1 shl 18
    private fun vak(la: Int, lo: Int) = ((la / 500 - 10_000) * 440 + (lo / 1000 - 300)).coerceIn(0, VAKKEN - 1)

    private fun punt(b: Boek, i: Int) = Punt(b.la[i] / 1e5, b.lo[i] / 1e5)
    private fun paal(b: Boek, i: Int): HectoPaal { val w = b.wegen[b.weg[i].toInt()]; val p = punt(b, i); return HectoPaal(w.naam, w.zijde, w.letter, b.gemeenten.getOrElse(b.gem[i].toInt()) { "" }, b.hm[i].toInt(), p.lat, p.lon, koers(b, i)) }
    private fun koers(b: Boek, i: Int): Double? { val w = b.wegen[b.weg[i].toInt()]; val x = maxOf(w.van, i - 1); val y = minOf(w.tot - 1, i + 1); val d = b.hm[y] - b.hm[x]; if (d <= 0 || d >= 8) return null
        val k = koersVan(punt(b, x), punt(b, y)); return if (w.zijde == "Li") (k + 180) % 360 else k }        // links rijd je tegen de nummers in

    /** De paal waar je bij staat of langs rijdt. Met je rijrichting kiezen we de goede kant van de vangrail. `weg`: liefst op deze weg. */
    fun bij(c: Punt, koers: Double?, straal: Double = 90.0, weg: String? = null): HectoPaal? {
        val b = boek ?: return null; if (c.lat !in 50.6..53.7 || c.lon !in 3.2..7.4) return null
        val y = (c.lat * 1e5).toInt(); val x = (c.lon * 1e5).toInt(); val n = (straal / 500).toInt() + 1; var beste = -1; var score = Double.MAX_VALUE
        for (dy in -n..n) for (dx in -n..n) { var i = b.cel[vak(y + dy * 500, x + dx * 1000)]
            while (i >= 0) {
                val p = punt(b, i); val d = meters(c.lat, c.lon, p.lat, p.lon)
                if (d <= straal && d < score) { val w = b.wegen[b.weg[i].toInt()]; var s = d + (if (w.letter.isEmpty()) 0 else 8) + (if (weg != null && w.naam != weg) 40 else 0)
                    if (koers != null) koers(b, i)?.let { r -> val h = hoek(koers, r); if ((if (w.zijde.isEmpty()) min(h, 180 - h) else h) > 50) s += 120 }
                    if (s < score) { score = s; beste = i } }
                i = b.volg[i]
            } }
        return if (beste < 0) null else paal(b, beste)
    }

    class Vraagje(val weg: String, val zijde: String?, val letter: String?, val hm: List<Int>)
    private val VORM = Regex("""^\s*([an])\s*-?(\d{1,3})\s*[,:]?\s+(?:(re|li|rechts|links)\s+)?(\d{1,4})(?:\s*[.,]\s*(\d))?\s*(re|li|rechts|links)?\s*([a-z])?\s*$""")
    /** "A2 173,5", "a2 li 173.5", "hectometerpaal A 2 173 komma 5" of "N344 12,3 b". */
    fun vraag(t: String): Vraagje? {
        var s = t.lowercase().replace(" komma ", ","); for (w in listOf("hectometerpaaltje", "hectometerpaal", "hectometer", "kilometer", "paal", "hmp", "km")) s = s.replace(w, " ")
        val m = VORM.matchEntire(s)?.groupValues ?: return null; val n = m[4].toInt(); val z = m[3].ifEmpty { m[6] }
        return Vraagje(m[1].uppercase() + m[2].toInt(), if (z.isEmpty()) null else if (z.startsWith("r")) "Re" else "Li", m[7].ifEmpty { null }, if (m[5].isEmpty()) listOf(n * 10, n) else listOf(n * 10 + m[5].toInt())) }
    /** Geeft elke rijbaan waar die paal staat. */
    fun zoek(t: String): List<HectoPaal> {
        val b = boek ?: return emptyList(); val v = vraag(t) ?: return emptyList(); val goed = b.wegen.filter { it.naam == v.weg && (v.zijde == null || it.zijde == v.zijde) && it.letter == (v.letter ?: "") }
        for (afwijking in 0..2) for (h in v.hm) {
            val u = goed.mapNotNull { w -> (w.van until w.tot).filter { abs(b.hm[it] - h) <= afwijking }.minByOrNull { abs(b.hm[it] - h) } }.map { paal(b, it) }
            if (u.isNotEmpty()) return u.sortedBy { it.zijde }
        }
        return emptyList()
    }
}
