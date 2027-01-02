package app.lrvdlinden.routevrij

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import org.json.JSONArray

data class Adres(val naam: String, val lat: Double, val lon: Double)
data class Versie(val naam: String, val code: Int)

/** De server antwoordt, maar met een fout; tekst is de uitleg die hij meestuurt. */
class ServerFout(val code: Int, val tekst: String?) : IOException("HTTP $code")

object Net {
    const val SITE = "https://routevrij.lrvdlinden.app"
    /** Dezelfde server als Laadvrij. Een route sturen we zonder toestelcode; de server bewaart hem niet. */
    private const val API = "https://laadvrij.lrvdlinden.app/beheer/api"

    private fun vraag(url: String, body: String? = null, wacht: Int = 15_000): String {
        val c = URL(url).openConnection() as HttpURLConnection
        try {
            c.connectTimeout = 10_000; c.readTimeout = wacht
            c.setRequestProperty("User-Agent", "Routevrij/${BuildConfig.VERSION_NAME} (Android)")
            if (body != null) {
                c.requestMethod = "POST"; c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json")
                c.outputStream.use { it.write(body.toByteArray()) }
            }
            if (c.responseCode !in 200..299) throw ServerFout(c.responseCode, runCatching { JSONObject(c.errorStream.bufferedReader().use { it.readText() }).getString("error") }.getOrNull()?.takeIf { Taal.code == "nl" })   // de server legt fouten alleen in het Nederlands uit
            return c.inputStream.bufferedReader().use { it.readText() }
        } finally { c.disconnect() }
    }





    suspend fun zoek(q: String): List<Adres> = withContext(Dispatchers.IO) {
        val docs = JSONObject(vraag("https://api.pdok.nl/bzk/locatieserver/search/v3_1/free?rows=8&fl=weergavenaam,centroide_ll&fq=type:(adres%20OR%20weg%20OR%20woonplaats%20OR%20postcode)&q=" + URLEncoder.encode(q, "UTF-8")))
            .getJSONObject("response").getJSONArray("docs")
        (0 until docs.length()).mapNotNull { i ->
            val d = docs.getJSONObject(i)
            val m = Regex("""POINT\(([\d.]+) ([\d.]+)\)""").find(d.optString("centroide_ll")) ?: return@mapNotNull null
            Adres(d.optString("weergavenaam"), m.groupValues[2].toDouble(), m.groupValues[1].toDouble())
        }
    }

    /** Adressen en plaatsen buiten Nederland (OpenStreetMap, via onze eigen server): de zoekdienst ziet jouw toestel niet. */
    suspend fun wereld(q: String, bij: Punt?): List<Treffer> = withContext(Dispatchers.IO) { leesWereld(vraag("$API/zoek", JSONObject().put("q", q.take(200)).put("taal", Taal.code).apply { if (bij != null) put("lat", Math.round(bij.lat * 10) / 10.0).put("lon", Math.round(bij.lon * 10) / 10.0) }.toString())) }
    fun leesWereld(j: String): List<Treffer> { val l = JSONObject(j).getJSONArray("plekken"); return (0 until l.length()).map(l::getJSONObject).map { Treffer(it.optString("straat"), it.optString("nummer"), it.optString("plaats"), it.getString("naam"), it.getDouble("lat"), it.getDouble("lon"), it.optString("land")) } }

    /** Zoekt straten (weg) of adressen bij PDOK. Filters gaan als losse voorwaarden mee; aanhalingstekens in een naam horen daar niet in. */
    suspend fun pdok(q: String, type: String, vararg filters: String): List<Treffer> = withContext(Dispatchers.IO) {
        val u = StringBuilder("https://api.pdok.nl/bzk/locatieserver/search/v3_1/free?rows=50&fl=weergavenaam,straatnaam,huis_nlt,woonplaatsnaam,centroide_ll"); (listOf("type:$type") + filters).forEach { u.append("&fq=").append(URLEncoder.encode(it, "UTF-8")) }
        leesTreffers(vraag(u.append("&q=").append(URLEncoder.encode(q, "UTF-8")).toString()))
    }
    fun leesTreffers(j: String): List<Treffer> { val l = JSONObject(j).getJSONObject("response").getJSONArray("docs")
        return (0 until l.length()).map(l::getJSONObject).mapNotNull { d -> val m = Regex("""POINT\(([\d.]+) ([\d.]+)\)""").find(d.optString("centroide_ll")) ?: return@mapNotNull null; Treffer(d.optString("straatnaam"), d.optString("huis_nlt"), d.optString("woonplaatsnaam"), d.optString("weergavenaam"), m.groupValues[2].toDouble(), m.groupValues[1].toDouble()) } }

    private fun plek(p: Punt) = JSONArray(listOf(p.lat, p.lon))
    /** Vraag aan de navigatieserver, versie 3: met taal, zonder toestelcode. */
    fun naviVraag(van: Punt, naar: Punt, koers: Int?, via: List<Via>, modus: String, k: NaviKeuzes, ook: Set<String>): JSONObject = JSONObject().put("v", 3).put("soorten", 2).put("taal", Taal.code).put("van", plek(van)).put("naar", plek(naar)).apply { if (koers != null) put("koers", koers) }
        .put("via", JSONArray(via.take(MAX_STOPS).map { x -> JSONObject().put("p", plek(Punt(x.lat, x.lon))).put("soort", "stop") }))      // de naam van een stop blijft op het toestel
        .put("vermijd", JSONArray((k.vermijd + ook).distinct())).put("modus", modus).put("rustig", k.rustig).put("flits", k.flits && modus == "auto").put("borden", k.borden != "uit" && modus == "auto")
    suspend fun navi(van: Punt, naar: Punt, koers: Int?, via: List<Via>, modus: String, k: NaviKeuzes, ook: Set<String>): NaviAntwoord = withContext(Dispatchers.IO) {
        leesNavi(vraag("$API/navi", naviVraag(van, naar, koers, via, modus, k, ook).toString(), 40_000)).also { if (it.routes.isEmpty()) throw IOException("leeg") }
    }
    suspend fun naviVerkeer(lijn: List<Punt>, wegen: List<String>, landen: List<String>, bij: Int, flits: Boolean, borden: Boolean): NaviStand = withContext(Dispatchers.IO) {
        leesStand(vraag("$API/navi/verkeer", JSONObject().put("v", 3).put("soorten", 2).put("taal", Taal.code).put("lijn", vercijfer(lijn)).put("wegen", JSONArray(wegen)).put("landen", JSONArray(landen)).put("flits", flits).put("borden", borden).toString(), 30_000), bij)
    }
    suspend fun rond(p: Punt, koers: Int?, flits: Boolean, borden: Boolean): Rondom = withContext(Dispatchers.IO) { leesRond(vraag("$API/navi/rond", JSONObject().put("v", 3).put("soorten", 2).put("taal", Taal.code).put("lat", p.lat).put("lon", p.lon).put("straal", 15_000).put("flits", flits).put("borden", borden).apply { if (koers != null) put("koers", koers) }.toString(), 20_000)) }
    /** Geeft het nummer van de melding terug. Alleen soort, plek en richting gaan mee. */
    suspend fun melding(soort: String, p: Punt, koers: Int?, install: String, waarde: Int? = null): String = withContext(Dispatchers.IO) { JSONObject(vraag("$API/navi/melding", JSONObject().put("v", 3).put("soort", soort).put("lat", p.lat).put("lon", p.lon).put("install", install).apply { if (koers != null) put("koers", koers); if (waarde != null) put("waarde", waarde) }.toString())).optString("mid") }
    suspend fun stem(mid: String, ja: Boolean, install: String) { withContext(Dispatchers.IO) { vraag("$API/navi/melding/stem", JSONObject().put("mid", mid).put("ja", ja).put("install", install).toString()) } }
    suspend fun garages(p: Punt): List<Garage> = withContext(Dispatchers.IO) { leesGarages(vraag("$API/parkeren", JSONObject().put("lat", p.lat).put("lon", p.lon).put("straal", 1500).toString())) }
    suspend fun langs(lijn: List<Punt>, soort: String): List<LangsPlek> = withContext(Dispatchers.IO) { leesLangs(vraag("$API/navi/langs", JSONObject().put("v", 3).put("taal", Taal.code).put("lijn", vercijfer(lijn)).put("soort", soort).toString(), 30_000)) }

    suspend fun laatste(): Versie? = withContext(Dispatchers.IO) {
        runCatching { JSONObject(vraag("$SITE/download/android.json")).let { Versie(it.optString("versionName"), it.optInt("versionCode")) } }.getOrNull()
    }

}
