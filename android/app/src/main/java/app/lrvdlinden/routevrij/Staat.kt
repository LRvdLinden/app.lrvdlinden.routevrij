package app.lrvdlinden.routevrij

import android.Manifest
import android.annotation.SuppressLint
import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.os.CancellationSignal
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class RoutevrijApp : Application() {
    lateinit var opslag: Opslag; private set
    val staat by lazy { Staat(this, opslag) }
    override fun onCreate() { super.onCreate(); Taal.laad(assets.open("talen.json").bufferedReader().use { it.readText() }); opslag = Opslag(this); Meldingen.kanalen(this) }
    // andere taal gekozen: ook de namen van de meldingen in de instellingen van Android
    override fun onConfigurationChanged(n: android.content.res.Configuration) { super.onConfigurationChanged(n); Meldingen.kanalen(this) }
}

/** De gedeelde schermstaat van de app (één proces, één venster). */
class Staat(private val c: Context, val opslag: Opslag) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    var hier by mutableStateOf<Pair<Double, Double>?>(null)
    /** Telt op als de kaart op het beginscherm naar jou toe moet. */
    var naarMij by mutableStateOf(0)
    /** Zo staat de kaart op het beginscherm, zolang de app open is. */
    val satelliet get() = navi.keuzes.begin == KaartSoort.SATELLIET; val schuin get() = navi.keuzes.begin == KaartSoort.DRIED
    /** Midden van de kaart, om te weten of we daar een luchtfoto hebben, en de hoogte van het paneel in beeldpunten. */
    var midden by mutableStateOf<Pair<Double, Double>?>(null); var paneelHoog by mutableStateOf(0)
    /** De vraag vooraf bij de eerste luchtfoto: daarna weet je wie je IP-adres ziet. */
    /** De uitleg bij het satellietbeeld staat open: true voor de kaart onderweg, false voor de beginkaart. */
    var vraagtFoto by mutableStateOf<Boolean?>(null)
    fun kiesKaart(onderweg: Boolean, soort: String) { val k = navi.keuzes; if (soort == KaartSoort.SATELLIET && !k.foto) { vraagtFoto = onderweg; return }; navi.zet(if (onderweg) k.copy(kaart = soort) else k.copy(begin = soort)) }
    fun fotoAkkoord() { val w = vraagtFoto ?: return; vraagtFoto = null; navi.zet(navi.keuzes.copy(foto = true)); kiesKaart(w, KaartSoort.SATELLIET) }
    val navi = NaviOpslag(c)
    val rit by lazy { Rit(c, this, scope) }
    var instellingen by mutableStateOf(false); var privacy by mutableStateOf(false)
    var naviPagina by mutableStateOf(false); var naviZoek by mutableStateOf(false); var meldt by mutableStateOf(false)
    /** "Thuis" of "Werk" als het formulier daarvoor open is. */
    var eigen by mutableStateOf<String?>(null)
    /** Een link of tegel terwijl je al rijdt: eerst vragen. */
    var wacht by mutableStateOf<Opdracht?>(null)
    fun doe(o: Opdracht) { if (o == Opdracht.Melden) meldt = true else if (rit.fase == Fase.RIJDEN) wacht = o else voer(o) }
    fun voer(o: Opdracht) { wacht = null; naviPagina = false; naviZoek = false; meldt = false; instellingen = false; privacy = false
        when (o) {
            Opdracht.Huis, Opdracht.Werk -> { val p = if (o == Opdracht.Huis) navi.thuis else navi.werk; if (p != null) rit.begin(p) else eigen = if (o == Opdracht.Huis) THUIS else WERK }
            Opdracht.Meerijden -> rit.meerijden()
            Opdracht.Auto -> if (navi.auto != null) rit.loopNaarAuto() else rit.zegBericht(tr("Je hebt nog geen parkeerplek bewaard"))
            Opdracht.Gepland -> navi.gepland?.let { rit.begin(it.doel, it.tussen, it.modus) }
            is Opdracht.Naar -> rit.begin(o.plek, modus = o.modus, vermijd = o.vermijd)
            is Opdracht.Zoek -> scope.launch { val a = zoekOveral(o.tekst, hier?.let { Punt(it.first, it.second) }).firstOrNull(); if (a != null) rit.begin(Plek("adres", a.naam, a.lat, a.lon), modus = o.modus, vermijd = o.vermijd) else rit.zegBericht(tr("We kunnen dit adres niet vinden")) }
            Opdracht.Melden -> meldt = true
        }
    }
    fun openUri(u: Uri?) { if (u?.scheme == "routevrij" && !u.isOpaque && u.host == "update") naar(c, Uri.parse("${Net.SITE}/android/")) else Links.lees(u?.toString())?.let(::doe) }
    /** Alles wat Routevrij op dit toestel bewaart. */
    fun wisAlles() { rit.stop(); Herinnering.wis(c); navi.wisAlles(); c.cacheDir.listFiles()?.forEach { it.deleteRecursively() } }

    fun magLocatie() = listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION).any { ContextCompat.checkSelfPermission(c, it) == PackageManager.PERMISSION_GRANTED }
    @SuppressLint("MissingPermission") fun locatie(ga: Boolean) {
        if (!magLocatie()) return
        val m = c.getSystemService(LocationManager::class.java)
        if (!LocationManagerCompat.isLocationEnabled(m)) { if (ga) rit.zegBericht(tr("Je locatie staat uit. Zet hem aan in de instellingen van je telefoon.")); return }
        val bronnen = m.getProviders(true); fun zet(l: android.location.Location) { hier = l.latitude to l.longitude }
        bronnen.mapNotNull { runCatching { m.getLastKnownLocation(it) }.getOrNull() }.maxByOrNull { it.time }?.let(::zet); if (ga && hier != null) naarMij++
        val bron = listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER).firstOrNull { it in bronnen } ?: return
        runCatching { LocationManagerCompat.getCurrentLocation(m, bron, null as CancellationSignal?, ContextCompat.getMainExecutor(c)) { l -> if (l != null) { val eerst = hier == null; zet(l); if (eerst) naarMij++ } } }
    }
    companion object { const val THUIS = "Thuis"; const val WERK = "Werk"
        fun naar(c: Context, u: Uri): Boolean = runCatching { c.startActivity(Intent(Intent.ACTION_VIEW, u).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }.isSuccess }
}
