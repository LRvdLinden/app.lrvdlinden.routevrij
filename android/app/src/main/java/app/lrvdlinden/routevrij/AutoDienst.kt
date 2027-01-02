package app.lrvdlinden.routevrij

import android.app.Presentation
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import androidx.car.app.AppManager
import androidx.car.app.CarAppService
import androidx.car.app.CarContext
import androidx.car.app.CarToast
import androidx.car.app.Screen
import androidx.car.app.Session
import androidx.car.app.SurfaceCallback
import androidx.car.app.SurfaceContainer
import androidx.car.app.constraints.ConstraintManager
import androidx.car.app.model.*
import androidx.car.app.navigation.NavigationManager
import androidx.car.app.navigation.NavigationManagerCallback
import androidx.car.app.navigation.model.*
import androidx.car.app.validation.HostValidator
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.CanvasDrawScope
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.core.graphics.drawable.IconCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.TimeZone

/** Android Auto. Alleen te zien als de app uit Google Play komt, of met 'onbekende bronnen' aan bij de ontwikkelaarsinstellingen van Android Auto. */
class AutoDienst : CarAppService() {
    override fun createHostValidator(): HostValidator = if (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE != 0) HostValidator.ALLOW_ALL_HOSTS_VALIDATOR
        else HostValidator.Builder(applicationContext).addAllowedHosts(androidx.car.app.R.array.hosts_allowlist_sample).build()
    override fun onCreateSession(): Session = AutoSessie()
}

class AutoSessie : Session() {
    private var kaart: AutoKaart? = null
    override fun onCarConfigurationChanged(n: android.content.res.Configuration) { kaart?.opnieuw() }
    override fun onCreateScreen(i: Intent): Screen {
        val staat = (carContext.applicationContext as RoutevrijApp).staat; staat.locatie(false)
        kaart = AutoKaart(carContext, staat.rit, lifecycle); leesBestemming(i, staat); return AutoScherm(carContext, staat)
    }
    override fun onNewIntent(i: Intent) = leesBestemming(i, (carContext.applicationContext as RoutevrijApp).staat)
    /** "Navigeer naar ..." via de Assistent komt binnen als geo-link; dezelfde controle als op de telefoon. In de auto kies je daarna zelf Start. */
    private fun leesBestemming(i: Intent, staat: Staat) { if (i.action != CarContext.ACTION_NAVIGATE) return; val o = Links.lees(i.dataString); if (o is Opdracht.Naar || o is Opdracht.Zoek) staat.voer(o) }
}

/** Tekent dezelfde kaart als op de telefoon op een los tekenvlak. */
class KaartOpVlak(private val c: android.content.Context, private val rit: Rit, private val scope: kotlinx.coroutines.CoroutineScope) {
    private var scherm: VirtualDisplay? = null; private var laag: Presentation? = null; private var taak: kotlinx.coroutines.Job? = null; private var maat = 0 to 0; private var balk: AutoTraject? = null
    var kaart: RitKaart? = null; private set
    fun open(vlak: android.view.Surface, w: Int, h: Int, dpi: Int, donker: Boolean) {
        dicht(); if (w <= 0 || h <= 0) return; maat = w to h
        val d = c.getSystemService(DisplayManager::class.java).createVirtualDisplay("routevrij", w, h, dpi, vlak, DisplayManager.VIRTUAL_DISPLAY_FLAG_OWN_CONTENT_ONLY or DisplayManager.VIRTUAL_DISPLAY_FLAG_PRESENTATION) ?: return; scherm = d
        val p = Presentation(c, d.display); laag = p; val k = RitKaart(p.context, rit, donker, dpi / 160f); kaart = k; k.rand = intArrayOf(w * 2 / 5, 40, 60, 60); val b = AutoTraject(p.context, rit, dpi / 160f); balk = b; b.vrij = android.graphics.Rect(w * 2 / 5, 40, w - 60, h - 60)
        p.setContentView(android.widget.FrameLayout(p.context).apply { addView(k.view); addView(b) }); p.show(); k.start()
        taak = scope.launch { snapshotFlow { listOf(rit.tik, rit.lijn, rit.keuze, rit.fase, rit.overzicht, rit.navi.keuzes) }.collect { k.werkBij(); b.invalidate() } }
    }
    fun vrijVlak(r: android.graphics.Rect) { val (w, h) = maat; if (w > 0 && !r.isEmpty) balk?.let { it.vrij = android.graphics.Rect(r); it.invalidate() }; if (w > 0 && !r.isEmpty) kaart?.rand = intArrayOf(r.left + 20, r.top + 20, w - r.right + 20, h - r.bottom + 20) }
    fun dicht() { taak?.cancel(); taak = null; kaart?.stop(); kaart = null; balk = null; laag?.dismiss(); laag = null; scherm?.release(); scherm = null }
}

/** Je gemiddelde in een trajectcontrole, op de kaart zelf: een NavigationTemplate heeft daar geen plek voor. */
private class AutoTraject(c: android.content.Context, private val rit: Rit, private val dpi: Float) : android.view.View(c) {
    var vrij = android.graphics.Rect(); private val p = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
    override fun onDraw(k: Canvas) { snelheid(k); val t = rit.v?.traject ?: rit.mee?.traject ?: return; if (rit.gepauzeerd) return; val g = rit.v?.gemiddeld ?: rit.mee?.gemiddeld; val fout = g != null && t.limiet > 0 && Math.round(g) > t.limiet
        val tekst = (if (g == null) tr("Trajectcontrole") else tr("Gemiddeld %1", Math.round(g))) + if (t.limiet > 0) ", max ${t.limiet}" else ""; p.textSize = 22 * dpi; p.isFakeBoldText = true; val b = p.measureText(tekst) + 32 * dpi; val h = 44 * dpi; val x = vrij.exactCenterX() - b / 2; val y = vrij.bottom - h - 12 * dpi
        p.color = if (fout) 0xFFFF9A4D.toInt() else 0xFF1C1533.toInt(); k.drawRoundRect(x, y, x + b, y + h, h / 2, h / 2, p); p.color = if (fout) 0xFF1C1533.toInt() else -1; k.drawText(tekst, x + 16 * dpi, y + h / 2 - (p.ascent() + p.descent()) / 2, p) }
    /** Je snelheid met het limietbord, linksonder in het vrije deel. Alleen om te kijken. */
    private fun snelheid(k: Canvas) { if (rit.gepauzeerd || rit.modus == "lopen" || vrij.isEmpty) return; val g = rit.v.takeIf { rit.fase == Fase.RIJDEN }; val m = rit.mee.takeIf { rit.fase == Fase.MEERIJDEN }; val kmu = g?.kmu ?: m?.kmu ?: return
        val l = (if (g != null) g.limiet else m?.traject?.limiet)?.takeIf { it in 1..998 }; val hard = rit.navi.keuzes.teHard && l != null && kmu > l + 5; val h = 56 * dpi; val x = vrij.left + 12 * dpi; val y = vrij.bottom - h - 12 * dpi; val midden = y + h / 2; val w = (if (l != null) h else 10 * dpi) + 56 * dpi
        p.isFakeBoldText = true; p.textAlign = android.graphics.Paint.Align.CENTER; p.color = if (hard) 0xFFC3261C.toInt() else -1; k.drawRoundRect(x, y, x + w, y + h, h / 2, h / 2, p)
        if (l != null) { val mx = x + h / 2; p.color = 0xFFD3242C.toInt(); k.drawCircle(mx, midden, h * .44f, p); p.color = -1; k.drawCircle(mx, midden, h * .34f, p); p.color = 0xFF000000.toInt(); p.textSize = h * (if (l > 99) .30f else .36f); k.drawText("$l", mx, midden - (p.ascent() + p.descent()) / 2, p) }
        val tx = x + w - 30 * dpi; p.color = if (hard) -1 else 0xFF1C1533.toInt(); p.textSize = 24 * dpi; k.drawText("${Math.round(kmu)}", tx, midden + 4 * dpi, p); p.textSize = 12 * dpi; k.drawText(tr("km/u"), tx, midden + 18 * dpi, p); p.textAlign = android.graphics.Paint.Align.LEFT }
}

/** De kaart achter de panelen van Android Auto. */
private class AutoKaart(private val c: CarContext, private val rit: Rit, l: androidx.lifecycle.Lifecycle) : SurfaceCallback, DefaultLifecycleObserver {
    private var k: KaartOpVlak? = null; private var vlak: SurfaceContainer? = null; private var vrij: android.graphics.Rect? = null
    init { l.addObserver(this) }
    override fun onCreate(owner: LifecycleOwner) { k = KaartOpVlak(c, rit, owner.lifecycleScope); c.getCarService(AppManager::class.java).setSurfaceCallback(this) }
    override fun onDestroy(owner: LifecycleOwner) { k?.dicht() }
    override fun onSurfaceAvailable(s: SurfaceContainer) { vlak = s; s.surface?.let { k?.open(it, s.width, s.height, s.dpi, c.isDarkMode) }; vrij?.let { k?.vrijVlak(it) } }
    override fun onStableAreaChanged(r: android.graphics.Rect) { vrij = r; k?.vrijVlak(r) }
    /** Dag en nacht wisselen. */
    fun opnieuw() { vlak?.let(::onSurfaceAvailable) }
    override fun onScroll(x: Float, y: Float) { if (rit.fase == Fase.RIJDEN || rit.fase == Fase.MEERIJDEN) k?.kaart?.los = true }
    override fun onSurfaceDestroyed(s: SurfaceContainer) { vlak = null; k?.dicht() }
}

private fun meet(m: Double): Distance = if (m >= 950) Distance.create(if (m >= 9950) Math.round(m / 1000).toDouble() else Math.round(m / 100) / 10.0, if (m >= 9950) Distance.UNIT_KILOMETERS else Distance.UNIT_KILOMETERS_P1) else Distance.create(Math.round(m / 10) * 10.0, Distance.UNIT_METERS)
private fun beeld(b: Bitmap) = CarIcon.Builder(IconCompat.createWithBitmap(b)).build()
private fun teken(w: Int, h: Int, f: androidx.compose.ui.graphics.drawscope.DrawScope.() -> Unit) = tekenBeeld(w, h, f)
private fun plaatje(c: CarContext, res: Int) = CarIcon.Builder(IconCompat.createWithResource(c, res)).build()
private fun grens(c: CarContext, soort: Int, std: Int) = runCatching { c.getCarService(ConstraintManager::class.java).getContentLimit(soort) }.getOrDefault(std).coerceAtLeast(2)

/** Een regel in een lijst op het autoscherm. */
class AutoRegel(val titel: String, val onder: String? = null, val beeld: Int? = null, val bord: Int? = null, val klik: () -> Unit)
/** Rooster met grote ronde iconen. Wat er niet op past staat achter "Volgende". */
internal class AutoRooster(c: CarContext, private val titel: String, private val regels: () -> List<AutoRegel>) : Screen(c) {
    override fun onGetTemplate(): Template { val l = regels(); val n = grens(carContext, ConstraintManager.CONTENT_LIMIT_TYPE_GRID, 6); val toon = if (l.size > n) l.take(n - 1) + AutoRegel(tr("Volgende"), beeld = R.drawable.ic_volgende) { screenManager.push(AutoRooster(carContext, titel) { regels().drop(n - 1) }) } else l
        return GridTemplate.Builder().setTitle(titel).setHeaderAction(Action.BACK).setSingleList(ItemList.Builder().apply { toon.forEach { x -> addItem(GridItem.Builder().setTitle(x.titel).setImage(x.bord?.let { beeld(snelheidsbord(it)) } ?: plaatje(carContext, x.beeld!!), GridItem.IMAGE_TYPE_LARGE).setOnClickListener { x.klik() }.build()) } }.build()).build() }
    private fun beeld(b: Bitmap) = CarIcon.Builder(IconCompat.createWithBitmap(b)).build()
    private fun snelheidsbord(n: Int): Bitmap { val b = Bitmap.createBitmap(128, 128, Bitmap.Config.ARGB_8888); val k = Canvas(b); val p = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG); p.color = 0xFFC3261C.toInt(); k.drawCircle(64f, 64f, 64f, p); p.color = -1; k.drawCircle(64f, 64f, 49f, p)
        p.color = 0xFF1C1533.toInt(); p.textSize = if (n > 99) 46f else 56f; p.isFakeBoldText = true; p.textAlign = android.graphics.Paint.Align.CENTER; k.drawText("$n", 64f, 64f - (p.ascent() + p.descent()) / 2, p); return b }
}
/** Lijst met tikbare regels. Tijdens het rijden mogen er meestal zes in beeld; wat er niet op past staat achter "Meer". Null is nog laden. */
internal class AutoLijst(c: CarContext, private val titel: String, private val leeg: String = tr("Niets gevonden"), private val regels: () -> List<AutoRegel>?) : Screen(c) {
    override fun onGetTemplate(): Template { val l = regels(); val b = ListTemplate.Builder().setTitle(titel).setHeaderAction(Action.BACK); if (l == null) return b.setLoading(true).build()
        val n = grens(carContext, ConstraintManager.CONTENT_LIMIT_TYPE_LIST, 6); val toon = if (l.size > n) l.take(n - 1) + AutoRegel(tr("Meer")) { screenManager.push(AutoLijst(carContext, titel) { regels()?.drop(n - 1) }) } else l
        return b.setSingleList(ItemList.Builder().setNoItemsMessage(leeg).apply { toon.forEach { x -> addItem(Row.Builder().setTitle(x.titel).apply { x.onder?.let { addText(it) }; x.beeld?.let { setImage(plaatje(carContext, it)) } }.setOnClickListener { x.klik() }.build()) } }.build()).build() }
}

private class AutoScherm(c: CarContext, private val staat: Staat) : Screen(c), DefaultLifecycleObserver {
    private val rit = staat.rit; private val nav = c.getCarService(NavigationManager::class.java); private var laatste = 0L; private var gemeld: Voorstel? = null; private var bezig = false; private var stappen: Pair<Voortgang, Int>? = null; private var stapBeeld: Step? = null
    private val getoond = HashSet<String>(); private var teHard: String? = null
    init { lifecycle.addObserver(this) }
    override fun onCreate(owner: LifecycleOwner) {
        nav.setNavigationManagerCallback(object : NavigationManagerCallback { override fun onStopNavigation() { rit.stop() } })
        lifecycleScope.launch { snapshotFlow { listOf(rit.fase, rit.keuze, rit.voorstel, rit.stil, rit.zoekt, rit.v?.stap, rit.v?.straks?.id, rit.gepauzeerd, rit.mee?.straks?.first?.id, rit.via.size, rit.navi.auto, rit.navi.thuis, rit.navi.werk, rit.navi.recent, staat.hier == null, rit.overzicht) }.collect { meldStand(); invalidate() } }
        lifecycleScope.launch { snapshotFlow { rit.bericht }.collect { t -> t?.let(::toast) } }
        lifecycleScope.launch { snapshotFlow { rit.bevestig }.collect { x -> if (x == null) weg("vraag") else alarm("vraag", tr("Is dit er nog?"), x.vraag.tekst, beeldVan(x.vraag.soort), 8000, tr("Ja") to { rit.antwoord(true) }, tr("Nee") to { rit.antwoord(false) }) } }
        lifecycleScope.launch { snapshotFlow { rit.tik }.collect { waarschuw(); if (rit.fase == Fase.MEERIJDEN && System.currentTimeMillis() - laatste > 1500) { laatste = System.currentTimeMillis(); invalidate() }; if (rit.fase == Fase.RIJDEN && System.currentTimeMillis() - laatste > 1500) { laatste = System.currentTimeMillis(); reisstand(); invalidate() } } }
    }
    /** Wat het autoscherm aankan; onbekend zolang de verbinding nog wordt opgezet. */
    private val niveau get() = runCatching { carContext.carAppApiLevel }.getOrDefault(1)
    private fun toast(t: String) { runCatching { CarToast.makeText(carContext, t, CarToast.LENGTH_LONG).show() } }
    private fun weg(id: String) { if (niveau >= 5) runCatching { carContext.getCarService(AppManager::class.java).dismissAlert(id.hashCode()) } }
    /** Een waarschuwing over de kaart; op oudere autoschermen (voor niveau 5) een kort bericht. */
    private fun alarm(id: String, kop: String, tekst: String?, beeld: Int, ms: Long, vararg knoppen: Pair<String, () -> Unit>, icoon: CarIcon? = null) {
        if (niveau < 5) { toast(kop); return }
        val a = Alert.Builder(id.hashCode(), CarText.create(kop), ms).setIcon(icoon ?: plaatje(carContext, beeld)).apply { tekst?.let { setSubtitle(CarText.create(it)) }; knoppen.take(2).forEachIndexed { i, (t, f) -> addAction(Action.Builder().setTitle(t).apply { if (i == 0) setFlags(Action.FLAG_PRIMARY) }.setOnClickListener { f() }.build()) } }.build()
        runCatching { carContext.getCarService(AppManager::class.java).showAlert(a) } }
    /** Alles wat de stem ook zegt, één keer als waarschuwing in beeld; een traject nog eens als je gemiddelde te hoog wordt. */
    private fun waarschuw() {
        if (!rit.onderweg) return; val g = rit.v; val m = rit.mee; val kmu = g?.kmu ?: m?.kmu ?: return
        val f = g?.flits?.let { it to it.op - g.op } ?: m?.flits; val x = g?.straks?.let { it to it.op - g.op } ?: m?.straks; val t = g?.traject ?: m?.traject; val gem = (g?.gemiddeld ?: m?.gemiddeld)?.let { Math.round(it) }
        if (f != null && getoond.add("f" + f.first.id)) alarm("flits", tr("%1 over %2", NaviTekst.flits(f.first.soort), NaviTekst.afstand(f.second)), f.first.limiet.takeIf { it > 0 }?.let { tr("Maximumsnelheid %1", it) }, beeldVan(f.first.soort), 10_000)
        else if (x != null && x.first.soort in Voortgang.LET_OP && x.second < maxOf(600.0, kmu * 15) && getoond.add("v" + x.first.id)) alarm("verkeer", NaviTekst.melding(x.first), tr("Over %1", NaviTekst.afstand(maxOf(0.0, x.second))), beeldVan(x.first.soort), 10_000)
        else { val b = g?.bord?.let { it to it.op - g.op } ?: m?.bord      // een tekstbord: alleen als het belangrijk is
            if (b != null && b.first.letOp && b.second > 0 && b.second < 1200 && getoond.add("b" + b.first.id + b.first.zin)) alarm("bord", b.first.kort, tr("Bord over %1", NaviTekst.afstand(b.second)), R.drawable.verkeer_werk, 10_000) }
        if (t == null) teHard = null else if (gem != null && getoond.add("t" + t.id)) alarm("traject", tr("Trajectcontrole, gemiddeld %1", gem), if (t.limiet > 0) tr("Maximumsnelheid %1", t.limiet) else null, R.drawable.verkeer_traject, 10_000)
        else if (gem != null && t.limiet > 0 && gem > t.limiet) { if (teHard != t.id) { teHard = t.id; alarm("traject", tr("Je gemiddelde is %1", gem), tr("De maximumsnelheid is %1", t.limiet), R.drawable.verkeer_traject, 10_000) } } else teHard = null
    }
    override fun onDestroy(owner: LifecycleOwner) { if (bezig) runCatching { nav.navigationEnded() } }
    private fun meldStand() {
        if (rit.fase == Fase.UIT) { getoond.clear(); teHard = null }      // een volgende rit waarschuwt weer
        val nu = rit.fase == Fase.RIJDEN; if (nu != bezig) { bezig = nu; runCatching { if (nu) nav.navigationStarted() else nav.navigationEnded() } }
        val x = rit.voorstel; if (x != null && x !== gemeld) { gemeld = x
            val a = Alert.Builder(x.hashCode(), CarText.create(x.kop), 20_000).setSubtitle(CarText.create(x.tekst)).setIcon(beeld(teken(96, 96) { DrawScopeStap(NaviStap("aanhouden", "licht_rechts", "", "", "", "", null, 0, null, 0, 0, 0), this, Color.White, Limoen) }))
                .addAction(Action.Builder().setTitle(x.ja).setFlags(Action.FLAG_PRIMARY).setOnClickListener { rit.neemVoorstel() }.build()).addAction(Action.Builder().setTitle(tr("Blijf")).setOnClickListener { rit.wijsAf() }.build()).build()
            runCatching { carContext.getCarService(AppManager::class.java).showAlert(a) } }
    }
    private fun duurNaar(s: Int, m: Double) = TravelEstimate.Builder(meet(m), DateTimeWithZone.create(System.currentTimeMillis() + s * 1000L, TimeZone.getDefault())).setRemainingTimeSeconds(s.toLong()).setRemainingTimeColor(if (rit.v?.komend?.any { it.soort == "file" } == true) CarColor.YELLOW else CarColor.GREEN).build()
    private fun reisstand() { val g = rit.v ?: return; runCatching { nav.updateTrip(Trip.Builder().addStep(stap(g), duurNaar((g.totStap / maxOf(3.0, g.kmu / 3.6)).toInt(), g.totStap)).addDestination(Destination.Builder().setName(rit.doel?.naam ?: tr("Bestemming")).build(), duurNaar(rit.restSeconden, g.restMeters)).build()) } }

    override fun onGetTemplate(): Template = when (rit.fase) { Fase.UIT -> kies(); Fase.KIEZEN -> routes(); Fase.RIJDEN -> if (rit.gepauzeerd) bericht(tr("Gepauzeerd"), rit.doel?.naam, knop(tr("Hervatten")) { rit.hervat() }, knop(tr("Stop")) { rit.stop() }) else rijden(); Fase.MEERIJDEN -> meerijden(); Fase.ZOEKEN -> bericht(null); Fase.FOUT -> bericht(rit.fout)
        Fase.ER -> bericht(tr("Je bent er"), rit.doel?.naam, *listOfNotNull(if (rit.modus == "auto") knop(tr("Onthoud waar ik sta")) { rit.parkeer(); rit.zegBericht(tr("We onthouden waar je auto staat.")); rit.stop() } else null, knop(tr("Klaar")) { rit.stop() }).toTypedArray()) }

    private fun balk(vararg a: Action) = ActionStrip.Builder().apply { a.forEach(::addAction) }.build()
    private fun knop(t: String, f: () -> Unit) = Action.Builder().setTitle(t).setOnClickListener { f() }.build()
    /** Zonder rit: Thuis, Werk en waar je laatst heen reed. */
    private fun kies(): Template {
        val l = ItemList.Builder().setNoItemsMessage(tr("Kies Zoeken om een adres te vinden")); val bak = SpannableHier(); val navi = staat.navi; val n = grens(carContext, ConstraintManager.CONTENT_LIMIT_TYPE_PLACE_LIST, 6)
        fun regel(naam: String, onder: String?, q: Pair<Double, Double>?, klik: () -> Unit) { val m = if (q == null) null else staat.hier?.let { meters(it.first, it.second, q.first, q.second) }
            // zonder afstand keurt de bibliotheek een regel alleen goed als hij naar een volgend scherm leidt
            l.addItem(Row.Builder().setTitle(if (m != null) bak.met(naam, m) else naam).apply { onder?.let { addText(it) }; if (m == null) setBrowsable(true) }.setOnClickListener { klik() }.build()) }
        val eigen = listOfNotNull(navi.thuis, navi.werk); eigen.forEach { p -> regel(p.naam, null, p.lat to p.lon) { rit.begin(p) } }
        val rest = navi.favorieten + navi.recent.filterNot(navi::isFavoriet); val meer = navi.routes.isNotEmpty() || rest.size > n - eigen.size
        rest.take((n - eigen.size - if (meer) 1 else 0).coerceAtLeast(0)).forEach { p -> regel(p.naam, if (navi.isFavoriet(p)) tr("Favoriet") else null, p.lat to p.lon) { rit.begin(p) } }
        if (meer) regel(tr("Recent en opgeslagen"), null, null) { screenManager.push(bestemmingen()) }
        // twee knoppen mag, waarvan een met tekst
        return PlaceListNavigationTemplate.Builder().setTitle("Routevrij").setHeaderAction(Action.APP_ICON).setItemList(l.build()).setActionStrip(balk(knop(tr("Zoeken")) { screenManager.push(AutoZoek(carContext, staat)) }, icoon(R.drawable.ic_meerijden) { rit.meerijden() })).apply { if (niveau >= 4) setMapActionStrip(balk(icoon(R.drawable.ic_meldknop) { screenManager.push(melden()) }, icoon(R.drawable.ic_lagen) { screenManager.push(kaarten()) })) }.build()
    }
    private fun icoon(res: Int, f: () -> Unit) = Action.Builder().setIcon(plaatje(carContext, res)).setOnClickListener { f() }.build()
    private fun terug() { runCatching { screenManager.popToRoot() } }
    private fun bestemmingen() = AutoLijst(carContext, tr("Recent en opgeslagen")) { val navi = staat.navi
        navi.routes.map { r -> AutoRegel(r.naam, routeOnder(r)) { terug(); rit.begin(r.doel, r.tussen, r.modus) } } + (navi.favorieten + navi.recent.filterNot(navi::isFavoriet)).map { p -> AutoRegel(p.naam, if (navi.isFavoriet(p)) tr("Favoriet") else null) { terug(); rit.begin(p) } } }
    private fun melden() = AutoRooster(carContext, tr("Melden")) { rit.meldKeuzes.map { (w, t) -> AutoRegel(t, beeld = beeldVan(w)) { if (w == "limiet") screenManager.push(limieten()) else { terug(); rit.meld(w) } } } }
    private fun limieten() = AutoRooster(carContext, tr("Welke snelheid geldt hier?")) { listOf(30, 50, 60, 70, 80, 100, 120, 130).map { n -> AutoRegel("$n", bord = n) { terug(); rit.meld("limiet", n) } } }
    /** Normaal, 3D of satelliet. De uitleg bij het satellietbeeld lees je één keer op je telefoon, niet tijdens het rijden. */
    private fun kaarten() = AutoLijst(carContext, tr("Kaart")) { val k = staat.navi.keuzes; KaartSoort.ALLE.map { s -> AutoRegel(KaartSoort.naam(s), if (s == k.kaart) tr("Gekozen") else null) { terug(); if (s == KaartSoort.SATELLIET && !k.foto) toast(tr("Zet satelliet eerst één keer aan op je telefoon.")) else staat.kiesKaart(true, s) } } }
    private fun meer() = AutoLijst(carContext, tr("Je rit")) { listOfNotNull(AutoRegel(tr("Stop langs de route"), tr("Koffie, toilet, supermarkt of eten")) { screenManager.push(langs()) }, AutoRegel(tr("Tussenstop zoeken"), tr("Adres of plaats")) { screenManager.push(AutoZoek(carContext, staat, true)) },
        rit.via.firstOrNull()?.let { x -> AutoRegel(tr("Sla volgende stop over"), x.naam) { terug(); rit.slaOver() } }, AutoRegel(if (rit.stil) tr("Stem aan") else tr("Stem uit")) { rit.wisselStem(); terug() }, AutoRegel(if (rit.overzicht) tr("Terug naar de rit") else tr("Hele route")) { rit.overzicht = !rit.overzicht; terug() }) }
    private fun langs() = AutoLijst(carContext, tr("Langs de route")) { Rit.LANGS.map { (w, t) -> AutoRegel(t) { screenManager.push(gevonden(w, t)) } } }
    private fun gevonden(w: String, t: String): Screen { var l: List<LangsPlek>? = null; var fout = false; lateinit var s: Screen
        s = AutoLijst(carContext, t, tr("Niets gevonden langs je route")) { if (fout) listOf(AutoRegel(tr("Zoeken lukt nu niet")) { s.screenManager.pop() }) else l?.map { p -> AutoRegel(p.naam, langsOnder(p)) { terug(); rit.voegToe(Plek("langs", p.naam, p.lat, p.lon)) } } }
        lifecycleScope.launch { runCatching { rit.zoekLangs(w) }.onSuccess { l = it }.onFailure { if (it is kotlinx.coroutines.CancellationException) throw it; fout = true }; s.invalidate() }; return s }
    private class SpannableHier { fun met(t: String, m: Double): CharSequence = android.text.SpannableString("$t \u00b7  ").apply { setSpan(DistanceSpan.create(meet(m)), length - 1, length, android.text.Spanned.SPAN_INCLUSIVE_INCLUSIVE) } }
    private fun routes(): Template {
        val l = ItemList.Builder().setSelectedIndex(rit.keuze).setOnSelectedListener { rit.kies(it) }.setOnItemsVisibilityChangedListener { _, _ -> }
        fun kenmerk(r: NaviRoute) = listOfNotNull(r.kenmerk.ifEmpty { null }?.let { tr(it) }, if (r.tol) tr("bevat tol") else null, if (r.veer) tr("met veerpont") else null).joinToString(", ").replaceFirstChar { it.uppercase() }
        rit.routes.take(3).forEachIndexed { i, r -> val s = r.totaal
            val t = android.text.SpannableString("  \u00b7 ${if (r.via.isEmpty()) tr("Route %1", i + 1) else tr("Via %1", r.via)}").apply { setSpan(DurationSpan.create(s.toLong()), 0, 1, android.text.Spanned.SPAN_INCLUSIVE_INCLUSIVE) }
            l.addItem(Row.Builder().setTitle(t).addText(if (r.vertraging >= 60) tr("%1 min file", r.vertraging / 60) else tr("Geen files")).apply { kenmerk(r).takeIf { it.isNotEmpty() }?.let { addText(it) } }.build()) }
        return RoutePreviewNavigationTemplate.Builder().setTitle(rit.doel?.naam ?: tr("Route")).setHeaderAction(Action.BACK).setItemList(l.build()).setNavigateAction(knop(tr("Start")) { rit.start() }).build()
    }
    private fun bericht(t: String?, onder: String? = null, vararg knoppen: Action = arrayOf(knop(tr("Sluit")) { rit.stop() })): Template = NavigationTemplate.Builder().setActionStrip(balk(*knoppen)).apply { if (t == null) setNavigationInfo(RoutingInfo.Builder().setLoading(true).build()) else setNavigationInfo(MessageInfo.Builder(t).apply { onder?.let { setText(it) } }.build()) }.build()
    private fun meerijden(): Template { val m = rit.mee; val f = m?.flits; val x = m?.straks
        return NavigationTemplate.Builder().setBackgroundColor(PAARS).setActionStrip(balk(knop(tr("Melden")) { screenManager.push(melden()) }, knop(tr("Zoeken")) { screenManager.push(AutoZoek(carContext, staat)) }, knop(tr("Stop")) { rit.stop() }))
            .apply { if (niveau >= 2) setMapActionStrip(balk(icoon(R.drawable.ic_lagen) { screenManager.push(kaarten()) })) }
            .apply { val (kop, onder, b) = if (f != null) Triple(NaviTekst.flits(f.first.soort), tr("Over %1", NaviTekst.afstand(f.second)), f.first.soort) else if (x != null) Triple(NaviTekst.melding(x.first), tr("Over %1", NaviTekst.afstand(x.second)), x.first.soort) else return@apply
                setNavigationInfo(MessageInfo.Builder(kop).setText(onder).setImage(plaatje(carContext, beeldVan(b))).build()) }.build() }

    private fun stap(g: Voortgang): Step {
        stapBeeld?.takeIf { stappen?.first === g && stappen?.second == g.stap }?.let { return it }
        val s = g.huidig; val b = Step.Builder(if (s.sub.isEmpty()) s.kop else "${s.kop}, ${s.sub}").setManeuver(Maneuver.Builder(manoeuvre(s)).apply { if (s.soort == "rotonde") setRoundaboutExitNumber(maxOf(1, s.rotonde)) }.setIcon(beeld(teken(128, 128) { DrawScopeStap(s, this, Color.White, Limoen) })).build())
        s.stroken?.let { l ->
            l.forEach { x -> b.addLane(Lane.Builder().apply { x.p.forEach { p -> addDirection(LaneDirection.create(richting(p), x.g && (x.p.size == 1 || (x.k ?: x.p.first()) == p))) } }.build()) }
            b.setLanesImage(beeld(teken(l.size * 74, 74) { l.forEachIndexed { i, x -> val deze = this; with(deze.drawContext.canvas) { save(); translate(i * 74f + 13, 13f) }; x.p.forEach { p -> drawPath(pijlPad(p, 48f), if (x.g) Limoen else Color(0x80FFFFFF), style = androidx.compose.ui.graphics.drawscope.Stroke(6.5f, cap = androidx.compose.ui.graphics.StrokeCap.Round, join = androidx.compose.ui.graphics.StrokeJoin.Round)) }; drawContext.canvas.restore() } }))
        }
        return b.build().also { stapBeeld = it; stappen = g to g.stap }
    }
    private fun richting(p: String) = when (p) { "licht_rechts" -> LaneDirection.SHAPE_SLIGHT_RIGHT; "rechts" -> LaneDirection.SHAPE_NORMAL_RIGHT; "scherp_rechts" -> LaneDirection.SHAPE_SHARP_RIGHT; "licht_links" -> LaneDirection.SHAPE_SLIGHT_LEFT; "links" -> LaneDirection.SHAPE_NORMAL_LEFT; "scherp_links" -> LaneDirection.SHAPE_SHARP_LEFT; "keer" -> LaneDirection.SHAPE_U_TURN_LEFT; else -> LaneDirection.SHAPE_STRAIGHT }
    private fun manoeuvre(s: NaviStap): Int { val r = "rechts" in s.pijl; val l = "links" in s.pijl
        return when (s.soort) { "rotonde" -> Maneuver.TYPE_ROUNDABOUT_ENTER_AND_EXIT_CCW; "aankomst", "stop" -> Maneuver.TYPE_DESTINATION; "vertrek" -> Maneuver.TYPE_DEPART; "afrit" -> if (l) Maneuver.TYPE_OFF_RAMP_SLIGHT_LEFT else Maneuver.TYPE_OFF_RAMP_SLIGHT_RIGHT; "oprit" -> if (l) Maneuver.TYPE_ON_RAMP_SLIGHT_LEFT else Maneuver.TYPE_ON_RAMP_SLIGHT_RIGHT
            "aanhouden" -> if (l) Maneuver.TYPE_KEEP_LEFT else if (r) Maneuver.TYPE_KEEP_RIGHT else Maneuver.TYPE_STRAIGHT; "invoegen" -> Maneuver.TYPE_MERGE_SIDE_UNSPECIFIED
            else -> when (s.pijl) { "licht_rechts" -> Maneuver.TYPE_TURN_SLIGHT_RIGHT; "rechts" -> Maneuver.TYPE_TURN_NORMAL_RIGHT; "scherp_rechts" -> Maneuver.TYPE_TURN_SHARP_RIGHT; "licht_links" -> Maneuver.TYPE_TURN_SLIGHT_LEFT; "links" -> Maneuver.TYPE_TURN_NORMAL_LEFT; "scherp_links" -> Maneuver.TYPE_TURN_SHARP_LEFT; "keer" -> Maneuver.TYPE_U_TURN_LEFT; else -> Maneuver.TYPE_STRAIGHT } } }
    private fun rijden(): Template {
        val g = rit.v ?: return bericht(null); val info = if (rit.zoekt) RoutingInfo.Builder().setLoading(true).build() else RoutingInfo.Builder().setCurrentStep(stap(g), meet(g.totStap)).build()
        return NavigationTemplate.Builder().setNavigationInfo(info).setDestinationTravelEstimate(duurNaar(rit.restSeconden, g.restMeters)).setBackgroundColor(PAARS)
            // hooguit vier knoppen; op de kaart zelf alleen iconen
            .setActionStrip(balk(knop(tr("Melden")) { screenManager.push(melden()) }, knop(tr("Meer")) { screenManager.push(meer()) }, knop(tr("Stop")) { rit.stop() }))
            .apply { if (niveau >= 2) setMapActionStrip(balk(icoon(if (rit.stil) R.drawable.ic_stem_uit else R.drawable.ic_stem) { rit.wisselStem() }, icoon(if (rit.overzicht) R.drawable.ic_meerijden else R.drawable.ic_overzicht) { rit.overzicht = !rit.overzicht }, icoon(R.drawable.ic_lagen) { screenManager.push(kaarten()) })) }.build()
    }
    private companion object { val PAARS = CarColor.createCustom(0xFF44209A.toInt(), 0xFF44209A.toInt()) }
}

private class AutoZoek(c: CarContext, private val staat: Staat, private val stop: Boolean = false) : Screen(c) {
    private var l: List<Adres>? = null; private var taak: kotlinx.coroutines.Job? = null
    private fun zoek(t: String) { taak?.cancel(); if (t.length < 3) { l = null; invalidate(); return }; taak = lifecycleScope.launch { delay(400); l = zoekOveral(t, staat.hier?.let { Punt(it.first, it.second) }); invalidate() } }
    override fun onGetTemplate(): Template = SearchTemplate.Builder(object : SearchTemplate.SearchCallback { override fun onSearchTextChanged(t: String) = zoek(t); override fun onSearchSubmitted(t: String) = zoek(t) }).setHeaderAction(Action.BACK).setSearchHint(tr("Adres of plaats")).setShowKeyboardByDefault(true)
        .setItemList(ItemList.Builder().setNoItemsMessage(if (l == null) tr("Zoek waar je heen wilt") else tr("Niets gevonden")).apply { l.orEmpty().take(6).forEach { a -> addItem(Row.Builder().setTitle(a.naam).setOnClickListener { screenManager.popToRoot(); val p = Plek("adres", a.naam, a.lat, a.lon); if (stop) staat.rit.voegToe(p) else staat.rit.begin(p) }.build()) } }.build()).build()
}
