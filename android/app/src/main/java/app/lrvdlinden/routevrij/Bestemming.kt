package app.lrvdlinden.routevrij

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.DirectionsBike
import androidx.compose.material.icons.automirrored.outlined.DirectionsWalk
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.*
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.zIndex
import kotlinx.coroutines.delay

val MODI: List<Triple<String, String, ImageVector>> = listOf(Triple("auto", "Auto", Icons.Outlined.DirectionsCar), Triple("fiets", "Fiets", Icons.AutoMirrored.Outlined.DirectionsBike), Triple("lopen", "Lopen", Icons.AutoMirrored.Outlined.DirectionsWalk))
@Composable fun ModusKeuze(nu: String, vlak: Color = K.vlak, kies: (String) -> Unit) = Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { MODI.forEach { (w, t, icoon) -> val aan = nu == w; val kleur = if (aan) (if (K.donker) Inkt else Color.White) else K.tekst
    Row(Modifier.weight(1f).heightIn(min = 46.dp).clip(RoundedCornerShape(14.dp)).background(if (aan) (if (K.donker) Limoen else Paars) else vlak).clickable(role = Role.RadioButton) { kies(w) }.semantics { selected = aan }.padding(horizontal = 4.dp), Arrangement.spacedBy(5.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
        if (androidx.compose.ui.platform.LocalDensity.current.fontScale < 1.3f) Icon(icoon, null, Modifier.size(20.dp), kleur); Text(t, color = kleur, fontWeight = FontWeight.Bold, fontSize = 15.sp, maxLines = 1, softWrap = false) } } }

@OptIn(ExperimentalMaterial3Api::class)
@Composable fun Blad(weg: () -> Unit, inhoud: @Composable ColumnScope.() -> Unit) = ModalBottomSheet(weg, sheetState = rememberModalBottomSheetState(true), containerColor = K.grond) { BladInhoud(inhoud) }
@Composable fun BladInhoud(inhoud: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 30.dp), Arrangement.spacedBy(12.dp), content = inhoud)

/** Zoekveld met resultaten; zolang je niets typt staat `leeg` eronder. */
@Composable fun AdresVeld(hint: String, focus: Boolean, leeg: @Composable ColumnScope.() -> Unit, kies: (Adres) -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    var q by remember { mutableStateOf("") }; var l by remember { mutableStateOf<List<Adres>?>(null) }; val c = LocalContext.current; val f = remember { androidx.compose.ui.focus.FocusRequester() }
    LaunchedEffect(q) { if (q.length < 3) l = null else { delay(400); l = zoekOveral(q, app(c).staat.hier?.let { Punt(it.first, it.second) }) } }
    // onderweg geen tekst laten typen
    val rit = app(c).staat.rit; rit.tik; if (rijdtNu(rit)) { Klein("Zoeken kan als je stilstaat."); leeg(); return@Column }
    LaunchedEffect(Unit) { if (focus) runCatching { f.requestFocus() } }
    OutlinedTextField(q, { q = it }, Modifier.fillMaxWidth().focusRequester(f), placeholder = { Text(hint) }, singleLine = true, shape = RoundedCornerShape(16.dp), colors = velden(), leadingIcon = { Icon(Icons.Outlined.Search, null) },
        trailingIcon = if (q.isEmpty()) null else ({ IconButton({ q = "" }) { Icon(Icons.Outlined.Close, "Wis de zoekopdracht", tint = K.grijs) } }))
    val x = l; if (x == null) leeg() else if (x.isEmpty()) Klein("Niets gevonden. Probeer straat, plaats en land.") else Vlak(ruimte = 6.dp) { x.forEach { a -> Regel(Icons.Outlined.Place, a.naam) { kies(a) } } }
}
/** Navigeren naar een willekeurig adres, ook buiten Nederland. */
@Composable fun NaviZoek(staat: Staat, weg: () -> Unit) = Blad(weg) { BestemmingInhoud(staat, true, { weg(); staat.naviPagina = true }) { f -> weg(); f() } }

@Composable fun ColumnScope.BestemmingInhoud(staat: Staat, focus: Boolean, instellingen: () -> Unit, ga: (() -> Unit) -> Unit) {
    val navi = staat.navi; val rit = staat.rit; var modus by remember { mutableStateOf("auto") }; val vol = navi.thuis != null || navi.recent.isNotEmpty()
    fun naar(p: Plek) = ga { rit.begin(p, modus = modus) }
    Row(verticalAlignment = Alignment.CenterVertically) { Groot("Waar wil je heen?", Modifier.weight(1f), maat = 30); IconButton(instellingen) { Icon(Icons.Outlined.Settings, "Instellingen voor navigatie", tint = K.accent) } }
    // Thuis en Werk bovenaan: één tik en de route staat klaar
    Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(10.dp)) { listOf(Triple("Thuis", Icons.Outlined.Home, navi.thuis), Triple("Werk", Icons.Outlined.WorkOutline, navi.werk)).forEach { (t, i, p) -> val k = if (p != null) (if (K.donker) Inkt else Color.White) else K.tekst
        Column(Modifier.weight(1f).fillMaxHeight().heightIn(min = 92.dp).clip(RoundedCornerShape(24.dp)).background(if (p != null) (if (K.donker) Limoen else Paars) else K.vlak).clickable(role = Role.Button) { if (p != null) naar(p) else staat.eigen = t }.padding(16.dp, 14.dp), Arrangement.spacedBy(8.dp)) {
            Icon(i, null, Modifier.size(28.dp), if (p != null) k else K.accent); Text(if (p != null) t else "$t instellen", color = k, fontWeight = FontWeight.Bold, fontSize = 18.sp) } } }
    ModusKeuze(modus) { modus = it }
    AdresVeld("Adres, plaats of locatie", focus && !vol, {
        navi.auto?.let { a -> Vlak(ruimte = 6.dp) { Row(verticalAlignment = Alignment.CenterVertically) { Box(Modifier.weight(1f)) { Regel(Icons.AutoMirrored.Outlined.DirectionsWalk, "Loop terug naar je auto", staat.hier?.let { h -> "${NaviTekst.afstand(meters(h.first, h.second, a.lat, a.lon))}, geparkeerd om ${klokTijd(a.at)}" } ?: "Geparkeerd om ${klokTijd(a.at)}") { ga { rit.loopNaarAuto() } } }
            IconButton({ navi.parkeer(null) }) { Icon(Icons.Outlined.Close, "Vergeet de parkeerplek", tint = K.grijs) } } } }
        Vlak(ruimte = 6.dp) { Regel(Icons.Outlined.Explore, "Meerijden", "Zonder route, wel met waarschuwingen op je weg") { ga { rit.meerijden() } } }
        if (navi.routes.isNotEmpty()) { Groot("Opgeslagen routes", maat = 20); Vlak(ruimte = 6.dp) { navi.routes.forEach { r -> Regel(Icons.Outlined.Route, r.naam, routeOnder(r)) { ga { rit.begin(r.doel, r.tussen, r.modus) } } } } }
        if (navi.favorieten.isNotEmpty()) { Groot("Favorieten", maat = 20); Vlak(ruimte = 6.dp) { navi.favorieten.forEach { Bestemd(navi, it) { naar(it) } } } }
        val r = navi.recent.filterNot(navi::isFavoriet); if (r.isNotEmpty()) { Groot("Recent", maat = 20); Vlak(ruimte = 6.dp) { r.take(6).forEach { Bestemd(navi, it) { naar(it) } } } }
        if (!vol) Klein("Zoek waar je heen wilt, ook in het buitenland.")
    }) { a -> naar(Plek("adres", a.naam, a.lat, a.lon)) }
}
@Composable private fun Bestemd(navi: NaviOpslag, p: Plek, klik: () -> Unit) { val fav = navi.isFavoriet(p)
    Row(verticalAlignment = Alignment.CenterVertically) { Row(Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = klik).heightIn(min = 52.dp).padding(12.dp, 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Icon(if (fav) Icons.Outlined.Place else Icons.Outlined.History, null, tint = K.accent); Text(p.naam, fontWeight = FontWeight.SemiBold) }
        IconButton({ navi.favoriet(p) }) { Icon(if (fav) Icons.Filled.Star else Icons.Outlined.StarBorder, if (fav) "Geen favoriet meer" else "Maak ${p.naam} favoriet", tint = K.accent) } } }

// ---- bladen bij de rit

/** Tussenstops in volgorde: sleep aan de streepjes, of gebruik Omhoog en Omlaag met een schermlezer. */
@Composable fun ColumnScope.StopsInhoud(tussen: List<Via>, doel: String, focus: Boolean, zet: (List<Via>) -> Unit, toe: (Adres) -> Unit, klaar: () -> Unit) {
    var l by remember { mutableStateOf(tussen) }; var sleep by remember { mutableIntStateOf(-1) }; var dy by remember { mutableFloatStateOf(0f) }; var hoog by remember { mutableIntStateOf(1) }
    LaunchedEffect(tussen) { if (sleep < 0) l = tussen }
    Groot("Stops", maat = 28)
    if (l.isEmpty()) Klein("Voeg een adres toe waar je langs wilt op weg naar $doel.")
    else Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { l.forEachIndexed { i, x -> key(x) {
        val nu by rememberUpdatedState(i); val actie = { van: Int, naar: Int -> l = Stops.schuif(l, van, naar); zet(l); true }
        Row(Modifier.fillMaxWidth().zIndex(if (sleep == i) 1f else 0f).graphicsLayer { translationY = if (sleep == nu) dy else 0f }.then(if (sleep == i) Modifier.shadow(12.dp, RoundedCornerShape(18.dp)) else Modifier).onSizeChanged { hoog = it.height }.background(K.vlak, RoundedCornerShape(18.dp))
            .semantics { customActions = listOfNotNull(if (i > 0) CustomAccessibilityAction("Omhoog") { actie(i, i - 1) } else null, if (i < l.size - 1) CustomAccessibilityAction("Omlaag") { actie(i, i + 1) } else null) }.padding(start = 12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            Box(Modifier.size(30.dp).background(Paars, CircleShape), Alignment.Center) { Text("${i + 1}", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp) }
            Text(x.naam, Modifier.weight(1f).padding(vertical = 12.dp), fontWeight = FontWeight.SemiBold, maxLines = 3)
            IconButton({ l = l - x; zet(l) }) { Icon(Icons.Outlined.Close, "Verwijder ${x.naam}", tint = K.grijs) }
            Box(Modifier.size(48.dp).pointerInput(Unit) { detectVerticalDragGestures({ sleep = nu; dy = 0f }, { sleep = -1; zet(l) }, { sleep = -1; zet(l) }) { e, d -> e.consume(); dy += d; val stap = hoog + 8.dp.toPx()
                if (dy > stap / 2 && nu < l.size - 1) { l = Stops.schuif(l, nu, nu + 1); sleep = nu + 1; dy -= stap } else if (dy < -stap / 2 && nu > 0) { l = Stops.schuif(l, nu, nu - 1); sleep = nu - 1; dy += stap } } }, Alignment.Center) { Icon(Icons.Outlined.DragHandle, null, tint = K.grijs) }
        } } } }
    if (l.size > 1) Klein("Sleep de stops in de volgorde die je wilt.")
    if (l.size < MAX_STOPS) AdresVeld("Stop toevoegen", focus, {}, toe) else Klein("Meer dan $MAX_STOPS stops past niet in één rit.")
    Knop("Klaar", Modifier.fillMaxWidth(), klik = klaar)
}

@Composable fun ColumnScope.MeldInhoud(meld: (String) -> Unit) {
    Groot("Wat zie je?", maat = 28)
    Rit.MELDINGEN.chunked(if (androidx.compose.ui.platform.LocalDensity.current.fontScale > 1.25f) 1 else 2).forEach { rij -> Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(10.dp)) { rij.forEach { (w, t) ->
        Row(Modifier.weight(1f).fillMaxHeight().heightIn(min = 82.dp).clip(RoundedCornerShape(22.dp)).background(K.vlak).clickable(role = Role.Button) { meld(w) }.padding(12.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            androidx.compose.foundation.Image(androidx.compose.ui.res.painterResource(beeldVan(w)), null, Modifier.size(48.dp)); Text(t, fontWeight = FontWeight.Bold, fontSize = 17.sp) } } } }
    Klein("Meld alleen als het veilig kan. Een flitser is een snelheidscontrole.")
}

private sealed interface LangsStand { data object Kies : LangsStand; data class Zoekt(val soort: String) : LangsStand; data class Klaar(val soort: String, val l: List<LangsPlek>?) : LangsStand }
@Composable fun ColumnScope.LangsInhoud(rit: Rit, kies: (Plek) -> Unit) { var st by remember { mutableStateOf<LangsStand>(LangsStand.Kies) }
    Groot("Langs de route", maat = 28)
    val iconen = listOf(Icons.Outlined.LocalCafe, Icons.Outlined.Wc, Icons.Outlined.ShoppingCart, Icons.Outlined.Restaurant)
    @OptIn(ExperimentalLayoutApi::class) FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) { Rit.LANGS.forEachIndexed { i, (w, t) -> val aan = when (val x = st) { is LangsStand.Zoekt -> x.soort == w; is LangsStand.Klaar -> x.soort == w; else -> false }
        Row(Modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp)).background(if (aan) (if (K.donker) Limoen else Paars) else K.vlak).clickable(role = Role.Button) { st = LangsStand.Zoekt(w) }.padding(horizontal = 14.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) { val k = if (aan) (if (K.donker) Inkt else Color.White) else K.tekst; Icon(iconen[i], null, Modifier.size(20.dp), k); Text(t, color = k, fontWeight = FontWeight.Bold) } } }
    (st as? LangsStand.Zoekt)?.let { z -> LaunchedEffect(z) { st = LangsStand.Klaar(z.soort, runCatching { rit.zoekLangs(z.soort) }.getOrElse { if (it is kotlinx.coroutines.CancellationException) throw it; null }) }; Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { CircularProgressIndicator(Modifier.size(22.dp), K.accent, 3.dp); Text("Zoeken langs je route") } }
    (st as? LangsStand.Klaar)?.let { k -> LangsLijst(k.l, kies) }
}
@Composable fun LangsLijst(l: List<LangsPlek>?, kies: (Plek) -> Unit) { if (l == null) Klein("Zoeken lukt nu niet. Controleer je internet.") else if (l.isEmpty()) Klein("Niets gevonden langs je route.")
    else Vlak(ruimte = 6.dp) { l.take(12).forEach { p -> Regel(Icons.Outlined.Place, p.naam, langsOnder(p)) { kies(Plek("langs", p.naam, p.lat, p.lon)) } } } }
fun langsOnder(p: LangsPlek) = "Over ${NaviTekst.afstand(p.op.toDouble())}" + if (p.m >= 50) ", ${NaviTekst.afstand(p.m.toDouble())} van de route" else ", aan de route"

@Composable fun GarageLijst(l: List<Garage>, kies: (Garage) -> Unit) = Vlak(ruimte = 6.dp) { l.take(5).forEach { g -> Regel(Icons.Outlined.LocalParking, g.naam, garageOnder(g)) { kies(g) } } }
fun garageOnder(g: Garage) = listOfNotNull(if (g.open == false) "Nu dicht" else if (g.vrij == 0) "Vol" else if (g.vrij != null) "${g.vrij}${g.plekken?.let { " van $it" } ?: ""} plekken vrij" else g.plekken?.let { "$it plekken" }, "op ${NaviTekst.afstand(g.m.toDouble())}").joinToString(", ")

/** Nu, Vertrek om of Aankomst om. */
@Composable fun ColumnScope.VertrekInhoud(nu: Vertrek?, reis: Int, doel: String, zet: (Vertrek?) -> Unit, herinner: (Vertrek) -> Unit) {
    var kiest by remember { mutableStateOf(false) }; val z = java.time.ZoneId.systemDefault()
    Groot("Wanneer vertrek je?", maat = 28)
    fun om(aankomst: Boolean) = Vertrek(aankomst, nu?.om ?: ((System.currentTimeMillis() / 900_000 + 5) * 900_000 + if (aankomst) reis * 1000L else 0))
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { Pil("Nu", nu == null, Modifier.weight(.7f)) { zet(null) }; Pil("Vertrek om", nu?.aankomst == false, Modifier.weight(1f)) { zet(om(false)) }; Pil("Aankomst om", nu?.aankomst == true, Modifier.weight(1.1f)) { zet(om(true)) } }
    if (nu != null) {
        Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(K.vlak).clickable(role = Role.Button, onClickLabel = "Kies een tijd") { kiest = true }.padding(18.dp, 12.dp), verticalAlignment = Alignment.CenterVertically) { Column(Modifier.weight(1f)) { Klein(if (nu.aankomst) "Aankomst" else "Vertrek"); Groot(klokTijd(nu.om), maat = 34) }; Icon(Icons.Outlined.Schedule, null, tint = K.accent) }
        Text(vertrekTekst(nu, reis), fontWeight = FontWeight.Bold, fontSize = 18.sp); Klein("Een schatting met het verkeer van nu, ${NaviTekst.duur(reis)} onderweg.")
        val weg = nu.vertrek(reis); val laat = weg < System.currentTimeMillis(); val kort = weg - Vertrek.VOORAF < System.currentTimeMillis(); if (laat) Klein("Dat red je niet meer. Kies een latere tijd.", kleur = K.bezetTekst)
        if (!laat && kort) Klein("Je vertrekt al binnen 10 minuten, een herinnering is niet meer nodig.") else if (!laat) Knop("Herinner mij om ${klokTijd(weg - Vertrek.VOORAF)}", Modifier.fillMaxWidth(), Icons.Outlined.Notifications) { herinner(nu) }
    } else Text("Vertrek je nu, dan ben je er om ${klokTijd(System.currentTimeMillis() + reis * 1000L)}", fontWeight = FontWeight.Bold, fontSize = 18.sp)
    if (kiest && nu != null) TijdKiezer(java.time.Instant.ofEpochMilli(nu.om).atZone(z).let { it.hour * 60 + it.minute }, { kiest = false }) { m -> zet(nu.copy(om = Vertrek.straks(m))); kiest = false }
}
fun vertrekTekst(v: Vertrek, reis: Int) = "Vertrek om ${klokTijd(v.vertrek(reis))} om er om ${klokTijd(v.er(reis))} te zijn"
