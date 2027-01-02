package app.lrvdlinden.routevrij

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/** Alles van Instellingen > Navigatie. */
data class NaviKeuzes(
    val icoon: String = "pijl", val snelweg: Boolean = false, val tol: Boolean = false, val veer: Boolean = false, val rustig: Boolean = false, val omrijden: Boolean = true,
    val noord: Boolean = false, val kaart: String = "3d", val stil: Boolean = false, val volume: Int = 1, val alleenLetOp: Boolean = false,
    val files: Boolean = true, val ongevallen: Boolean = true, val werk: Boolean = true, val bruggen: Boolean = true, val lichten: Boolean = true, val teHard: Boolean = false,
    val flits: Boolean = false, val anderen: Boolean = true, val bevestig: Boolean = true,
    /** Tekstborden (belangrijk, alles of uit) en hectometerpalen, alleen in Nederland. */
    val borden: String = "belangrijk", val bordStem: Boolean = true, val palen: Boolean = true,
    /** Zie KaartSoort. 'foto': de uitleg bij het satellietbeeld is gelezen. */ val begin: String = "normaal", val foto: Boolean = false) {
    val drieD get() = kaart != KaartSoort.NORMAAL
    /** Een dichte weg, een rood kruis en een ambulance laten we altijd zien. */
    fun toont(m: NaviMelding) = (anderen || !m.gebruiker) && when (m.soort) { "file" -> files; "ongeval", "pech", "obstakel", "zicht", "glad", "dier", "persoon", "wegdek" -> ongevallen; "werk" -> werk; "brug" -> bruggen; else -> true }
    /** Wat de server mag vermijden; de volgorde ligt vast, zodat dezelfde vraag ook uit de tussenopslag kan komen. */
    val vermijd get() = listOfNotNull("snelweg".takeIf { snelweg }, "tol".takeIf { tol }, "veer".takeIf { veer })
    fun json() = JSONObject().put("icoon", icoon).put("snelweg", snelweg).put("tol", tol).put("veer", veer).put("rustig", rustig).put("omrijden", omrijden).put("noord", noord).put("kaart", kaart).put("begin", begin).put("foto", foto).put("stil", stil).put("volume", volume).put("alleenLetOp", alleenLetOp)
        .put("files", files).put("ongevallen", ongevallen).put("werk", werk).put("bruggen", bruggen).put("lichten", lichten).put("teHard", teHard).put("flits", flits).put("anderen", anderen).put("bevestig", bevestig).put("borden", borden).put("bordStem", bordStem).put("palen", palen)
    companion object {
        val ICONEN get() = listOf("pijl" to tr("Pijl"), "auto" to tr("Auto"), "stip" to tr("Stip"))
        fun lees(o: JSONObject, s: NaviKeuzes = NaviKeuzes()) = NaviKeuzes(o.optString("icoon").takeIf { i -> ICONEN.any { it.first == i } } ?: s.icoon, o.optBoolean("snelweg", s.snelweg), o.optBoolean("tol", s.tol), o.optBoolean("veer", s.veer), o.optBoolean("rustig", s.rustig), o.optBoolean("omrijden", s.omrijden),
            o.optBoolean("noord", s.noord), o.optString("kaart").takeIf { it in KaartSoort.ALLE } ?: if (o.has("drieD")) (if (o.optBoolean("drieD")) "3d" else "normaal") else s.kaart, o.optBoolean("stil", s.stil), o.optInt("volume", s.volume).coerceIn(0, 2), o.optBoolean("alleenLetOp", s.alleenLetOp), o.optBoolean("files", s.files), o.optBoolean("ongevallen", s.ongevallen), o.optBoolean("werk", s.werk), o.optBoolean("bruggen", s.bruggen),
            o.optBoolean("lichten", s.lichten), o.optBoolean("teHard", s.teHard), o.optBoolean("flits", s.flits), o.optBoolean("anderen", s.anderen), o.optBoolean("bevestig", s.bevestig), o.optString("borden").takeIf { it in BORDKEUZES } ?: s.borden, o.optBoolean("bordStem", s.bordStem), o.optBoolean("palen", s.palen), o.optString("begin").takeIf { it in KaartSoort.ALLE } ?: s.begin, o.optBoolean("foto", s.foto))
    }
}

/** Een tussenstop. */
data class Via(val naam: String, val lat: Double, val lon: Double)
fun Plek.via() = Via(naam, lat, lon)

const val MAX_STOPS = 9
object Stops {
    /** Waar elke stop op de route ligt, in meters; elke stop ligt na de vorige. */
    fun opRoute(s: Spoor, l: List<Via>): List<Double> { var van = 0.0; return l.map { v -> (s.raak(Punt(v.lat, v.lon), null, van, Double.MAX_VALUE)?.op ?: van).also { van = it } } }
    /** Op de plek met de kleinste omweg, hemelsbreed. */
    fun voegIn(l: List<Via>, n: Via, van: Punt, naar: Punt): List<Via> {
        val p = listOf(van) + l.map { Punt(it.lat, it.lon) } + naar; val q = Punt(n.lat, n.lon); fun d(a: Punt, b: Punt) = meters(a.lat, a.lon, b.lat, b.lon)
        val i = (0 until p.size - 1).minBy { d(p[it], q) + d(q, p[it + 1]) - d(p[it], p[it + 1]) }; return l.take(i) + n + l.drop(i) }
    /** Ligt de stop aan de route, dan op volgorde van de weg; anders waar hij de minste omweg geeft. */
    fun plaats(l: List<Via>, n: Via, s: Spoor?, op: Double, van: Punt, naar: Punt): List<Via> { val r = s?.raak(Punt(n.lat, n.lon), null, op, Double.MAX_VALUE)
        return if (r != null && r.naast < 3000) opRoute(s, l).indexOfFirst { it > r.op }.let { i -> if (i < 0) l + n else l.take(i) + n + l.drop(i) } else voegIn(l, n, van, naar) }
    fun schuif(l: List<Via>, van: Int, naar: Int): List<Via> = if (van !in l.indices || naar !in l.indices) l else l.toMutableList().apply { add(naar, removeAt(van)) }
}

/** Wanneer je weg wilt of er wilt zijn. Het vertrek bij "Aankomst om" is een schatting met de reistijd van nu. */
data class Vertrek(val aankomst: Boolean, val om: Long) {
    fun vertrek(reis: Int) = if (aankomst) om - reis * 1000L else om
    fun er(reis: Int) = if (aankomst) om else om + reis * 1000L
    companion object {
        const val VOORAF = 10 * 60_000L
        /** De eerstvolgende keer dat het zo laat is. */
        fun straks(minuut: Int, nu: java.time.ZonedDateTime = java.time.ZonedDateTime.now()): Long { val t = nu.toLocalDate().atTime(minuut / 60, minuut % 60).atZone(nu.zone); return (if (t.isAfter(nu)) t else nu.toLocalDate().plusDays(1).atTime(minuut / 60, minuut % 60).atZone(nu.zone)).toInstant().toEpochMilli() }
    }
}

data class Opgeslagen(val id: String, val naam: String, val doel: Plek, val tussen: List<Via>, val modus: String)
/** Een rit die nog liep toen de app werd afgesloten. */
data class BewaardeRit(val doel: Plek, val via: List<Via>, val modus: String, val begonnen: Long, val gereden: Double, val at: Long) { fun geldig(nu: Long) = nu - at in 0..6 * 3600_000L }
data class Parkeerplek(val lat: Double, val lon: Double, val at: Long)
data class Gepland(val doel: Plek, val tussen: List<Via>, val modus: String, val vertrek: Long, val er: Long)

private fun Plek.json() = JSONObject().put("id", id).put("naam", naam).put("lat", lat).put("lon", lon)
private fun leesPlek(o: JSONObject) = Plek(o.getString("id"), o.getString("naam"), o.getDouble("lat"), o.getDouble("lon"))
private fun Via.json(): JSONObject = JSONObject().put("naam", naam).put("lat", lat).put("lon", lon)
private fun leesVia(o: JSONObject) = Via(o.getString("naam"), o.getDouble("lat"), o.getDouble("lon"))
private fun <T> JSONArray.elk(f: (JSONObject) -> T) = (0 until length()).map { f(getJSONObject(it)) }
fun BewaardeRit.json(): String = JSONObject().put("doel", doel.json()).put("via", JSONArray(via.map { it.json() })).put("modus", modus).put("begonnen", begonnen).put("gereden", gereden).put("at", at).toString()
fun leesRit(j: String?): BewaardeRit? = runCatching { val o = JSONObject(j!!); BewaardeRit(leesPlek(o.getJSONObject("doel")), o.getJSONArray("via").elk(::leesVia), o.getString("modus"), o.getLong("begonnen"), o.getDouble("gereden"), o.getLong("at")) }.getOrNull()

/** Thuis, werk, ritten en parkeerplek. Eigen bestand, dat niet meegaat in de reservekopie van Android: dit blijft op het toestel. */
class NaviOpslag(c: Context) {
    private val p = c.getSharedPreferences("navi", Context.MODE_PRIVATE)
    var keuzes by mutableStateOf(p.getString("keuzes", null)?.let { j -> runCatching { NaviKeuzes.lees(JSONObject(j)) }.getOrNull() } ?: NaviKeuzes()); private set
    var thuis by mutableStateOf(plek("thuis")); private set
    var werk by mutableStateOf(plek("werk")); private set
    /** Wat de gebruiker bij Thuis en Werk invulde, om het later te kunnen wijzigen. */
    var thuisAdres by mutableStateOf(adres("thuis")); private set
    var werkAdres by mutableStateOf(adres("werk")); private set
    var favorieten by mutableStateOf(plekken("favorieten")); private set
    var recent by mutableStateOf(plekken("recent")); private set
    var routes by mutableStateOf(lijst("routes") { Opgeslagen(it.getString("id"), it.getString("naam"), leesPlek(it.getJSONObject("doel")), it.getJSONArray("tussen").elk(::leesVia), it.getString("modus")) }); private set
    var auto by mutableStateOf(runCatching { JSONObject(p.getString("auto", null)!!).let { Parkeerplek(it.getDouble("lat"), it.getDouble("lon"), it.getLong("at")) } }.getOrNull()); private set
    var gepland by mutableStateOf(runCatching { JSONObject(p.getString("gepland", null)!!).let { Gepland(leesPlek(it.getJSONObject("doel")), it.getJSONArray("tussen").elk(::leesVia), it.getString("modus"), it.getLong("vertrek"), it.getLong("er")) } }.getOrNull()); private set
    /** Willekeurig nummer dat alleen meegaat als je zelf iets meldt of bevestigt, nooit bij een route. Zo telt één toestel niet dubbel. */
    val nummer: String get() { val dag = (System.currentTimeMillis() / 86_400_000).toString()      // elke dag een nieuw, zodat meldingen van verschillende dagen niet te koppelen zijn
        return p.getString("nummer", null)?.takeIf { p.getString("nummerDag", null) == dag } ?: UUID.randomUUID().toString().also { bewaar("nummer", it); bewaar("nummerDag", dag) } }
    val rit: BewaardeRit? get() = leesRit(p.getString("rit", null))

    fun zet(k: NaviKeuzes) { keuzes = k; bewaar("keuzes", k.json().toString()) }
    fun zetThuis(x: Plek?, a: EigenAdres? = null) { thuis = x; thuisAdres = a; bewaar("thuis", x?.json()?.toString()); bewaar("thuis.adres", a?.json()?.toString()) }
    fun zetWerk(x: Plek?, a: EigenAdres? = null) { werk = x; werkAdres = a; bewaar("werk", x?.json()?.toString()); bewaar("werk.adres", a?.json()?.toString()) }
    fun favoriet(x: Plek) { favorieten = if (favorieten.any { gelijk(it, x) }) favorieten.filterNot { gelijk(it, x) } else (favorieten + x).take(20); bewaar("favorieten", JSONArray(favorieten.map { it.json() }).toString()) }
    fun isFavoriet(x: Plek) = favorieten.any { gelijk(it, x) }
    fun bezocht(x: Plek) { recent = (listOf(x) + recent.filterNot { gelijk(it, x) }).take(10); bewaar("recent", JSONArray(recent.map { it.json() }).toString()) }
    fun wisRecent() { recent = emptyList(); bewaar("recent", null) }
    fun bewaarRoute(naam: String, doel: Plek, tussen: List<Via>, modus: String) { routes = (routes + Opgeslagen(UUID.randomUUID().toString(), naam.trim().take(60).ifEmpty { doel.naam }, doel, tussen, modus)).takeLast(30); zetRoutes() }
    fun hernoemRoute(id: String, naam: String) { routes = routes.map { if (it.id == id && naam.isNotBlank()) it.copy(naam = naam.trim().take(60)) else it }; zetRoutes() }
    fun wisRoute(id: String) { routes = routes.filter { it.id != id }; zetRoutes() }
    private fun zetRoutes() = bewaar("routes", JSONArray(routes.map { r -> JSONObject().put("id", r.id).put("naam", r.naam).put("doel", r.doel.json()).put("tussen", JSONArray(r.tussen.map { it.json() })).put("modus", r.modus) }).toString())
    fun parkeer(x: Parkeerplek?) { auto = x; bewaar("auto", x?.let { JSONObject().put("lat", it.lat).put("lon", it.lon).put("at", it.at).toString() }) }
    fun plan(x: Gepland?) { gepland = x; bewaar("gepland", x?.let { JSONObject().put("doel", it.doel.json()).put("tussen", JSONArray(it.tussen.map { v -> v.json() })).put("modus", it.modus).put("vertrek", it.vertrek).put("er", it.er).toString() }) }
    fun wisAlles() { p.edit().clear().apply(); keuzes = NaviKeuzes(); thuis = null; werk = null; thuisAdres = null; werkAdres = null; favorieten = emptyList(); recent = emptyList(); routes = emptyList(); auto = null; gepland = null }
    fun bewaarRit(x: BewaardeRit?) = bewaar("rit", x?.json())

    private fun gelijk(a: Plek, b: Plek) = meters(a.lat, a.lon, b.lat, b.lon) < 30
    private fun bewaar(k: String, v: String?) = p.edit().putString(k, v).apply()
    private fun adres(k: String) = runCatching { EigenAdres.lees(JSONObject(p.getString("$k.adres", null)!!)) }.getOrNull()
    private fun plek(k: String) = runCatching { leesPlek(JSONObject(p.getString(k, null)!!)) }.getOrNull()
    private fun <T> lijst(k: String, f: (JSONObject) -> T): List<T> = runCatching { JSONArray(p.getString(k, null) ?: "[]").elk(f) }.getOrDefault(emptyList())
    private fun plekken(k: String) = lijst(k, ::leesPlek)
}
