package app.lrvdlinden.routevrij

import android.Manifest
import android.view.WindowManager
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.DirectionsWalk
import androidx.compose.material.icons.automirrored.outlined.VolumeOff
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import androidx.compose.material.icons.outlined.*
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.util.Locale
import kotlin.math.cos
import kotlin.math.sin

private val DiepPaars = Color(0xFF44209A)
fun beeldVan(soort: String) = when (soort) { "file" -> R.drawable.verkeer_file; "ongeval" -> R.drawable.verkeer_ongeval; "pech" -> R.drawable.verkeer_pech; "werk" -> R.drawable.verkeer_werk; "dicht" -> R.drawable.verkeer_dicht; "kruis" -> R.drawable.verkeer_kruis; "brug" -> R.drawable.verkeer_brug; "zicht" -> R.drawable.verkeer_zicht; "glad" -> R.drawable.verkeer_glad; "hulpdienst" -> R.drawable.verkeer_hulpdienst
    "flitspaal" -> R.drawable.verkeer_flitspaal; "roodlicht" -> R.drawable.verkeer_roodlicht; "traject" -> R.drawable.verkeer_traject; "flitser" -> R.drawable.verkeer_flitser; "dier" -> R.drawable.verkeer_dier; "persoon" -> R.drawable.verkeer_persoon; "spookrijder" -> R.drawable.verkeer_spookrijder; "wegdek" -> R.drawable.verkeer_wegdek; "verkeerscamera" -> R.drawable.verkeer_verkeerscamera; "limiet" -> R.drawable.verkeer_limiet; else -> R.drawable.verkeer_obstakel }

/** Navigeren: route kiezen, rijden, aankomen, of meerijden zonder route. */
@Composable fun RitScherm(staat: Staat, s: Stand, kaart: @Composable (Modifier, IntArray, Int, (Boolean) -> Unit) -> Unit = { m, r, t, l -> RitKaartBeeld(staat.rit, m, r, t, l) }) {
    val rit = staat.rit; val breed = LocalConfiguration.current.screenWidthDp > 600; val d = LocalDensity.current; val volgt = rit.fase == Fase.RIJDEN || rit.fase == Fase.MEERIJDEN
    var boven by remember { mutableIntStateOf(0) }; var onder by remember { mutableIntStateOf(0) }; var los by remember { mutableStateOf(false) }; var terug by remember { mutableIntStateOf(0) }; var blad by remember { mutableStateOf("") }
    BackHandler { if (volgt) { if (los || rit.overzicht) { rit.overzicht = false; terug++ } } else rit.stop() }
    (LocalContext.current as? android.app.Activity)?.window?.let { w -> val wakker = rit.onderweg; DisposableEffect(wakker) { if (wakker) w.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); onDispose { w.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) } } }
    val marge = with(d) { 40.dp.roundToPx() }
    Box(Modifier.fillMaxSize().background(K.grond)) {
        kaart(Modifier.fillMaxSize(), if (breed) intArrayOf(with(d) { 440.dp.roundToPx() }, marge, marge, marge) else intArrayOf(marge, boven + marge, marge, onder + marge), terug) { los = it }
        // tijdens het rijden is alle tekst al groot; nog verder vergroten zou de kaart en de knoppen wegdrukken
        val tekst = androidx.compose.ui.unit.Density(d.density, if (volgt) minOf(d.fontScale, 1.2f) else d.fontScale); val laag = LocalConfiguration.current.screenHeightDp < 680 && !breed
        CompositionLocalProvider(LocalDensity provides tekst) {
        Column(Modifier.fillMaxHeight().then(if (breed) Modifier.width(420.dp).padding(horizontal = 14.dp) else Modifier.fillMaxWidth()).statusBarsPadding(), Arrangement.spacedBy(10.dp)) {
            // het paneel onderaan krijgt altijd zijn ruimte, zodat Stop in beeld blijft
            Box(Modifier.weight(1f)) {
            Box(Modifier.onSizeChanged { boven = it.height }.padding(horizontal = if (breed) 0.dp else 12.dp).padding(top = 8.dp)) { when (rit.fase) { Fase.RIJDEN -> if (rit.gepauzeerd) Pauze(rit) else Kop(rit); Fase.MEERIJDEN -> MeeKop(rit); Fase.ER -> Aangekomen(rit); else -> {} } }
            Column(Modifier.align(Alignment.BottomStart), Arrangement.spacedBy(10.dp)) {
                if (volgt && !breed) RijKnoppen(rit, los, laag, { blad = "melden" }) { rit.overzicht = false; terug++ }
                if (rit.bezig) Mededeling(rit, breed)
            } }
            Column(Modifier.onSizeChanged { onder = it.height }.shadow(18.dp, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)).background(K.vlak, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)).navigationBarsPadding().padding(18.dp), Arrangement.spacedBy(13.dp)) { Onderkant(staat, s, rit) { blad = it } }
        }
        if (volgt && breed) Box(Modifier.align(Alignment.BottomEnd).navigationBarsPadding().padding(start = 436.dp, bottom = 16.dp)) { RijKnoppen(rit, los, false, { blad = "melden" }) { rit.overzicht = false; terug++ } }
    } }
    val weg = { blad = "" }
    when (blad) {
        "melden" -> Blad(weg) { MeldInhoud(rit.meldKeuzes, weg) { w, n -> weg(); rit.meld(w, n) } }
        "menu" -> Blad(weg) { MenuInhoud(rit) { blad = it; if (it == "instellingen") { weg(); staat.naviPagina = true } } }
        "stops" -> Blad(weg) { StopsInhoud(rit.via, rit.doel?.naam.orEmpty(), false, rit::zetTussen, { rit.voegToe(Plek("adres", it.naam, it.lat, it.lon)) }, weg) }
        "langs" -> Blad(weg) { LangsInhoud(rit) { weg(); rit.voegToe(it) } }
        "garages" -> { LaunchedEffect(Unit) { rit.haalGarages() }; Blad(weg) { Groot(tr("Parkeergarages"), maat = 28); val g = rit.garages; if (g == null) Klein(tr("Garages zoeken")) else if (g.isEmpty()) Klein(tr("Geen parkeergarage gevonden binnen 1500 meter van je bestemming.")) else GarageLijst(g) { weg(); rit.naarGarage(it) } } }
        "vertrek" -> { val c = LocalContext.current; val mag = metMeldingen(); val reis = reisDuur(rit); Blad(weg) { VertrekInhoud(rit.vertrek, reis, rit.doel?.naam.orEmpty(), rit::zetVertrek) { v -> mag { rit.doel?.let { d -> Herinnering.zet(c, Gepland(d, rit.via, rit.modus, v.vertrek(reis), v.er(reis))); rit.zegBericht(tr("We herinneren je om %1", klokTijd(v.vertrek(reis) - Vertrek.VOORAF))); weg() } } } } }
        "opslaan" -> NaamVraag(tr("Route opslaan"), rit.doel?.naam.orEmpty(), weg) { n -> rit.doel?.let { rit.navi.bewaarRoute(n, it, rit.via, rit.modus) }; weg(); rit.zegBericht(tr("Route opgeslagen")) }
    }
}
/** Hoe lang de route duurt die je nu bekijkt. */
fun reisDuur(rit: Rit): Int = rit.routes.getOrNull(rit.keuze)?.totaal ?: 0

/** "Is dit er nog?" en korte berichten, boven het paneel. */
@Composable private fun Mededeling(rit: Rit, breed: Boolean) { val x = rit.bevestig; val m = Modifier.padding(horizontal = if (breed) 0.dp else 12.dp)
    if (x != null) Row(m.fillMaxWidth().shadow(12.dp, RoundedCornerShape(24.dp)).background(K.vlak, RoundedCornerShape(24.dp)).semantics { liveRegion = LiveRegionMode.Polite }.padding(12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
        Image(painterResource(beeldVan(x.vraag.soort)), null, Modifier.size(42.dp)); Column(Modifier.weight(1f)) { Text(tr("Is dit er nog?"), fontWeight = FontWeight.Bold, fontSize = 18.sp); Klein(x.vraag.tekst) }
        Knop(tr("Nee"), Modifier.widthIn(min = 64.dp), stil = true) { rit.antwoord(false) }; Knop(tr("Ja"), Modifier.widthIn(min = 64.dp)) { rit.antwoord(true) } }
    else rit.bericht?.let { Bericht(it, m) } }
@Composable fun Bericht(t: String, m: Modifier = Modifier) = Row(m.shadow(10.dp, RoundedCornerShape(20.dp)).background(if (K.donker) Color(0xFF352B52) else Inkt, RoundedCornerShape(20.dp)).semantics { liveRegion = LiveRegionMode.Polite }.padding(16.dp, 12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) { Text(t, color = Color.White, fontWeight = FontWeight.SemiBold) }

@Composable private fun Kaartje(inhoud: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth().shadow(16.dp, RoundedCornerShape(28.dp)).background(DiepPaars, RoundedCornerShape(28.dp)).padding(18.dp), Arrangement.spacedBy(14.dp), content = inhoud)
@Composable private fun Wit(t: String, maat: Int, zwaar: FontWeight = FontWeight.SemiBold, m: Modifier = Modifier) = Text(t, m, Color.White, fontSize = maat.sp, lineHeight = (maat * 1.25f).sp, fontWeight = zwaar)

@Composable private fun Kop(rit: Rit) {
    val g = rit.v ?: return; rit.tik       // opnieuw tekenen bij elke gps-plek
    val x = g.straks; val k = rit.navi.keuzes; val f = g.flits; val kruis = x?.takeIf { it.soort == "kruis" && it.stroken != null && it.op - g.op < minOf(1500.0, g.totStap) }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (rit.zoekt) Kaartje { Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) { CircularProgressIndicator(Modifier.size(26.dp), Color.White, 3.dp); Wit(tr("Nieuwe route zoeken"), 20) } }
        else if (kruis != null) Kaartje {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) { Image(painterResource(R.drawable.verkeer_kruis), null, Modifier.size(60.dp)); Column { Groot(NaviTekst.afstand(kruis.op - g.op), maat = 36, kleur = Color.White); Wit(NaviTekst.kruis(kruis.stroken!!), 20) } }
            KruisBalk(kruis.stroken!!)
        } else { val s = g.huidig
            Kaartje {
                Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    StapPijl(s, Modifier.size(60.dp))
                    Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Groot(NaviTekst.afstand(g.totStap), maat = 36, kleur = Color.White); Wit(if (g.totStap > 4000 && s.soort != "aankomst") tr("Blijf op deze weg") else s.kop, 20)
                        if (s.sub.isNotEmpty() || s.bord != null) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) { (s.bord ?: s.weg.takeIf { it.isNotEmpty() && it != s.sub })?.let { Schild(it) }; Wit(s.sub, 17) }
                    }
                }
                s.stroken?.takeIf { g.totStap < 2500 }?.let { StrokenBalk(it) }
            }
        }
        // op een liggende telefoon past er onder de rijstroken niets meer
        val na = g.daarna; val hoog = LocalConfiguration.current.screenHeightDp; val vol = hoog < 480 && !rit.zoekt && (kruis != null || g.huidig.stroken != null && g.totStap < 2500)
        g.traject?.let { TrajectBalk(it, g.gemiddeld, (g.op - it.op) / maxOf(1, it.lengte)) }
        val b = g.bord?.takeIf { f == null && kruis == null && !vol && !rit.zoekt && (hoog >= 680 || g.traject == null && rit.bevestig == null) }; if (b != null) { if (hoog < 680) BordRegel(b, b.op - g.op) else BordKaart(b, b.op - g.op, g.route.rij(b, g.spoor)) }
        if (f != null) FlitsKaart(f, f.op - g.op)
        else if (b != null && hoog < 760) {}
        else if (vol || (g.traject != null || rit.bevestig != null) && hoog < 680) {}      // past er niet meer bij
        else if (na != null && g.totStap < 600 && g.huidig.m < 400 && na.soort != "aankomst") Hap { Text(tr("Daarna"), color = K.grijs, fontWeight = FontWeight.SemiBold, fontSize = 15.sp); StapPijl(na, Modifier.size(24.dp), K.tekst, K.accent); Text(na.kop, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 1) }
        else if (x != null && kruis == null) Hap { Image(painterResource(beeldVan(x.soort)), null, Modifier.size(30.dp)); Text(if (x.op > g.op && x.soort != "hulpdienst") tr("%1, over %2", NaviTekst.melding(x), NaviTekst.afstand(x.op - g.op)) else NaviTekst.melding(x), fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 2) }
    }
}
/** Flitspaal, roodlichtcamera of snelheidscontrole die eraan komt, met de maximumsnelheid. */
@Composable private fun FlitsKaart(f: NaviFlits, d: Double) = Row(Modifier.fillMaxWidth().shadow(10.dp, RoundedCornerShape(24.dp)).background(K.vlak, RoundedCornerShape(24.dp)).semantics(mergeDescendants = true) {}.padding(12.dp, 10.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
    Image(painterResource(beeldVan(f.soort)), null, Modifier.size(50.dp)); Column(Modifier.weight(1f)) { Groot(NaviTekst.afstand(d), maat = 26); Text(NaviTekst.flits(f.soort), fontWeight = FontWeight.SemiBold) }; if (f.limiet > 0) Limiet(f.limiet, 52) }
@Composable private fun Limiet(l: Int, maat: Int) = Box(Modifier.size(maat.dp).background(Color.White, CircleShape).border((maat / 9).dp, Color(0xFFD3242C), CircleShape).semantics { contentDescription = tr("Maximumsnelheid %1", l) }, Alignment.Center) { Text("$l", Modifier.clearAndSetSemantics {}, Color.Black, fontSize = with(LocalDensity.current) { (maat * .35f).dp.toSp() }, fontWeight = FontWeight.Bold) }
/** Je gemiddelde over het hele traject; oranje als het boven de limiet ligt. */
@Composable private fun TrajectBalk(t: NaviFlits, gem: Double?, deel: Double) { val fout = gem != null && t.limiet > 0 && Math.round(gem) > t.limiet; val vlak = if (fout) K.bezetVlak else K.vlak; val kleur = if (fout) K.bezetTekst else K.tekst
    Column(Modifier.fillMaxWidth().shadow(10.dp, RoundedCornerShape(24.dp)).background(vlak, RoundedCornerShape(24.dp)).semantics(mergeDescendants = true) {}.padding(14.dp, 10.dp), Arrangement.spacedBy(8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { Column(Modifier.weight(1f)) { Text(tr("Trajectcontrole"), color = if (fout) K.bezetKlein else K.grijs, fontWeight = FontWeight.SemiBold, fontSize = 15.sp); Groot(if (gem == null) tr("Gemiddelde meten") else tr("Gemiddeld %1", Math.round(gem)), maat = 25, kleur = kleur) }; if (t.limiet > 0) Limiet(t.limiet, 52) }
        Box(Modifier.fillMaxWidth().height(7.dp).clip(CircleShape).background(K.lijn)) { Box(Modifier.fillMaxWidth(deel.coerceIn(0.0, 1.0).toFloat()).fillMaxHeight().background(if (fout) K.bezetTekst else K.accent, CircleShape)) } } }
@Composable private fun Pauze(rit: Rit) = Kaartje { Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) { Box(Modifier.size(60.dp).background(Limoen, RoundedCornerShape(20.dp)), Alignment.Center) { Icon(Icons.Outlined.Pause, null, Modifier.size(36.dp), Inkt) }; Column { Groot(tr("Gepauzeerd"), maat = 32, kleur = Color.White); Wit(tr("Naar %1", rit.doel?.naam.orEmpty()), 17) } } }
@Composable private fun MeeKop(rit: Rit) { val m = rit.mee ?: return; rit.tik; val f = m.flits; val x = m.straks; val t = m.traject
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (t != null) TrajectBalk(t, m.gemiddeld, 0.0)
        if (f != null) FlitsKaart(f.first, f.second)
        m.bord?.let { (b, d) -> if (f == null) { if (LocalConfiguration.current.screenHeightDp < 680) BordRegel(b, d) else BordKaart(b, d) } }
        if (x != null) Row(Modifier.fillMaxWidth().shadow(10.dp, RoundedCornerShape(24.dp)).background(K.vlak, RoundedCornerShape(24.dp)).semantics(mergeDescendants = true) {}.padding(12.dp, 10.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Image(painterResource(beeldVan(x.first.soort)), null, Modifier.size(50.dp)); Column { Groot(NaviTekst.afstand(x.second), maat = 26); Text(NaviTekst.melding(x.first), fontWeight = FontWeight.SemiBold) } } } }
@Composable private fun MenuInhoud(rit: Rit, kies: (String) -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) { Groot(tr("Jouw rit"), maat = 28)
    Vlak(ruimte = 6.dp) {
        if (rit.fase == Fase.RIJDEN) { Regel(Icons.Outlined.AddLocationAlt, if (rit.via.isEmpty()) tr("Stop toevoegen") else tr("Stops wijzigen"), if (rit.via.isEmpty()) tr("Een adres onderweg") else tr("%1 op je route", rit.via.size)) { kies("stops") }
            Regel(Icons.Outlined.LocalCafe, tr("Langs de route"), tr("Koffie, toilet, supermarkt of eten")) { kies("langs") }
            rit.via.firstOrNull()?.let { n -> Regel(Icons.Outlined.SkipNext, tr("Sla volgende stop over"), n.naam) { rit.slaOver(); kies("") } }
            if (rit.modus == "auto") Regel(Icons.Outlined.LocalParking, tr("Parkeergarages"), tr("Bij je bestemming, met vrije plekken")) { kies("garages") } }
        Regel(if (rit.stil) Icons.AutoMirrored.Outlined.VolumeUp else Icons.AutoMirrored.Outlined.VolumeOff, if (rit.stil) tr("Stem aan") else tr("Stem uit")) { rit.wisselStem(); kies("") }
        if (rit.fase == Fase.RIJDEN) Regel(Icons.Outlined.Map, tr("Hele route")) { rit.overzicht = true; kies("") }
        Regel(Icons.Outlined.Signpost, tr("Waar ben ik?"), tr("Het hectometerpaaltje bij je, voor pech of nood")) { kies(""); rit.waar = true }
        Regel(Icons.Outlined.Settings, tr("Instellingen voor navigatie")) { kies("instellingen") } } }

@Composable private fun Hap(inhoud: @Composable RowScope.() -> Unit) = Row(Modifier.shadow(8.dp, RoundedCornerShape(22.dp)).background(K.vlak, RoundedCornerShape(22.dp)).padding(start = 8.dp, end = 14.dp, top = 6.dp, bottom = 6.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically, content = inhoud)
@Composable private fun Aangekomen(rit: Rit) = Kaartje { val laag = LocalConfiguration.current.screenHeightDp < 480
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) { Box(Modifier.size(if (laag) 68.dp else 92.dp).background(Color.White, RoundedCornerShape(if (laag) 20.dp else 26.dp)), Alignment.Center) { FinishVlag(Modifier.size(if (laag) 54.dp else 76.dp)) }; Column(Modifier.weight(1f)) { Groot(tr("Je bent er"), maat = 34, kleur = Color.White); Wit(rit.doel?.naam.orEmpty(), 18) } }
    rit.aankomstVan?.let { a -> if (laag || LocalDensity.current.fontScale > 1.25f) Wit(tr("%1 reistijd, %2, gemiddeld %3 km/u", NaviTekst.duur(a.seconden), NaviTekst.afstand(a.meters), a.gemiddeld), 15) else Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { listOf(NaviTekst.duur(a.seconden) to tr("reistijd"), NaviTekst.afstand(a.meters) to tr("afstand"), tr("%1 km/u", a.gemiddeld) to tr("gemiddeld")).forEach { (g, k) ->
        Column(Modifier.weight(1f).background(Color(0x24FFFFFF), RoundedCornerShape(16.dp)).semantics(mergeDescendants = true) {}.padding(10.dp, 9.dp)) { Groot(g, maat = 18, kleur = Color.White, regels = 1); Text(k, color = Color(0xFFD9CDF6), fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold, maxLines = 1) } } } }
}
/** De finishvlag wappert zacht; staat stil als animaties op het toestel uit staan. */
@Composable fun FinishVlag(m: Modifier) { val c = LocalContext.current; val stil = remember { android.provider.Settings.Global.getFloat(c.contentResolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    var golf by remember { mutableDoubleStateOf(0.0) }; if (!stil) LaunchedEffect(Unit) { while (true) withFrameMillis { golf = it % 3_600_000 / 1000.0 * 2.6 } }
    androidx.compose.foundation.Canvas(m) { drawIntoCanvas { RitBeeld.vlag(it.nativeCanvas, size.width, size.height, golf) } } }

@Composable fun Schild(weg: String) { val k = weg.uppercase(); val geel = k.startsWith("N"); Text(weg, Modifier.background(if (k.startsWith("E")) Color(0xFF1E7A46) else if (geel) Color(0xFFFFD43B) else Color(0xFFC8202B), RoundedCornerShape(6.dp)).padding(horizontal = 7.dp, vertical = 1.dp), if (geel) Color.Black else Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1) }

/** Pijl voor een afslag of rijstrook, op een vlak van 1 bij 1. */
fun pijlPad(soort: String, w: Float): Path { val sp = "links" in soort; fun x(v: Float) = (if (sp) 1 - v else v) * w
    fun y(v: Float) = v * w
    return Path().apply { fun m(a: Float, b: Float) = moveTo(x(a), y(b))
        fun l(a: Float, b: Float) = lineTo(x(a), y(b))
        when (soort) {
            "licht_rechts", "licht_links" -> { m(.34f, .9f); l(.34f, .58f); l(.72f, .2f); m(.4f, .17f); l(.75f, .17f); l(.75f, .52f) }
            "rechts", "links" -> { m(.24f, .9f); l(.24f, .52f); quadraticTo(x(.24f), y(.38f), x(.38f), y(.38f)); l(.82f, .38f); m(.6f, .14f); l(.84f, .38f); l(.6f, .62f) }
            "scherp_rechts", "scherp_links" -> { m(.28f, .9f); l(.28f, .22f); l(.72f, .72f); m(.74f, .4f); l(.74f, .75f); l(.39f, .75f) }
            "keer" -> { m(.74f, .9f); l(.74f, .38f); arcTo(Rect(Offset(.52f * w, .38f * w), .22f * w), 0f, -180f, false); l(.3f, .68f); m(.12f, .5f); l(.3f, .7f); l(.48f, .5f) }
            else -> { m(.5f, .9f); l(.5f, .14f); m(.22f, .42f); l(.5f, .13f); l(.78f, .42f) } } } }
/** Rotonde van bovenaf, tegen de klok in, tot de afslag die je neemt. */
fun rotondePad(soort: String, w: Float): Path { val h = mapOf("rechts" to 0f, "licht_rechts" to -45f, "scherp_rechts" to 40f, "recht" to -90f, "licht_links" to -135f, "links" to -180f, "scherp_links" to -220f, "keer" to -255f)[soort] ?: -90f; val e = Math.toRadians(h.toDouble()); val c = Offset(.5f * w, .46f * w); val r = .21f * w
    return Path().apply { moveTo(c.x, .96f * w); lineTo(c.x, c.y + r); arcTo(Rect(c, r), 90f, h - 90f, false); val t = Offset(c.x + .46f * w * cos(e).toFloat(), c.y + .46f * w * sin(e).toFloat()); lineTo(t.x, t.y)
        moveTo(t.x + .17f * w * cos(e + 2.4).toFloat(), t.y + .17f * w * sin(e + 2.4).toFloat()); lineTo(t.x, t.y); lineTo(t.x + .17f * w * cos(e - 2.4).toFloat(), t.y + .17f * w * sin(e - 2.4).toFloat()) } }
fun DrawScopeStap(s: NaviStap, c: androidx.compose.ui.graphics.drawscope.DrawScope, kleur: Color, accent: Color) = with(c) { val w = size.minDimension; val dik = Stroke(w * .115f, cap = StrokeCap.Round, join = StrokeJoin.Round)
    when (s.soort) {
        "rotonde" -> { drawCircle(kleur.copy(alpha = .35f), w * .21f, Offset(w * .5f, w * .46f), style = Stroke(w * .115f)); drawPath(rotondePad(s.pijl, w), accent, style = dik) }
        "stop" -> { drawCircle(accent, w * .33f, Offset(w * .5f, w * .5f), style = Stroke(w * .115f)); drawCircle(accent, w * .12f, Offset(w * .5f, w * .5f)) }
        "aankomst" -> drawIntoCanvas { RitBeeld.vlag(it.nativeCanvas, w, w) }
        "afrit" -> { val x = w * (if ("links" in s.pijl) .66f else .34f); drawLine(kleur.copy(alpha = .4f), Offset(x, w * .12f), Offset(x, w * .88f), w * .115f, StrokeCap.Round); drawPath(pijlPad(s.pijl, w), accent, style = dik) }
        else -> drawPath(pijlPad(s.pijl, w), kleur, style = dik) } }
@Composable fun StapPijl(s: NaviStap, m: Modifier, kleur: Color = Color.White, accent: Color = Limoen) = androidx.compose.foundation.Canvas(m) { DrawScopeStap(s, this, kleur, accent) }

@Composable fun StrokenBalk(l: List<NaviStrook>) = Row(Modifier.clearAndSetSemantics { contentDescription = NaviTekst.stroken(l) ?: tr("Alle rijstroken goed") }, Arrangement.spacedBy(6.dp)) {
    l.forEach { x -> Box(Modifier.weight(1f, false).widthIn(max = 96.dp).fillMaxWidth().height(50.dp).background(if (x.g) Limoen else Color(0x24FFFFFF), RoundedCornerShape(12.dp)), Alignment.Center) {
        androidx.compose.foundation.Canvas(Modifier.size(31.dp)) { x.p.forEach { p -> val deze = x.p.size == 1 || (x.k ?: x.p.first()) == p; drawPath(pijlPad(p, size.minDimension), if (x.g) Inkt.copy(alpha = if (deze) 1f else .28f) else Color(0xB3FFFFFF), style = Stroke(3.8.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)) } } } } }
@Composable private fun KruisBalk(l: List<String>) = Row(Modifier.clearAndSetSemantics {}, Arrangement.spacedBy(6.dp)) {
    l.forEach { x -> Box(Modifier.weight(1f, false).widthIn(max = 96.dp).fillMaxWidth().height(50.dp).background(if (x == "x") Color(0xFFFFE1DD) else Limoen, RoundedCornerShape(12.dp)), Alignment.Center) {
        if (x == "x") Icon(Icons.Rounded.Close, null, Modifier.size(34.dp), Color(0xFFC3261C)) else if (x.isNotEmpty()) Text(x, color = Inkt, fontSize = 21.sp, fontWeight = FontWeight.Bold) else androidx.compose.foundation.Canvas(Modifier.size(30.dp)) { drawPath(pijlPad("recht", size.minDimension), Inkt, style = Stroke(3.8.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)) } } } }

@Composable private fun RijKnoppen(rit: Rit, los: Boolean, laag: Boolean, melden: () -> Unit, terug: () -> Unit) {
    val g = rit.v; val m = rit.mee; if (g == null && m == null) return; rit.tik; val l = g?.limiet?.takeIf { it < 999 }; val kmu = g?.kmu ?: m!!.kmu; val hard = l != null && rit.navi.keuzes.teHard && kmu > l + 5
    Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp), verticalAlignment = Alignment.Bottom) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (rit.navi.keuzes.palen && !rit.gepauzeerd && LocalConfiguration.current.screenHeightDp >= 680) rit.hecto?.let { PaalKnop(it) { rit.waar = true } }
        if (rit.modus == "auto" && !rit.gepauzeerd) Row(Modifier.shadow(10.dp, CircleShape).background(if (hard) K.bezetVlak else K.vlak, CircleShape).padding(5.dp).semantics(mergeDescendants = true) { if (hard) stateDescription = tr("Je rijdt te hard") }, verticalAlignment = Alignment.CenterVertically) {
            if (l != null) Limiet(l, 54)
            Column(Modifier.padding(start = if (l != null) 10.dp else 16.dp, end = 14.dp, top = 4.dp, bottom = 4.dp)) { Groot("${Math.round(kmu)}", maat = 24, kleur = if (hard) K.bezetTekst else K.tekst); Text(tr("km/u"), color = if (hard) K.bezetKlein else K.grijs, fontSize = 13.sp, lineHeight = 15.sp, fontWeight = FontWeight.SemiBold) }
        }
        }
        Spacer(Modifier.weight(1f))
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            // op een laag scherm staan stem en hele route in het menu
            if (!rit.gepauzeerd && !laag) { val staat = app(LocalContext.current).staat; KaartKeuze(rit.navi.keuzes.kaart) { staat.kiesKaart(true, it) } }
            if (!rit.gepauzeerd && !laag) GlasKnop(if (rit.stil) Icons.AutoMirrored.Outlined.VolumeOff else Icons.AutoMirrored.Outlined.VolumeUp, if (rit.stil) tr("Stem aan") else tr("Stem uit")) { rit.wisselStem() }
            if (los || rit.overzicht) GlasKnop(Icons.Outlined.Navigation, if (g == null) tr("Terug naar waar je bent") else tr("Terug naar de rit"), actief = true, klik = terug) else if (g != null && !rit.gepauzeerd && !laag) GlasKnop(Icons.Outlined.Map, tr("Hele route")) { rit.overzicht = true }
            if (!rit.gepauzeerd && rit.modus == "auto") Row(Modifier.shadow(12.dp, CircleShape).background(Oranje, CircleShape).clip(CircleShape).clickable(role = Role.Button, onClick = melden).heightIn(min = 58.dp).padding(horizontal = 20.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) { Icon(Icons.Outlined.Campaign, null, Modifier.size(26.dp), Inkt); Text(tr("Melden"), color = Inkt, fontWeight = FontWeight.Bold, fontSize = 17.sp) }
        }
    }
}

@Composable private fun Onderkant(staat: Staat, s: Stand, rit: Rit, blad: (String) -> Unit) {
    val opnieuw = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { rit.opnieuw() }
    when (rit.fase) {
        Fase.ZOEKEN -> Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) { CircularProgressIndicator(Modifier.size(26.dp), K.accent, 3.dp); Text(tr("Route zoeken"), Modifier.weight(1f), fontWeight = FontWeight.Bold); Sluit(rit) }
        Fase.FOUT -> { Text(rit.fout, fontWeight = FontWeight.SemiBold); Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { Knop(tr("Opnieuw"), Modifier.weight(1f)) { if (staat.magLocatie()) rit.opnieuw() else opnieuw.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)) }; Knop(tr("Sluit"), Modifier.weight(1f), stil = true) { rit.stop() } } }
        Fase.KIEZEN -> Kiezen(staat, s, rit, blad)
        Fase.MEERIJDEN -> { rit.tik; Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) { Column(Modifier.weight(1f)) { Groot(tr("Meerijden"), maat = 28); Klein(rit.mee?.regel.orEmpty()) }; RondeKnop(Icons.Outlined.Search, tr("Kies een bestemming")) { staat.naviZoek = true }; StopKnop(rit) } }
        Fase.RIJDEN -> { val x = rit.voorstel; if (x != null) {
                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) { Groot(x.kop, maat = 26); Text(x.tekst, color = K.grijs) }
                var nog by remember(x) { mutableLongStateOf(x.tot - System.currentTimeMillis()) }; LaunchedEffect(x) { while (x.tot > 0) { nog = x.tot - System.currentTimeMillis(); delay(500) } }
                Knop(x.ja + if (x.tot > 0) "  ${maxOf(0, Math.round(nog / 1000.0))}" else "", Modifier.fillMaxWidth()) { rit.neemVoorstel() }; Knop(x.nee, Modifier.fillMaxWidth(), stil = true) { rit.wijsAf() }
            } else if (rit.gepauzeerd) { Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { Knop(tr("Stop"), Modifier.weight(1f), stil = true) { rit.stop() }; Knop(tr("Hervatten"), Modifier.weight(1.4f), Icons.Outlined.PlayArrow) { rit.hervat() } }
            } else { rit.tik; val g = rit.v
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) { Column(Modifier.weight(1f)) { Groot(klokTijd(rit.aankomst), maat = 30); Text("${NaviTekst.duur(rit.restSeconden)}, ${NaviTekst.afstand(g?.restMeters ?: 0.0)}", color = K.grijs, fontWeight = FontWeight.SemiBold) }
                    RondeKnop(Icons.Outlined.MoreHoriz, tr("Meer")) { blad("menu") }; RondeKnop(Icons.Outlined.Pause, tr("Pauzeren")) { rit.pauzeer() }; StopKnop(rit) }
                rit.via.firstOrNull()?.let { x -> Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(9.dp)) { Icon(Icons.Outlined.Place, null, Modifier.size(22.dp), K.accent); Text(tr("Eerst langs %1", x.naam), fontWeight = FontWeight.SemiBold, maxLines = 1) } }
            } }
        Fase.ER -> Aankomen(rit)
        Fase.UIT -> {}
    }
}
@Composable private fun RondeKnop(icoon: androidx.compose.ui.graphics.vector.ImageVector, uitleg: String, klik: () -> Unit) = Box(Modifier.size(50.dp).clip(CircleShape).background(K.grond).clickable(role = Role.Button, onClick = klik), Alignment.Center) { Icon(icoon, uitleg, tint = K.tekst) }
@Composable private fun StopKnop(rit: Rit) = if (LocalDensity.current.fontScale > 1.15f) Box(Modifier.size(56.dp).clip(androidx.compose.foundation.shape.CircleShape).background(K.bezetVlak).clickable(role = Role.Button) { rit.stop() }, Alignment.Center) { Icon(Icons.Outlined.Close, tr("Stop"), tint = K.bezetTekst) } else Text(tr("Stop"), Modifier.clip(RoundedCornerShape(18.dp)).background(K.bezetVlak).clickable(role = Role.Button) { rit.stop() }.padding(horizontal = 20.dp, vertical = 15.dp), K.bezetTekst, fontWeight = FontWeight.Bold, fontSize = 17.sp, maxLines = 1, softWrap = false)
/** Na aankomst: parkeerplek onthouden, het laatste stuk lopen en garages in de buurt. */
@Composable private fun Aankomen(rit: Rit) { val lopen = rit.nogLopen?.takeIf { it > 80 && rit.modus == "auto" }; val staat = rit.navi.auto?.let { System.currentTimeMillis() - it.at < 3600_000 && rit.hier?.let { h -> meters(h.lat, h.lon, it.lat, it.lon) < 150 } == true } == true
    Column(Modifier.heightIn(max = (LocalConfiguration.current.screenHeightDp * (if (LocalConfiguration.current.screenHeightDp < 680) .34f else .56f)).dp).verticalScroll(rememberScrollState()), Arrangement.spacedBy(12.dp)) {
        if (rit.modus == "auto") { if (staat) Row(Modifier.fillMaxWidth().background(K.vrijVlak, RoundedCornerShape(18.dp)).padding(14.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) { Icon(Icons.Outlined.LocalParking, null, tint = K.vrijTekst); Text(tr("We onthouden waar je auto staat"), color = K.vrijTekst, fontWeight = FontWeight.Bold) }
            else Knop(tr("Onthoud waar ik sta"), Modifier.fillMaxWidth(), Icons.Outlined.LocalParking) { rit.parkeer() } }
        if (lopen != null) Knop(tr("Loop naar je bestemming, %1", NaviTekst.afstand(lopen)), Modifier.fillMaxWidth(), Icons.AutoMirrored.Outlined.DirectionsWalk, stil = !staat) { rit.loopNaarDoel() }
        if (rit.modus == "lopen" && rit.navi.auto != null) Knop(tr("Loop terug naar je auto"), Modifier.fillMaxWidth(), Icons.AutoMirrored.Outlined.DirectionsWalk) { rit.loopNaarAuto() }
        rit.garages?.takeIf { it.isNotEmpty() && rit.modus == "auto" }?.let { g -> Text(tr("Parkeergarages in de buurt"), fontWeight = FontWeight.Bold); Column { g.take(3).forEach { x -> Regel(Icons.Outlined.LocalParking, x.naam, garageOnder(x)) { rit.naarGarage(x) } } } }
    }
    Knop(tr("Klaar"), Modifier.fillMaxWidth(), stil = true) { rit.stop() } }
@Composable private fun Sluit(rit: Rit) = Box(Modifier.size(46.dp).clip(CircleShape).background(K.grond).clickable(role = Role.Button) { rit.stop() }, Alignment.Center) { Icon(Icons.Rounded.Close, tr("Sluit"), tint = K.tekst) }

@Composable private fun Kiezen(staat: Staat, s: Stand, rit: Rit, blad: (String) -> Unit) {
    val hoog = LocalConfiguration.current.screenHeightDp * .62f
    Column(Modifier.heightIn(max = hoog.dp).verticalScroll(rememberScrollState()), Arrangement.spacedBy(12.dp)) {
        Row { Column(Modifier.weight(1f)) { Groot(tr("Naar %1", rit.doel?.naam.orEmpty()), maat = 26) }; Sluit(rit) }
        ModusKeuze(rit.modus, K.grond) { rit.zetModus(it) }
        if (rit.zoekt) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { CircularProgressIndicator(Modifier.size(22.dp), K.accent, 3.dp); Text(tr("Route zoeken"), fontWeight = FontWeight.SemiBold) }
        rit.routes.forEachIndexed { i, r -> val aan = i == rit.keuze
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(if (aan) K.vrijVlak else K.grond).clickable(role = Role.RadioButton) { rit.kies(i) }.semantics { selected = aan }.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                val zacht = if (aan && !K.donker) Color(0xFF3B2A6B) else K.grijs
                Column(Modifier.weight(1f)) { Text(if (r.via.isEmpty()) tr("Route %1", i + 1) else tr("Via %1", r.via), fontWeight = FontWeight.Bold, fontSize = 17.sp); Klein(onderschrift(r, i == 0, rit.modus), kleur = zacht) }
                Column(Modifier.padding(start = 10.dp), horizontalAlignment = Alignment.End) { Groot(NaviTekst.duur(r.totaal), maat = 22, kleur = if (aan) K.vrijTekst else K.tekst); Klein(NaviTekst.afstand(r.m.toDouble()), kleur = zacht) } } }
        val k = rit.navi.keuzes; rit.routes.getOrNull(rit.keuze)?.let { r -> listOfNotNull(if (k.tol && r.tol) tr("Zonder tol lukt niet helemaal.") else null, if (k.veer && r.veer) tr("Zonder veerpont lukt niet helemaal.") else null, if (k.snelweg && r.snelweg) tr("Zonder snelweg lukt niet helemaal.") else null).forEach { Klein(it, kleur = K.bezetTekst) } }
        Column(Modifier.fillMaxWidth().background(K.grond, RoundedCornerShape(20.dp)).padding(4.dp)) {
            Regel(Icons.Outlined.AddLocationAlt, if (rit.via.isEmpty()) tr("Stop toevoegen") else if (rit.via.size == 1) tr("1 stop") else tr("%1 stops", rit.via.size), rit.via.takeIf { it.isNotEmpty() }?.joinToString(", ") { it.naam }) { blad("stops") }
            Regel(Icons.Outlined.Schedule, rit.vertrek?.let { if (it.aankomst) tr("Aankomst om %1", klokTijd(it.om)) else tr("Vertrek om %1", klokTijd(it.om)) } ?: tr("Nu vertrekken"), rit.vertrek?.let { vertrekTekst(it, reisDuur(rit)) }) { blad("vertrek") }
            Regel(Icons.Outlined.BookmarkBorder, tr("Route opslaan")) { blad("opslaan") }
            Regel(Icons.Outlined.Tune, tr("Voorkeuren"), (listOfNotNull(tr("zonder snelwegen").takeIf { k.snelweg }, tr("zonder tol").takeIf { k.tol }, tr("zonder veerponten").takeIf { k.veer }, tr("rustig").takeIf { k.rustig }).joinToString(", ").ifEmpty { tr("Tol, snelwegen en veerponten") }).replaceFirstChar { it.uppercase() }) { staat.naviPagina = true }
        }
        val zonder = rit.routes.getOrNull(rit.keuze)?.landen.orEmpty().filter { it !in rit.verkeerIn }.map(::landNaam)
        if (zonder.isNotEmpty()) Klein(tr("Live files en ongevallen hebben we niet voor %1.", zonder.joinToString(tr(" en "))))
        if ("BE" in rit.verkeerIn) Klein(tr("In België hebben we alleen verkeer voor Vlaanderen."))
    }
    val vraag = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { rit.start() }; val c = LocalContext.current
    Knop(tr("Start navigatie"), Modifier.fillMaxWidth(), Icons.Outlined.Navigation, aan = !rit.zoekt) { if (android.os.Build.VERSION.SDK_INT >= 33 && !Meldingen.mag(c)) vraag.launch(Manifest.permission.POST_NOTIFICATIONS) else rit.start() }
}
private fun onderschrift(r: NaviRoute, eerste: Boolean, modus: String): String = listOfNotNull(if (eerste) tr("snelste") else null, r.kenmerk.takeIf { it.isNotEmpty() }?.let { tr(it) }, if (r.tol) tr("bevat tol") else null, if (r.veer) tr("met veerpont") else null, if (r.verkeer.any { it.soort == "dicht" }) tr("weg afgesloten") else null,
    if (modus != "auto") null else if (r.vertraging >= 60) tr("%1 min file", r.vertraging / 60) else if (r.verkeer.none { it.soort == "file" }) tr("geen files") else null, if (r.verkeer.any { it.soort == "ongeval" }) tr("ongeval") else null).joinToString(", ").replaceFirstChar { it.uppercase() }

@Composable fun RitKaartBeeld(rit: Rit, m: Modifier, rand: IntArray, terug: Int, los: (Boolean) -> Unit) {
    val c = LocalContext.current; val donker = K.donker; val dpi = LocalDensity.current.density
    val k = remember(donker) { RitKaart(c, rit, donker, dpi).apply { opLos = los; start() } }
    DisposableEffect(k) { onDispose { k.stop() } }
    AndroidView({ k.view }, m)
    LaunchedEffect(terug) { if (terug > 0) k.los = false }
    LaunchedEffect(rand.toList(), k) { k.rand = rand }
    LaunchedEffect(rit.tik, rit.lijn, rit.fase, rit.overzicht, rit.keuze, rit.gepauzeerd, rit.navi.keuzes, k) { k.werkBij() }
}

/** Nederlandse adressen uit PDOK, de rest van de wereld uit OpenStreetMap via onze server. */
suspend fun zoekOveral(q: String, bij: Punt? = null): List<Adres> = kotlinx.coroutines.coroutineScope {
    if (Palen.vraag(q) != null) Palen.zoek(q).let { if (it.isNotEmpty()) return@coroutineScope it.map { p -> p.adres() } }
    val nl = async { runCatching { Net.zoek(q) }.getOrDefault(emptyList()) }
    val wereld = async { runCatching { Net.wereld(q, bij) }.getOrDefault(emptyList()) }
    val a = nl.await(); val b = wereld.await().filter { it.land != "NL" || a.isEmpty() }.map { Adres(it.naam, it.lat, it.lon) }
    // wie in Nederland is ziet eerst Nederlandse straten; een plaats over de grens blijft bovenin zichtbaar
    (if (Taal.land == "NL") b.take(2) + a.take(5) + b.drop(2) else b.take(4) + a.take(3) + b.drop(4)).distinctBy { it.naam }.take(8)
}
