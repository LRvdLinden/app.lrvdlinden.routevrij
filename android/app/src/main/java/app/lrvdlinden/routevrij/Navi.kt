package app.lrvdlinden.routevrij

import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.math.*

// Antwoord van de navigatieserver (website/beheer/api/_lib/navi.php) en de rekenregels, zonder scherm of Android. Zelfde regels als ios/App/Kern/Navi.swift.

data class NaviStrook(val p: List<String>, val g: Boolean, val k: String?)
data class NaviStap(val soort: String, val pijl: String, val kop: String, val sub: String, val zin: String, val weg: String, val bord: String?, val rotonde: Int, val stroken: List<NaviStrook>?, val i: Int, val m: Int, val s: Int)
data class NaviMelding(val id: String, val soort: String, val tekst: String, val lat: Double, val lon: Double, val op: Int, val lengte: Int, val vertraging: Int, val kmu: Int, val stroken: List<String>?, val limiet: Int?,
    /** Hoeveel gebruikers dit meldden, of het alleen van gebruikers komt, en waarop je kunt stemmen. */
    val n: Int = 0, val gebruiker: Boolean = false, val mid: String? = null, val koers: Int? = null)
/** Flitspaal, roodlicht, traject of flitser (snelheidscontrole die gebruikers meldden). Alleen in Nederland en alleen als je het aanzet. */
data class NaviFlits(val id: String, val soort: String, val op: Int = 0, val lengte: Int = 0, val limiet: Int = 0, val n: Int = 0, val lat: Double? = null, val lon: Double? = null, val koers: Int? = null, val lijn: String? = null, val mid: String? = null) {
    /** Op een flitser van gebruikers kun je stemmen; bij een route is het id ook het nummer om op te stemmen. */
    val stem: String? get() = mid ?: id.takeIf { soort == "flitser" }
}
data class NaviRoute(val m: Int, val s: Int, val lijn: String, val stappen: List<NaviStap>, val limiet: List<Pair<Int, Int>>, val wegen: List<String>, val landen: List<String>, val via: String, val verkeer: List<NaviMelding>, val vertraging: Int,
    val kenmerk: String = "", val tol: Boolean = false, val veer: Boolean = false, val snelweg: Boolean = false, val lichten: List<Int> = emptyList(), val flits: List<NaviFlits> = emptyList(), val borden: List<NaviBord> = emptyList()) {
    val totaal get() = s + vertraging
}
data class NaviAntwoord(val routes: List<NaviRoute>, val verkeerIn: List<String>)
/** Verse stand langs de rest van de route. Flits en lichten zijn null als de server ze niet meestuurt. */
data class NaviStand(val verkeer: List<NaviMelding>, val verkeerIn: List<String>, val flits: List<NaviFlits>?, val lichten: List<Int>?, val borden: List<NaviBord>? = null)
/** Vers is onwaar als de server zelf even geen verkeer van NDW heeft. */
data class Rondom(val inNl: Boolean, val verkeer: List<NaviMelding>, val flits: List<NaviFlits>, val vers: Boolean = true, val borden: List<NaviBord> = emptyList())
data class Garage(val id: String, val naam: String, val lat: Double, val lon: Double, val m: Int, val plekken: Int?, val vrij: Int?, val open: Boolean?)
data class LangsPlek(val naam: String, val lat: Double, val lon: Double, val op: Int, val m: Int)

private fun <T> JSONArray?.lijst(f: (JSONObject) -> T): List<T> = if (this == null) emptyList() else (0 until length()).map { f(getJSONObject(it)) }
private fun JSONArray?.teksten(): List<String> = if (this == null) emptyList() else (0 until length()).map { getString(it) }
private fun JSONObject.tekst(k: String) = if (isNull(k)) null else optString(k).ifEmpty { null }
fun leesMeldingen(a: JSONArray?, bij: Int = 0) = a.lijst { NaviMelding(it.getString("id"), it.getString("soort"), it.tekst("tekst") ?: NaviTekst.standaard(it.getString("soort")), it.optDouble("lat", 0.0), it.optDouble("lon", 0.0), it.optInt("op") + bij, it.optInt("lengte"), it.optInt("vertraging"), it.optInt("kmu"),
    it.optJSONArray("stroken")?.teksten(), it.optInt("limiet").takeIf { x -> x > 0 },
    it.optInt("n"), it.optBoolean("gebruiker"), it.tekst("mid"), if (it.isNull("koers")) null else it.optInt("koers")) }
private fun JSONArray?.getallen(bij: Int = 0): List<Int> = if (this == null) emptyList() else (0 until length()).map { optInt(it) + bij }
fun leesFlits(a: JSONArray?, bij: Int = 0) = a.lijst { NaviFlits(it.getString("id"), it.getString("soort"), it.optInt("op") + bij, it.optInt("lengte"), it.optInt("limiet"), it.optInt("n"), it.optDouble("lat").takeIf { x -> !x.isNaN() }, it.optDouble("lon").takeIf { x -> !x.isNaN() },
    if (it.isNull("koers")) null else it.optInt("koers"), it.tekst("lijn"), it.tekst("mid")) }
fun leesStand(j: String, bij: Int): NaviStand { val o = JSONObject(j); return NaviStand(leesMeldingen(o.optJSONArray("verkeer"), bij), o.optJSONArray("verkeerIn").teksten(), o.optJSONArray("flits")?.let { leesFlits(it, bij) }, o.optJSONArray("lichten")?.getallen(bij), o.optJSONArray("borden")?.let { leesBorden(it, bij) }) }
fun leesRond(j: String): Rondom { val o = JSONObject(j); return Rondom(o.optBoolean("inNl"), leesMeldingen(o.optJSONArray("verkeer")), leesFlits(o.optJSONArray("flits")), (o.optJSONArray("verkeerIn")?.length() ?: 0) != 0, leesBorden(o.optJSONArray("borden"))) }
fun leesGarages(j: String): List<Garage> = JSONObject(j).optJSONArray("garages").lijst { Garage(it.getString("id"), it.getString("naam"), it.getDouble("lat"), it.getDouble("lon"), it.optInt("m"), it.optInt("plekken").takeIf { x -> x > 0 }, if (it.isNull("vrij")) null else it.optInt("vrij"), if (it.isNull("open")) null else it.optBoolean("open")) }
fun leesLangs(j: String): List<LangsPlek> = JSONObject(j).optJSONArray("plekken").lijst { LangsPlek(it.getString("naam"), it.getDouble("lat"), it.getDouble("lon"), it.optInt("op"), it.optInt("m")) }
fun leesNavi(j: String): NaviAntwoord { val o = JSONObject(j)
    return NaviAntwoord(o.getJSONArray("routes").lijst { r -> NaviRoute(r.getInt("m"), r.getInt("s"), r.getString("lijn"),
        r.getJSONArray("stappen").lijst { s -> NaviStap(s.getString("soort"), s.getString("pijl"), s.getString("kop"), s.getString("sub"), s.getString("zin"), s.getString("weg"), s.tekst("bord"), s.optInt("rotonde"),
            s.optJSONArray("stroken")?.lijst { l -> NaviStrook(l.getJSONArray("p").teksten(), l.getBoolean("g"), l.tekst("k")) }, s.getInt("i"), s.getInt("m"), s.getInt("s")) },
        r.getJSONArray("limiet").let { a -> (0 until a.length()).map { a.getJSONArray(it).getInt(0) to a.getJSONArray(it).getInt(1) } }, r.getJSONArray("wegen").teksten(), r.getJSONArray("landen").teksten(), r.getString("via"), leesMeldingen(r.optJSONArray("verkeer")), r.optInt("vertraging"),
        r.optString("kenmerk"), r.optBoolean("tol"), r.optBoolean("veer"), r.optBoolean("snelweg"), r.optJSONArray("lichten").getallen(), leesFlits(r.optJSONArray("flits")), leesBorden(r.optJSONArray("borden"))) },
        o.optJSONArray("verkeerIn").teksten()) }

/** Polyline met vijf cijfers achter de komma. */
fun vercijfer(p: List<Punt>): String { val s = StringBuilder(); var a = 0; var b = 0
    for (c in p) { val x = Math.round(c.lat * 1e5).toInt(); val y = Math.round(c.lon * 1e5).toInt()
        for (d in intArrayOf(x - a, y - b)) { var v = if (d < 0) (d shl 1).inv() else d shl 1; while (v >= 32) { s.append(((32 or (v and 31)) + 63).toChar()); v = v shr 5 }; s.append((v + 63).toChar()) }
        a = x; b = y }
    return s.toString() }
fun koersVan(a: Punt, b: Punt): Double { val k = Math.toDegrees(atan2((b.lon - a.lon) * cos(Math.toRadians((a.lat + b.lat) / 2)), b.lat - a.lat)); return if (k < 0) k + 360 else k }
fun hoek(a: Double, b: Double): Double { val d = abs(a - b) % 360; return if (d > 180) 360 - d else d }
/** Een punt per 250 meter is genoeg om langs de route te zoeken, ook op een rit van 1500 km. */
fun uitgedund(p: List<Punt>): List<Punt> { if (p.size < 3) return p; val u = arrayListOf(p.first()); for (x in p) if (meters(u.last().lat, u.last().lon, x.lat, x.lon) > 250) u += x; if (u.last() != p.last()) u += p.last(); return u }

/** Een route met afstanden per punt: waar ben je, wat komt eraan. */
class Spoor(val punten: List<Punt>, stappen: List<Int> = emptyList()) {
    constructor(r: NaviRoute) : this(ontcijfer(r.lijn), r.stappen.map { it.i })
    val af = DoubleArray(punten.size).also { for (i in 1 until punten.size) it[i] = it[i - 1] + meters(punten[i - 1].lat, punten[i - 1].lon, punten[i].lat, punten[i].lon) }
    val lengte get() = af.lastOrNull() ?: 0.0
    val stapOp = stappen.map { af[it.coerceIn(0, max(0, af.size - 1))] }
    class Raak(val op: Double, val naast: Double, val punt: Punt, val koers: Double)

    /** Zoekt vlak voor en na de vorige plek, zodat een lus of parallelweg je niet laat verspringen. */
    fun raak(c: Punt, koers: Double?, vanaf: Double, venster: Double = 2000.0): Raak? {
        var beste: Raak? = null; val k = cos(Math.toRadians(c.lat)); var i = max(1, index(vanaf - 120))
        while (i < punten.size && af[i - 1] <= vanaf + venster) {
            val a = punten[i - 1]; val b = punten[i]; val dx = (b.lon - a.lon) * k; val dy = b.lat - a.lat; val l = dx * dx + dy * dy
            if (l > 0) {
                val t = (((c.lon - a.lon) * k * dx + (c.lat - a.lat) * dy) / l).coerceIn(0.0, 1.0); val p = Punt(a.lat + t * dy, a.lon + t * (b.lon - a.lon)); val r = koersVan(a, b)
                val s = meters(c.lat, c.lon, p.lat, p.lon) + (if (koers != null && hoek(koers, r) > 70) 60 else 0)
                if (s < (beste?.naast ?: Double.MAX_VALUE)) beste = Raak(af[i - 1] + t * (af[i] - af[i - 1]), s, p, r)
            }
            i++
        }
        return beste
    }
    /** Eerste punt op of na deze afstand. */
    fun index(m: Double): Int { var a = 0; var b = max(0, af.size - 1); while (a < b) { val k = (a + b) / 2; if (af[k] < m) a = k + 1 else b = k }; return a }
    fun plek(m: Double): Punt { if (punten.size < 2) return punten.firstOrNull() ?: Punt(0.0, 0.0)
        val i = max(1, index(m)); val d = af[i] - af[i - 1]; val t = if (d > 0) ((m - af[i - 1]) / d).coerceIn(0.0, 1.0) else 0.0; val a = punten[i - 1]; val b = punten[i]
        return Punt(a.lat + t * (b.lat - a.lat), a.lon + t * (b.lon - a.lon)) }
    fun stuk(van: Double, tot: Double): List<Punt> { if (tot <= van || punten.size < 2) return emptyList(); val i = index(van); val j = index(tot); return listOf(plek(van)) + (if (i < j) punten.subList(i, j) else emptyList()) + plek(tot) }
}

object NaviTekst {
    /** Op het scherm: 12 km, 1,2 km, 800 m, 40 m. */
    fun afstand(m: Double): String = when { m >= 9950 -> "${Math.round(m / 1000)} km"; m >= 950 -> String.format(Taal.locale, "%.1f km", m / 1000); m >= 250 -> "${Math.round(m / 50) * 50} m"; else -> "${max(0, Math.round(m / 10) * 10)} m" }
    /** Voor de stem: "2 kilometer", "800 meter". */
    fun gesproken(m: Double): String = when { m >= 1750 -> tr("%1 kilometer", Math.round(m / 1000)); m >= 1250 -> tr("anderhalve kilometer"); m >= 950 -> tr("1 kilometer"); m >= 250 -> tr("%1 meter", Math.round(m / 100) * 100); else -> tr("%1 meter", max(10, Math.round(m / 10) * 10)) }
    /** "Kies een van de twee rechter rijstroken", alleen als de goede stroken aaneengesloten aan een kant liggen. */
    fun stroken(l: List<NaviStrook>): String? {
        val g = l.map { it.g }; val n = g.count { it }; if (n == 0 || n == g.size) return null
        for ((rechts, reeks) in listOf(true to g.reversed(), false to g)) if (reeks.take(n).all { it }) return when (n) { 1 -> if (rechts) tr("Houd de rechterrijstrook aan") else tr("Houd de linkerrijstrook aan"); 2 -> if (rechts) tr("Kies een van de twee rechter rijstroken") else tr("Kies een van de twee linker rijstroken")
            3 -> if (rechts) tr("Kies een van de drie rechter rijstroken") else tr("Kies een van de drie linker rijstroken"); else -> if (rechts) tr("Kies een van de rechter rijstroken") else tr("Kies een van de linker rijstroken") }
        return if (n == 1) when (g.indexOf(true)) { 1 -> tr("Kies de tweede rijstrook van links"); 2 -> tr("Kies de derde rijstrook van links"); 3 -> tr("Kies de vierde rijstrook van links"); else -> tr("Kies de vijfde rijstrook van links") } else null
    }
    fun kruis(l: List<String>): String { val x = l.indices.filter { l[it] == "x" }
        return when { x.size == l.size -> tr("Alle rijstroken dicht"); x == listOf(l.size - 1) -> tr("Rechterrijstrook dicht"); x == listOf(0) -> tr("Linkerrijstrook dicht"); x.size == 1 -> tr("Rijstrook %1 dicht", x[0] + 1); else -> tr("%1 rijstroken dicht", x.size) } }
    fun melding(m: NaviMelding): String = if (m.soort == "kruis" && m.stroken != null) kruis(m.stroken) else if (m.soort == "file" && m.lengte > 0) tr("%1, %2 lang", m.tekst, afstand(m.lengte.toDouble())) else m.tekst
    /** Achter "Over 800 meter," bij aankomst en stops. */
    fun straks(s: NaviStap) = when (s.soort) { "aankomst" -> tr("ben je er"); "stop" -> tr("ben je bij je tussenstop"); else -> null }
    fun flits(soort: String) = when (soort) { "roodlicht" -> tr("Roodlichtcamera"); "traject" -> tr("Trajectcontrole"); "flitser" -> tr("Snelheidscontrole"); else -> tr("Flitspaal") }
    fun standaard(soort: String) = when (soort) { "file" -> tr("Langzaam verkeer"); "ongeval" -> tr("Ongeval"); "pech" -> tr("Stilstaande auto"); "obstakel" -> tr("Iets op de weg"); "werk" -> tr("Wegwerkzaamheden"); "dicht" -> tr("Weg afgesloten"); "brug" -> tr("Brug open"); "zicht" -> tr("Slecht zicht"); "glad" -> tr("Gladde weg")
        "hulpdienst" -> tr("Er nadert een ambulance. Maak rustig ruimte"); "flitspaal", "roodlicht", "traject", "flitser" -> flits(soort); "dier" -> tr("Dier op de weg"); "persoon" -> tr("Persoon op de weg"); "spookrijder" -> tr("Spookrijder"); "wegdek" -> tr("Slecht wegdek"); "verkeerscamera" -> tr("Verkeerscamera"); else -> tr("Melding") }
    /** Wanneer de stem iets zegt: hoe harder je rijdt, hoe eerder. */
    fun momenten(kmu: Double) = if (kmu >= 80) listOf(2000.0, 800.0, 250.0) else if (kmu >= 45) listOf(800.0, 300.0, 80.0) else listOf(250.0, 90.0, 25.0)
    fun duur(s: Int): String { val m = max(1, Math.round(s / 60.0).toInt()); return if (m < 60) tr("%1 min", m) else if (m % 60 == 0) tr("%1 uur", m / 60) else tr("%1 u %2 min", m / 60, m % 60) }
}
/** Midden in een zin zonder hoofdletter. In het Duits kan het een zelfstandig naamwoord zijn: dan blijft hij staan. */
fun String.klein() = if (Taal.code == "de") this else replaceFirstChar { it.lowercase() }

/** Gemiddelde snelheid over een traject: afgelegde meters gedeeld door de tijd sinds je erin reed. Blijft staan als de route tussendoor opnieuw wordt berekend. */
class TrajectMeting {
    var id: String? = null; private set
    private var meters = 0.0; private var van = 0L; private var nu = 0L
    fun bij(traject: String, d: Double, tijd: Long) { if (id != traject) { id = traject; meters = 0.0; van = tijd } else meters += d; nu = tijd }
    fun weg() { id = null; meters = 0.0 }
    /** Pas na honderd meter: daarvoor zegt het getal niets. */
    val gemiddeld: Double? get() = if (id == null || meters < 100 || nu - van < 2000) null else meters * 3600 / (nu - van)
}
/** Iets waar je net langs reed en dat andere gebruikers meldden. */
data class Vraag(val mid: String, val soort: String, val tekst: String)

/** Wat de stem zegt bij flitspalen en trajecten; op een route en bij Meerijden gelijk. */
fun flitsZin(x: NaviFlits, d: Double): String { val hier = d < 60; val op = NaviTekst.gesproken(d); val max = if (x.limiet > 0) " " + tr("De maximumsnelheid is %1.", x.limiet) else ""
    return (when (x.soort) { "traject" -> if (hier) tr("Let op. Hier begint een trajectcontrole.") else tr("Let op. Over %1 begint een trajectcontrole.", op); "flitser" -> if (hier) tr("Let op. Hier is een snelheidscontrole gemeld.") else tr("Let op. Over %1 is een snelheidscontrole gemeld.", op)
        "roodlicht" -> if (hier) tr("Let op. Hier een roodlichtcamera.") else tr("Let op. Over %1 een roodlichtcamera.", op); else -> if (hier) tr("Let op. Hier een flitspaal.") else tr("Let op. Over %1 een flitspaal.", op) }) + max }
fun letOpZin(x: NaviMelding, d: Double) = if (x.soort == "spookrijder") tr("Let op. Over ongeveer %1 is een spookrijder gemeld. Rijd rechts en haal niet in.", NaviTekst.gesproken(d)) else if (x.soort == "persoon") tr("Let op. Over %1 loopt iemand op de weg. Rijd rustig.", NaviTekst.gesproken(d))
    else if (x.soort == "hulpdienst") tr("Let op. Er nadert een ambulance. Maak rustig ruimte.") else tr("Let op. Over %1, %2.", NaviTekst.gesproken(d), NaviTekst.melding(x).klein())

/** Volgt één route: waar ben je, wat komt eraan, wat moet de stem zeggen. Zonder klok, scherm of netwerk, zodat een hele rit te testen is. */
class Voortgang(var route: NaviRoute, private val gezegd: MutableSet<String> = HashSet(), private val meting: TrajectMeting = TrajectMeting(), private val modus: String = "auto", private val keuzes: () -> NaviKeuzes = { STANDAARD }) {
    val spoor = Spoor(route)
    var op = 0.0; private set
    var stap = min(1, route.stappen.size - 1); private set
    var totStap = 0.0; private set
    var restMeters = spoor.lengte; private set
    var restSeconden = route.totaal; private set
    var limiet: Int? = null; private set
    var straks: NaviMelding? = null; private set
    var plek: Punt? = null; private set
    var koers = 0.0; private set
    var kmu = 0.0; private set
    var ernaast = 0; private set
    var er = false; private set
    /** Aanwijzingen en waarschuwingen apart: met "Alleen waarschuwingen" hoor je de eerste niet. */
    val zeggen = ArrayList<String>(); val waarschuwen = ArrayList<String>()
    /** Meldingen van gebruikers waar je net langs reed: "Is dit er nog?" */
    val voorbij = ArrayList<Vraag>()
    /** Eerstvolgende flitspaal, roodlicht, flitser of begin van een traject binnen 600 meter. */
    var flits: NaviFlits? = null; private set
    /** Het traject waar je nu in rijdt. */
    var traject: NaviFlits? = null; private set
    val gemiddeld: Double? get() = if (traject == null) null else meting.gemiddeld
    /** Het tekstbord dat eraan komt. */
    var bord: NaviBord? = null; private set
    private var vorigTot = Double.MAX_VALUE
    init { gezegd.removeAll { it.startsWith("s") }; reken() }

    val huidig get() = route.stappen.getOrNull(stap) ?: route.stappen.last()
    val daarna get() = route.stappen.getOrNull(stap + 1)
    val komend get() = route.verkeer.filter { it.soort != "verkeerscamera" && it.op + it.lengte > op && keuzes().toont(it) }
    /** De eerstvolgende twee verkeerslichten, voor op de kaart. */
    val lichten: List<Int> get() = if (!keuzes().lichten) emptyList() else route.lichten.filter { it > op - 5 }.take(2)
    private fun zin(s: NaviStap): String { val o = spoor.stapOp[stap]
        if (!keuzes().lichten || s.soort !in listOf("afslaan", "aanhouden", "keren") || route.lichten.none { abs(it - o) <= 40 }) return s.zin
        val w = s.zin.substringBefore(" "); return if (Taal.code == "nl" && w in listOf("Sla", "Houd", "Keer")) "$w bij de verkeerslichten${s.zin.drop(w.length)}" else if (Taal.code == "nl") s.zin else tr("Bij de verkeerslichten: %1", s.zin.klein()) }

    /** Nieuwe plek van de gps. Snelheid in m/s, koers alleen als je rijdt. Geeft terug hoeveel meter je op de route bent opgeschoten. */
    fun gps(lat: Double, lon: Double, snelheid: Double, richting: Double?, nauwkeurig: Double, spreek: Boolean, tijd: Long = System.currentTimeMillis()): Double {
        kmu = max(0.0, snelheid) * 3.6; val k = richting?.takeIf { snelheid > (if (modus == "lopen") .7 else if (modus == "fiets") 1.5 else 3.0) }
        val r = spoor.raak(Punt(lat, lon), k, op, if (op == 0.0) 5000.0 else 2000.0) ?: return 0.0; val oud = op
        if (r.naast <= (nauwkeurig * 1.3).coerceIn(40.0, 90.0)) { ernaast = 0; op = max(r.op, op - 60); plek = r.punt; koers = r.koers }
        else { plek = Punt(lat, lon); if (k != null) { koers = k; ernaast++ } }
        val d = (op - oud).takeIf { it in 0.0..3000.0 } ?: 0.0
        reken(); meet(d, tijd); if (spreek) { langs(oud); spreek() }; return d
    }
    fun verkeer(l: List<NaviMelding>, vertraging: Int) { route = route.copy(verkeer = l, vertraging = vertraging); reken() }
    fun verkeer(n: NaviStand) { val t = traject
        // de server kijkt vanaf waar je bent: een traject waar je al in rijdt mag daardoor niet verdwijnen
        val f = n.flits?.let { l -> if (t != null && l.none { it.id == t.id }) listOf(t) + l else l }
        route = route.copy(verkeer = n.verkeer, vertraging = n.verkeer.sumOf { it.vertraging }, flits = f ?: route.flits, lichten = n.lichten ?: route.lichten, borden = n.borden ?: route.borden); reken() }
    private fun meet(d: Double, tijd: Long) { val t = traject; if (t != null) meting.bij(t.id, d, tijd) else if (op > 0) meting.weg() }
    /** Wat van gebruikers komt en nu achter je ligt. */
    private fun langs(oud: Double) { val k = keuzes(); if (!k.bevestig) return
        fun net(eind: Int) = oud < eind + 60 && op >= eind + 60
        for (x in route.verkeer) if (x.mid != null && k.toont(x) && net(x.op + x.lengte) && gezegd.add("b${x.mid}")) voorbij += Vraag(x.mid, x.soort, NaviTekst.melding(x.copy(lengte = 0)))
        for (x in flitsen()) if (x.stem != null && net(x.op) && gezegd.add("b${x.stem}")) voorbij += Vraag(x.stem!!, x.soort, NaviTekst.flits(x.soort)) }
    private fun flitsen() = keuzes().let { k -> if (!k.flits || modus != "auto") emptyList() else if (k.anderen) route.flits else route.flits.filter { it.stem == null } }

    private fun reken() {
        val oud = stap; while (stap < route.stappen.size - 1 && spoor.stapOp[stap] < op + 8) stap++
        if (stap != oud) vorigTot = Double.MAX_VALUE
        totStap = max(0.0, spoor.stapOp[stap] - op); restMeters = max(0.0, spoor.lengte - op)
        val hier = route.stappen[max(0, stap - 1)]; val deel = if (hier.m > 0) min(1.0, totStap / hier.m) else 0.0
        val files = route.verkeer.sumOf { if (it.vertraging > 0 && it.lengte > 0) it.vertraging * ((it.op + it.lengte - op) / it.lengte).coerceIn(0.0, 1.0) else 0.0 }
        restSeconden = (hier.s * deel + route.stappen.drop(stap).sumOf { it.s } + files).toInt()
        val i = max(0, spoor.index(op) - 1); val l = route.limiet.lastOrNull { it.first <= i }?.second ?: 0
        // een matrixbord van de laatste 1500 meter gaat voor het vaste bord
        limiet = if (modus != "auto") null else route.verkeer.lastOrNull { it.limiet != null && it.op <= op && op - it.op < 1500 }?.limiet ?: l.takeIf { it > 0 }
        bord = if (modus == "auto") route.bord(op, keuzes()) else null
        straks = komend.firstOrNull { it.soort != "snelheid" && it.op - op < 5000 }
        val f = flitsen(); traject = f.firstOrNull { it.soort == "traject" && op >= it.op && op < it.op + it.lengte }; flits = f.filter { x -> x.op > op && x.op - op <= 600 && !(x.soort == "traject" && f.any { it.soort == "traject" && it.id != x.id && it.op < x.op && x.op - it.op - it.lengte < 100 }) }.minByOrNull { it.op }       // trajecten die op elkaar aansluiten melden we één keer
        er = if (modus == "lopen") restMeters < 20 else if (modus == "fiets") restMeters < 25 else restMeters < 35 || stap == route.stappen.size - 1 && restMeters < 60 && kmu < 12
    }
    private fun spreek() {
        val s = huidig; val mom = if (modus == "lopen") listOf(100.0, 15.0) else NaviTekst.momenten(kmu)
        for ((n, m) in mom.withIndex()) if (vorigTot > m && totStap <= m) {
            if (!gezegd.add("s$stap.$n")) continue
            if (n == mom.size - 1) { if (s.soort !in PUNTEN) zeggen += zin(s) + "."; break }      // bij aankomst en stops spreekt de app pas als je er echt bent
            if (totStap > mom[n + 1] * (if (vorigTot == Double.MAX_VALUE) 1.9 else 1.15)) zeggen += tr("Over %1, %2.", NaviTekst.gesproken(totStap), NaviTekst.straks(s) ?: zin(s).klein()) + (if (n == 1) s.stroken?.let(NaviTekst::stroken)?.let { " $it." }.orEmpty() else "")
            break
        }
        vorigTot = totStap
        // een spookrijder gaat voor alles en komt je tegemoet: ver van tevoren waarschuwen
        val spook = komend.firstOrNull { it.soort == "spookrijder" && it.op - op < 5000 }?.takeIf { gezegd.add("v" + it.id) }
        if (spook != null) waarschuwen += letOpZin(spook, max(10.0, spook.op - op)) else for (x in komend) if (x.soort in LET_OP) {
            val d = x.op - op; if (d > max(600.0, kmu * 15)) break
            if (d <= 100 || !gezegd.add("v" + x.id)) continue
            waarschuwen += letOpZin(x, d); break
        }
        flits?.let { if (gezegd.add("f" + it.id)) waarschuwen += flitsZin(it, it.op - op) }
        // een waarschuwing op een bord zeggen we één keer, op tijd om nog te kunnen kiezen
        bord?.let { b -> val d = b.op - op; if (keuzes().bordStem && d > 150 && d < max(900.0, kmu * 15)) bordZin(b, d)?.let { if (gezegd.add("b" + b.id + b.zin)) waarschuwen += it } }
    }
    companion object { val LET_OP = setOf("file", "ongeval", "pech", "obstakel", "kruis", "dicht", "brug", "zicht", "glad", "dier", "persoon", "wegdek", "hulpdienst"); private val STANDAARD = NaviKeuzes(); private val PUNTEN = setOf("aankomst", "stop") }
}

data class Punt(val lat: Double, val lon: Double)
/** Een gekozen plek; `id` zegt waar hij vandaan komt: adres, langs, garage, auto, thuis of werk. */
data class Plek(val id: String, val naam: String, val lat: Double, val lon: Double)
fun meters(a: Double, b: Double, c: Double, d: Double): Double {
    val x = Math.toRadians(d - b) * cos(Math.toRadians((a + c) / 2)); val y = Math.toRadians(c - a)
    return 6371000 * Math.sqrt(x * x + y * y)
}
fun ontcijfer(s: String): List<Punt> {
    val u = ArrayList<Punt>(); var la = 0; var lo = 0; var i = 0
    fun volgende(): Int { var r = 0; var sh = 0; while (i < s.length) { val c = s[i++].code - 63; r = r or ((c and 31) shl sh); sh += 5; if (c < 32) break }; return if (r and 1 == 1) (r shr 1).inv() else r shr 1 }
    while (i < s.length) { la += volgende(); lo += volgende(); u += Punt(la / 1e5, lo / 1e5) }
    return u
}
