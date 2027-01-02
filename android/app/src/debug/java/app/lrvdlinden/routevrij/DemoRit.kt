package app.lrvdlinden.routevrij

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.height
import androidx.compose.ui.unit.dp
import androidx.lifecycle.lifecycleScope

/** Voorbeeldrit van Apeldoorn naar Amersfoort voor schermafbeeldingen en tests. Echte route, verzonnen verkeer. Zit niet in de uitgave. */
object DemoRit {
    val namen = listOf("keuze", "stad", "navi", "kruis", "file", "rijstrook", "afslag", "rotonde", "heel", "drie", "stops", "bevestig", "traject", "tehard", "flitspaal", "mee", "pauze", "er", "lopen", "licht", "hulpdienst")
    /** Zelfde route met wat een nieuwe server erbij geeft: flitsers, lichten, een brug, meldingen van gebruikers en tussenstops. */
    private fun rijk(r: NaviRoute, stops: Boolean): NaviRoute { val s = Spoor(r); fun m(id: String, soort: String, op: Int, n: Int = 0, eigen: Boolean = false) = s.plek(op.toDouble()).let { NaviMelding(id, soort, NaviTekst.standaard(soort), it.lat, it.lon, op, 0, 0, 0, null, null, n, eigen, if (n > 0) id else null) }
        val stap = if (stops) r.stappen.toMutableList().apply { val i = indexOfFirst { it.soort == "aanhouden" }; val x = get(i - 1); val h = x.m / 2; val punt = s.index(s.stapOp[i - 1] + h); set(i - 1, x.copy(m = h)); add(i, x.copy(soort = "stop", pijl = "recht", kop = "Tussenstop", sub = "Bakker Bart, Barneveld", zin = "Je bent bij je tussenstop", bord = null, stroken = null, i = punt, m = x.m - h, s = x.s / 2)) } else r.stappen
        return r.copy(stappen = stap, verkeer = (r.verkeer + m("m1", "pech", 21500, 3, true) + m("b1", "brug", 43000) + m("h1", "hulpdienst", 35500)).sortedBy { it.op }, lichten = s.stapOp.filter { it < 6500 || it > 42600 }.map { it.toInt() } + listOf(900, 1800, 3300), kenmerk = "", snelweg = true,
            flits = listOf(NaviFlits("f1", "flitspaal", 3000, 0, 50), NaviFlits("t1", "traject", 6500, 4200, 100), NaviFlits("m2", "flitser", 26000, 0, 100, 4), NaviFlits("r1", "roodlicht", 43900))) }
    fun zet(app: RoutevrijApp, s: String) {
        var a = leesNavi(app.assets.open("navi-demo.json").bufferedReader().readText()); val kamp = Plek("adres", "Kamp 12, Amersfoort", 52.1561, 5.3878); val rit = app.staat.rit; val navi = app.staat.navi
        val nieuw = s in namen.drop(namen.indexOf("drie")); navi.zet(NaviKeuzes(flits = nieuw, teHard = nieuw, tol = s == "drie", icoon = mapOf("traject" to "auto", "flitspaal" to "auto", "mee" to "stip", "stops" to "auto")[s] ?: "pijl", stil = true)); navi.parkeer(null)
        if (nieuw) a = NaviAntwoord(listOf(rijk(a.routes[0], s == "stops")) + a.routes.drop(1).map { it.copy(kenmerk = "zonder snelweg", veer = true) } + a.routes[0].copy(kenmerk = "kortste", via = "N344, A1", tol = true, vertraging = 0, s = a.routes[0].s + 700), a.verkeerIn)
        if (s == "mee") { val sp = Spoor(a.routes[0]); val q = sp.plek(12000.0); val r = sp.plek(12025.0); val g = sp.plek(12620.0); val h = sp.plek(12480.0); val k = koersVan(q, r); rit.demoMee(Mee { navi.keuzes }.apply { nieuw(Rondom(true, listOf(NaviMelding("m5", "pech", "Stilstaand voertuig", g.lat, g.lon, 0, 0, 0, 0, null, null, 2, true, "m5"), NaviMelding("b5", "brug", "Brug gaat zo open", g.lat + .004, g.lon + .004, 0, 0, 0, 0, null, null)), listOf(NaviFlits("f5", "flitspaal", limiet = 100, lat = h.lat, lon = h.lon)))); gps(q.lat, q.lon, 27.0, k) }); return }
        val op = mapOf("stad" to 5250, "navi" to 11300, "kruis" to 17500, "file" to 29000, "rijstrook" to 38700, "afslag" to 42700, "rotonde" to 44640, "stops" to 12500, "bevestig" to 21700, "traject" to 8900, "tehard" to 9400, "flitspaal" to 2550, "pauze" to 11300, "lopen" to 400, "licht" to 480, "hulpdienst" to 33000)[s] ?: 0
        val x = when (s) { "file" -> a.routes.last().let { Voorstel(tr("%1 minuten sneller", 6), tr("Via %1", it.via) + ". " + tr("We rijden zo om, tenzij je blijft."), tr("Rijd om"), tr("Blijf op deze route"), it, tot = System.currentTimeMillis() + 600_000) }
            else -> null }
        app.opslag.wijzig { it.copy(welkomKlaar = true) }
        val bak = Spoor(a.routes[0]).plek(23300.0); val via = if (s == "stops" || s == "drie") listOf(Via("Bakker Bart, Barneveld", bak.lat, bak.lon)) else emptyList()
        rit.demo(a, kamp, op.toDouble(), s !in listOf("keuze", "drie"), mapOf("stad" to 48.0, "rotonde" to 28.0, "file" to 62.0, "flitspaal" to 47.0, "lopen" to 4.8, "licht" to 38.0, "tehard" to 109.0, "traject" to 97.0)[s] ?: 96.0, x, via, if (s == "lopen") "lopen" else "auto")
        rit.overzicht = s == "heel"
        when (s) { "bevestig" -> rit.demoVraag(Vraag("m1", "pech", "Stilstaande auto"), 600_000); "pauze" -> rit.pauzeer()
            "er" -> rit.demoEr(Aankomst(2460, 45700.0), Punt(kamp.lat + .0021, kamp.lon + .001), listOf(Garage("x", "Garage Stadhuisplein", 0.0, 0.0, 320, 400, 120, true), Garage("y", "P+R Amersfoort", 0.0, 0.0, 640, 200, null, null))) }
    }
}

/** adb shell am start -n app.lrvdlinden.routevrij/.DemoRitActivity --es scherm navi --ez donker true */
class DemoRitActivity : ComponentActivity() {
    override fun onCreate(b: Bundle?) { super.onCreate(b); intent.getStringExtra("taal")?.let { Taal.vast = it }; enableEdgeToEdge(); val app = application as RoutevrijApp; 
        // --es begin "52.2136,5.9636" toont het beginscherm daar, met --es kaart 3d of satelliet
        intent.getStringExtra("begin")?.let { w -> val (la, lo) = w.split(",").map(String::toDouble); app.opslag.wijzig { it.copy(welkomKlaar = true) }; app.staat.hier = la to lo; app.staat.navi.zet(app.staat.navi.keuzes.copy(foto = true, kaart = intent.getStringExtra("kaart") ?: "3d", begin = intent.getStringExtra("kaart") ?: "normaal"))
            val d = intent.getBooleanExtra("donker", false); setContent { RoutevrijThema(if (d) "dark" else "light") { Hoofd(app.staat, app.opslag.stand.value) } }; return }
        val sc = intent.getStringExtra("scherm") ?: "navi"; if (sc.startsWith("bord") || sc == "waar") DemoBorden.zet(app, sc == "bordtijd") else DemoRit.zet(app, sc); if (sc == "waar") app.staat.rit.waar = true
        app.staat.navi.zet(app.staat.navi.keuzes.copy(foto = true, kaart = intent.getStringExtra("kaart") ?: "3d"))
        if (intent.getBooleanExtra("auto", false)) { val v = android.view.SurfaceView(this); val k = KaartOpVlak(this, app.staat.rit, lifecycleScope); v.holder.addCallback(object : android.view.SurfaceHolder.Callback { override fun surfaceCreated(h: android.view.SurfaceHolder) {}; override fun surfaceDestroyed(h: android.view.SurfaceHolder) = k.dicht(); override fun surfaceChanged(h: android.view.SurfaceHolder, f: Int, w: Int, ho: Int) = k.open(h.surface, w, ho, 240, false) }); setContentView(v); return }
        if (intent.getBooleanExtra("dienst", false)) androidx.core.content.ContextCompat.startForegroundService(this, android.content.Intent(this, RitService::class.java))
        if (intent.getBooleanExtra("thuis", false)) { val t = Treffer("Marktplein", "1", "Apeldoorn", "Marktplein 1, 7311LG Apeldoorn", 52.21575578, 5.96394117)
            setContent { RoutevrijThema(if (intent.getBooleanExtra("donker", false)) "dark" else "light") { androidx.compose.material3.Surface(color = K.grond) { androidx.compose.foundation.layout.Column { androidx.compose.foundation.layout.Spacer(androidx.compose.ui.Modifier.height(50.dp)); BladInhoud { EigenPlekInhoud("Thuis", EigenAdres("Marktplein", "1", "Apeldoorn"), true, null, false, { _, _ -> }, {}, AdresUitslag.Gevonden(listOf(t))) } } } } }; return }
        setContent { RoutevrijThema(if (intent.getBooleanExtra("donker", false)) "dark" else "light") { androidx.compose.foundation.layout.Box { if (app.staat.rit.bezig) RitScherm(app.staat, app.opslag.stand.value); if (intent.getBooleanExtra("instellingen", false)) androidx.compose.runtime.SideEffect { app.staat.naviPagina = true }; if (intent.getBooleanExtra("melden", false)) androidx.compose.runtime.LaunchedEffect(Unit) { app.staat.meldt = true }; NaviLagen(app.staat) } } } }
}
