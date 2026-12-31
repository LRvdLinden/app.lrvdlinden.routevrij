package app.lrvdlinden.routevrij

import android.content.Context
import android.location.Geocoder
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import java.text.Normalizer
import java.util.Locale

/** Zoals de gebruiker het invult. `tekst` is de regel op het scherm als de velden leeg bleven (gezocht in één keer, of de plek van nu). */
data class EigenAdres(val straat: String = "", val nummer: String = "", val plaats: String = "", val land: String = Taal.land, val tekst: String = "") {
    val compleet get() = straat.isNotBlank() && nummer.isNotBlank() && plaats.isNotBlank()
    val regel get() = if (compleet) "${straat.trim()} ${nummer.trim()}, ${plaats.trim()}" + (if (land == "NL") "" else ", ${landNaam(land)}") else tekst
    fun json() = JSONObject().put("straat", straat).put("nummer", nummer).put("plaats", plaats).put("land", land).put("tekst", tekst)
    companion object {
        fun lees(o: JSONObject) = EigenAdres(o.optString("straat"), o.optString("nummer"), o.optString("plaats"), o.optString("land", "NL"), o.optString("tekst"))
        /** "Marktplein 12A, 7311LG Apeldoorn" terug naar velden, zodat Wijzigen ze kan invullen. */
        fun ontleed(t: String): EigenAdres { val m = Regex("""^(.*\S)\s+(\d{1,5}\s?[A-Za-z]?(?:[-/ ]?\w{1,4})?),\s*(?:\d{4}\s?[A-Z]{2}\s+)?([^,\d]+)$""").find(t.trim()) ?: return EigenAdres(tekst = t); return EigenAdres(m.groupValues[1].trim(), m.groupValues[2].trim(), m.groupValues[3].trim(), "NL", t) }
    }
}
val LANDEN = listOf("NL", "BE", "DE", "LU", "FR", "AT", "CH", "GB", "IE", "DK", "NO", "SE", "FI", "PL", "CZ", "IT", "ES", "PT")
fun landNaam(code: String): String = Locale("", code).getDisplayCountry(Taal.locale)

data class Treffer(val straat: String, val nummer: String, val plaats: String, val naam: String, val lat: Double, val lon: Double, val land: String = "NL")
sealed interface AdresUitslag { data class Gevonden(val l: List<Treffer>) : AdresUitslag
    /** De straat klopt, het huisnummer niet; `bij` is de dichtstbijzijnde plek die we wel kennen. */
    data class GeenNummer(val bij: Treffer) : AdresUitslag; data object Niet : AdresUitslag; data object GeenVerbinding : AdresUitslag }

/** Losse velden naar een plek op de kaart. In Nederland eerst de straat en dan het exacte huisnummer bij PDOK; daarbuiten OpenStreetMap via onze server. */
object AdresZoeker {
    private val PLAATS = mapOf("denhaag" to "sgravenhage", "denbosch" to "shertogenbosch")
    private val KORT = listOf(Regex("""\bburg\b\.?""") to "burgemeester", Regex("""\bprof\b\.?""") to "professor", Regex("""\bdr\b\.?""") to "doctor", Regex("""\bst\b\.?""") to "sint", Regex("""str\b\.?""") to "straat", Regex("""ln\b\.?""") to "laan", Regex("""pln\b\.?""") to "plein")
    private fun kaal(t: String) = Normalizer.normalize(t.lowercase(), Normalizer.Form.NFD).replace(Regex("""\p{M}+"""), "")
    fun norm(t: String) = kaal(t).filter { it.isLetterOrDigit() }
    fun nummer(t: String) = norm(t).trimStart('0')
    /** Het getal zonder toevoeging: 12 uit "12-A". */
    fun cijfers(t: String): Int? = Regex("""\d{1,5}""").matchAt(t.trim(), 0)?.value?.toInt()?.takeIf { it > 0 }
    private fun straat(t: String) = norm(KORT.fold(kaal(t)) { s, (r, n) -> r.replace(s, n) })
    fun zelfdeStraat(a: String, b: String): Boolean { val x = straat(a); val y = straat(b); return x == y || x.isNotEmpty() && verschil(x, y) <= (if (x.length >= 7) 2 else if (x.length >= 5) 1 else 0) }
    fun zelfdePlaats(a: String, b: String): Boolean { fun p(t: String) = norm(t).let { PLAATS[it] ?: it }
        val x = p(a); val y = p(b); return x == y || x.length >= 5 && verschil(x, y) <= 1 }
    private fun verschil(a: String, b: String): Int { var r = IntArray(b.length + 1) { it }; for (i in 1..a.length) { val n = IntArray(b.length + 1); n[0] = i; for (j in 1..b.length) n[j] = minOf(n[j - 1] + 1, r[j] + 1, r[j - 1] + if (a[i - 1] == b[j - 1]) 0 else 1); r = n }; return r[b.length] }

    /** Straten die bij de invoer horen; precies gelijk gaat voor bijna gelijk. */
    fun straten(a: EigenAdres, wegen: List<Treffer>): List<Treffer> { val l = wegen.filter { zelfdeStraat(a.straat, it.straat) && zelfdePlaats(a.plaats, it.plaats) }; return l.filter { straat(it.straat) == straat(a.straat) }.ifEmpty { l }.distinctBy { it.straat to it.plaats }.take(3) }
    /** Kiest uit de adressen van die straten. Zonder toevoeging maar met alleen 12A en 12B in de straat mag de gebruiker kiezen. */
    fun koppel(a: EigenAdres, straten: List<Treffer>, adressen: List<Treffer>): AdresUitslag {
        if (straten.isEmpty()) return AdresUitslag.Niet; val n = nummer(a.nummer); val c = cijfers(a.nummer); val hier = adressen.filter { x -> straten.any { it.straat == x.straat && it.plaats == x.plaats } }
        val gelijk = hier.filter { nummer(it.nummer) == n }.distinctBy { it.naam }; if (gelijk.isNotEmpty()) return AdresUitslag.Gevonden(gelijk)
        val zelfde = hier.filter { c != null && cijfers(it.nummer) == c }.distinctBy { it.naam }.sortedBy { it.nummer }
        return if (zelfde.isNotEmpty() && n == "$c") AdresUitslag.Gevonden(zelfde.take(8)) else AdresUitslag.GeenNummer(zelfde.firstOrNull() ?: straten.first()) }
    /** Buiten Nederland controleert de gebruiker de plaats op het kaartje: namen verschillen per taal. */
    fun koppelBuitenland(a: EigenAdres, l: List<Treffer>): AdresUitslag { val s = l.filter { it.straat.isNotEmpty() }; val goed = s.filter { nummer(it.nummer) == nummer(a.nummer) }.distinctBy { it.naam }; val straat = goed.filter { zelfdeStraat(a.straat, it.straat) }
        return if (goed.isNotEmpty()) AdresUitslag.Gevonden(straat.ifEmpty { goed }.take(5)) else s.firstOrNull { zelfdeStraat(a.straat, it.straat) }?.let { AdresUitslag.GeenNummer(it) } ?: AdresUitslag.Niet }

    suspend fun zoek(a: EigenAdres): AdresUitslag = try {
        if (a.land == "NL") { val s = straten(a, Net.pdok("${a.straat} ${a.plaats}", "weg")); val n = cijfers(a.nummer)
            koppel(a, s, if (n == null) emptyList() else s.flatMap { Net.pdok("*:*", "adres", "straatnaam:\"${it.straat}\"", "woonplaatsnaam:\"${it.plaats}\"", "huisnummer:$n") }) }
        else koppelBuitenland(a, Net.wereld("${a.straat} ${a.nummer}, ${a.plaats}, ${landNaam(a.land)}", null).filter { it.land.isEmpty() || it.land == a.land })
    } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (_: Exception) { AdresUitslag.GeenVerbinding }
}

/** Kaartje ter controle; de speld staat altijd in het midden. */
@Composable fun PlekKaartje(p: Punt, m: Modifier) { val c = LocalContext.current; val donker = K.donker
    val v = remember(p) { MapLibre.getInstance(c.applicationContext); MapView(c, MapLibreMapOptions.createFromAttributes(c).textureMode(true).logoEnabled(false).compassEnabled(false).camera(CameraPosition.Builder().target(LatLng(p.lat, p.lon)).zoom(16.0).build())).apply { onCreate(null); onStart(); onResume()
        getMapAsync { k -> k.uiSettings.setAllGesturesEnabled(false); k.setStyle(if (donker) "https://tiles.openfreemap.org/styles/dark" else "https://tiles.openfreemap.org/styles/liberty") } } }
    DisposableEffect(v) { onDispose { v.onPause(); v.onStop(); v.onDestroy() } }; AndroidView({ v }, m) }

/** Thuis of Werk instellen of wijzigen. Alles blijft op het toestel; het adres gaat alleen naar de adreszoeker. */
@Composable fun EigenPlekBlad(staat: Staat, wat: String, weg: () -> Unit) = Blad(weg) { val n = staat.navi; val thuis = wat == Staat.THUIS
    EigenPlekInhoud(wat, if (thuis) n.thuisAdres else n.werkAdres, (if (thuis) n.thuis else n.werk) != null, staat.hier?.let { Punt(it.first, it.second) }, rijdtNu(staat.rit),
        { p, a -> val x = Plek(wat.lowercase(), tr(wat), p.lat, p.lon); if (thuis) n.zetThuis(x, a) else n.zetWerk(x, a); weg(); staat.rit.zegBericht(if (thuis) tr("Thuis is opgeslagen") else tr("Werk is opgeslagen")) },
        { if (thuis) n.zetThuis(null) else n.zetWerk(null); weg() }) }
fun rijdtNu(r: Rit) = r.onderweg && (r.v?.kmu ?: r.mee?.kmu ?: 0.0) > 8

@Composable fun ColumnScope.EigenPlekInhoud(wat: String, begin: EigenAdres?, bestaat: Boolean, hier: Punt?, rijdt: Boolean, bewaar: (Punt, EigenAdres) -> Unit, verwijder: () -> Unit, demo: AdresUitslag? = null, kaart: @Composable (Punt, Modifier) -> Unit = { p, m -> PlekKaartje(p, m) }) {
    val c = LocalContext.current; val focus = LocalFocusManager.current; var a by remember { mutableStateOf(begin ?: EigenAdres()) }; var uit by remember { mutableStateOf(demo) }; var zoekt by remember { mutableStateOf(false) }; var ineens by remember { mutableStateOf(false) }; var landen by remember { mutableStateOf(false) }
    var keus by remember { mutableStateOf((demo as? AdresUitslag.Gevonden)?.l?.singleOrNull()?.let { Punt(it.lat, it.lon) to (begin ?: EigenAdres()).copy(tekst = it.naam) }) }
    Groot(if (wat == Staat.THUIS) (if (bestaat) tr("Thuis wijzigen") else tr("Thuis instellen")) else if (bestaat) tr("Werk wijzigen") else tr("Werk instellen"), maat = 28)
    if (rijdt) { Klein(tr("Een adres invullen kan als je stilstaat.")); return }
    keus?.let { (p, x) ->
        Box(Modifier.fillMaxWidth().height(210.dp).clip(RoundedCornerShape(24.dp)).background(K.lijn)) { kaart(p, Modifier.fillMaxSize()); Box(Modifier.align(Alignment.Center).size(48.dp).shadow(8.dp, CircleShape).background(if (K.donker) Limoen else Paars, CircleShape), Alignment.Center) { Icon(if (wat == Staat.THUIS) Icons.Outlined.Home else Icons.Outlined.WorkOutline, null, tint = if (K.donker) Inkt else Color.White) } }
        Text(x.tekst.ifEmpty { x.regel }, fontWeight = FontWeight.Bold); Klein(tr("Klopt dit? Controleer de plek op de kaart."))
        Knop(tr("Opslaan"), Modifier.fillMaxWidth()) { bewaar(p, x) }; Knop(tr("Terug"), Modifier.fillMaxWidth(), stil = true) { keus = null; if ((uit as? AdresUitslag.Gevonden)?.l?.size == 1) uit = null }
        return }
    if (ineens) { AdresVeld(tr("Adres, plaats of locatie"), true, {}) { x -> keus = Punt(x.lat, x.lon) to EigenAdres.ontleed(x.naam) }; Knop(tr("Los invullen"), Modifier.fillMaxWidth(), stil = true) { ineens = false }; return }
    LaunchedEffect(zoekt) { if (zoekt) { val u = AdresZoeker.zoek(a); uit = u; (u as? AdresUitslag.Gevonden)?.l?.singleOrNull()?.let { keus = Punt(it.lat, it.lon) to a.copy(tekst = it.naam) }; zoekt = false } }
    fun zoek() { if (a.compleet) { focus.clearFocus(); uit = null; zoekt = true } }
    @Composable fun veld(t: String, w: String, m: Modifier, laatste: Boolean = false, zet: (String) -> Unit) = OutlinedTextField(w, { uit = null; zet(it.take(80)) }, m, label = { Text(t, maxLines = 1) }, singleLine = true, shape = RoundedCornerShape(16.dp), colors = velden(),
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = if (laatste) ImeAction.Search else ImeAction.Next), keyboardActions = KeyboardActions(onSearch = { zoek() }))
    veld(tr("Straat"), a.straat, Modifier.fillMaxWidth()) { a = a.copy(straat = it) }
    if (LocalDensity.current.fontScale > 1.25f) { veld(tr("Huisnummer"), a.nummer, Modifier.fillMaxWidth()) { a = a.copy(nummer = it) }; veld(tr("Plaats"), a.plaats, Modifier.fillMaxWidth(), true) { a = a.copy(plaats = it) } }
    else Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { veld(tr("Huisnummer"), a.nummer, Modifier.weight(1f)) { a = a.copy(nummer = it) }; veld(tr("Plaats"), a.plaats, Modifier.weight(1.4f), true) { a = a.copy(plaats = it) } }
    Klein(tr("Zet een toevoeging bij het nummer, zoals 12A of 12-2."))
    Box { Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(K.vlak).clickable(role = Role.DropdownList) { landen = true }.padding(16.dp, 14.dp), verticalAlignment = Alignment.CenterVertically) { Column(Modifier.weight(1f)) { Klein(tr("Land")); Text(landNaam(a.land), fontWeight = FontWeight.SemiBold) }; Icon(Icons.Outlined.ExpandMore, null, tint = K.grijs) }
        DropdownMenu(landen, { landen = false }) { LANDEN.forEach { l -> DropdownMenuItem({ Text(landNaam(l)) }, { a = a.copy(land = l); uit = null; landen = false }) } } }
    when (val u = uit) {
        AdresUitslag.Niet -> Text(tr("We kunnen dit adres niet vinden. Controleer straat, huisnummer en plaats."), color = K.bezetTekst, fontWeight = FontWeight.SemiBold)
        AdresUitslag.GeenVerbinding -> Text(tr("Zoeken lukt nu niet. Controleer je internet."), color = K.bezetTekst, fontWeight = FontWeight.SemiBold)
        is AdresUitslag.GeenNummer -> { Text(tr("We vinden de straat wel, maar dit huisnummer niet."), color = K.bezetTekst, fontWeight = FontWeight.SemiBold); Knop(tr("Toch gebruiken"), Modifier.fillMaxWidth(), stil = true) { keus = Punt(u.bij.lat, u.bij.lon) to a.copy(tekst = "") } }
        is AdresUitslag.Gevonden -> { Text(tr("Welk adres bedoel je?"), fontWeight = FontWeight.Bold); Vlak(ruimte = 6.dp) { u.l.forEach { t -> Regel(Icons.Outlined.Place, t.naam) { keus = Punt(t.lat, t.lon) to a.copy(nummer = t.nummer.ifEmpty { a.nummer }, tekst = t.naam) } } } }
        null -> {}
    }
    Knop(if (zoekt) tr("Even zoeken") else tr("Adres zoeken"), Modifier.fillMaxWidth(), Icons.Outlined.Search, aan = a.compleet && !zoekt) { zoek() }
    Vlak(ruimte = 6.dp) { Regel(Icons.Outlined.TravelExplore, tr("Zoek in één keer"), tr("Typ het hele adres of een plek")) { ineens = true }
        if (hier != null) Regel(Icons.Outlined.NearMe, tr("Mijn plek nu")) { keus = hier to EigenAdres(tekst = tr("Mijn plek nu")) } }
    if (bestaat) Knop(tr("Verwijderen"), Modifier.fillMaxWidth(), Icons.Outlined.Delete, stil = true, klik = verwijder)
    Klein(tr("Het adres blijft op dit toestel en gaat alleen naar de adreszoeker."))
}
