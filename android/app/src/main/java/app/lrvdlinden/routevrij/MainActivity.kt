package app.lrvdlinden.routevrij

import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import android.Manifest
import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.*
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.DirectionsWalk
import androidx.compose.material.icons.outlined.*
import androidx.compose.ui.draw.shadow
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.core.view.WindowCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(b: Bundle?) {
        installSplashScreen(); super.onCreate(b); enableEdgeToEdge()
        val staat = app(this).staat
        if (b == null) staat.openUri(intent?.data)
        lifecycleScope.launch { repeatOnLifecycle(Lifecycle.State.STARTED) { launch { kijkVersie(this@MainActivity) }; staat.locatie(false) } }
        setContent {
            val s by staat.opslag.stand.collectAsStateWithLifecycle()
            RoutevrijThema(s.weergave) {
                val donker = K.donker; val opFoto = staat.satelliet && staat.midden?.let { Luchtfoto.gebied(it.first, it.second) } != null && !staat.rit.bezig && !staat.instellingen && !staat.privacy && !staat.naviPagina      // witte tekens boven een donkere foto
                SideEffect { WindowCompat.getInsetsController(window, window.decorView).apply { isAppearanceLightStatusBars = !donker && !opFoto; isAppearanceLightNavigationBars = !donker } }
                Hoofd(staat, s)
            }
        }
    }
    override fun onNewIntent(i: Intent) { super.onNewIntent(i); setIntent(i); app(this).staat.openUri(i.data) }
}

@Composable fun Hoofd(staat: Staat, s: Stand, ritKaart: (@Composable (Modifier, IntArray, Int, (Boolean) -> Unit) -> Unit)? = null, kaart: @Composable (Modifier) -> Unit = { BeginKaart(staat, it) }) {
    Box(Modifier.fillMaxSize().background(K.grond)) {
        if (!s.welkomKlaar) Welkom { staat.opslag.wijzig { it.copy(welkomKlaar = true) }; staat.locatie(true) }
        else {
            // tijdens een rit staat de grote kaart van de rit in beeld: dan niet nog een kaart eronder laten draaien
            if (staat.rit.bezig) { if (ritKaart != null) RitScherm(staat, s, ritKaart) else RitScherm(staat, s) } else BeginScherm(staat, kaart)
            if (staat.instellingen) InstellingenScherm(staat, s) { staat.instellingen = false }
            if (staat.privacy) PrivacyScherm(staat) { staat.privacy = false }
            NaviLagen(staat)
        }
    }
}

/** De kaart met onderaan waar je heen wilt. */
@Composable fun BeginScherm(staat: Staat, kaart: @Composable (Modifier) -> Unit) { val navi = staat.navi; val rit = staat.rit
    val vraag = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { staat.locatie(true) }
    val dpi = LocalDensity.current.density
    val rechts: @Composable () -> Unit = {
        GlasKnop(Icons.Outlined.AssistantDirection, tr("Navigeren of meerijden")) { staat.naviZoek = true }
        KaartKnop(Icons.Outlined.Layers, tr("Satellietbeeld"), staat.satelliet) { staat.wisselSatelliet() }
        KaartKnop(null, tr("Kaart in 3D"), staat.schuin, "3D") { staat.schuin = !staat.schuin }
        GlasKnop(Icons.Outlined.NearMe, tr("Naar mijn locatie")) { if (staat.magLocatie()) staat.locatie(true) else vraag.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)) }
    }
    val links: @Composable () -> Unit = {
        GlasKnop(Icons.Outlined.Settings, tr("Instellingen")) { staat.instellingen = true }
        GlasKnop(Icons.Outlined.Campaign, tr("Melden")) { staat.meldt = true }
    }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        kaart(Modifier.fillMaxSize())
        // vier knoppen onder elkaar passen niet boven het paneel op een klein scherm of met grote letters: dan naast elkaar
        val laag = staat.paneelHoog > 0 && maxHeight - (staat.paneelHoog / dpi).dp < 300.dp
        val maxW = maxWidth
        Row(Modifier.align(Alignment.TopCenter).statusBarsPadding().displayCutoutPadding().fillMaxWidth().padding(14.dp, 10.dp), Arrangement.SpaceBetween) {
            if (laag && maxW < 350.dp) Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp), Alignment.End) { Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { rechts() }; Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { links() } }
            else if (laag) { Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { links() }; Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { rechts() } }
            else { Column(verticalArrangement = Arrangement.spacedBy(8.dp)) { links() }; Column(verticalArrangement = Arrangement.spacedBy(8.dp)) { rechts() } }
        }
        Column(Modifier.align(Alignment.BottomCenter), horizontalAlignment = Alignment.CenterHorizontally) {
        if (staat.satelliet && !laag) FotoRegel(staat.midden)
        Column(Modifier.onSizeChanged { staat.paneelHoog = it.height }.widthIn(max = 620.dp).fillMaxWidth().shadow(18.dp, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)).background(K.grond, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)).navigationBarsPadding().padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(K.vlak).clickable(role = Role.Button) { staat.naviZoek = true }.heightIn(min = 60.dp).padding(horizontal = 18.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Icon(Icons.Outlined.Search, null, tint = K.accent); Text(tr("Waar wil je heen?"), fontWeight = FontWeight.Bold, fontSize = 19.sp) }
            val thuisEnWerk: @Composable RowScope.() -> Unit = {
                Tegel(Icons.Outlined.Home, tr("Thuis"), navi.thuis != null, Modifier.weight(1f)) { navi.thuis?.let { rit.begin(it) } ?: run { staat.eigen = Staat.THUIS } }
                Tegel(Icons.Outlined.WorkOutline, tr("Werk"), navi.werk != null, Modifier.weight(1f)) { navi.werk?.let { rit.begin(it) } ?: run { staat.eigen = Staat.WERK } }
            }
            val mee: @Composable (Modifier) -> Unit = { m -> Tegel(Icons.Outlined.Explore, tr("Meerijden"), true, m) { rit.meerijden() } }
            if (LocalDensity.current.fontScale > 1.25f) { Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) { thuisEnWerk() }; Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max)) { mee(Modifier.weight(1f)) } }      // grote letters: het derde woord krijgt een eigen regel
            else Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(8.dp)) { thuisEnWerk(); mee(Modifier.weight(1.15f)) }
            if (navi.auto != null) Vlak(ruimte = 4.dp) { Regel(Icons.AutoMirrored.Outlined.DirectionsWalk, tr("Loop terug naar je auto")) { rit.loopNaarAuto() } }
            (navi.favorieten + navi.recent.filterNot(navi::isFavoriet)).take(if (navi.auto != null) 1 else 2).takeIf { it.isNotEmpty() }?.let { l -> Vlak(ruimte = 4.dp) { l.forEach { p -> Regel(if (navi.isFavoriet(p)) Icons.Outlined.StarBorder else Icons.Outlined.History, p.naam) { rit.begin(p) } } } }
        }
        }
    }
    if (staat.vraagtFoto) androidx.compose.material3.AlertDialog({ staat.vraagtFoto = false }, { androidx.compose.material3.TextButton({ staat.fotoAkkoord() }) { Text(tr("Zet aan"), fontWeight = FontWeight.Bold) } }, dismissButton = { androidx.compose.material3.TextButton({ staat.vraagtFoto = false }) { Text(tr("Annuleren")) } },
        title = { Groot(tr("Satellietbeeld aanzetten?"), maat = 24) }, text = { Text(tr("De foto's komen van de overheid: PDOK in Nederland en Digitaal Vlaanderen in België. Zij zien je IP-adres en welk stuk kaart je bekijkt. Digitaal Vlaanderen bewaart dat hooguit 90 dagen. Zonder satellietbeeld gaat er niets naar hen toe."), Modifier.verticalScroll(rememberScrollState())) }, containerColor = K.vlak)
}
/** Van wie de luchtfoto is, of eerlijk dat we er hier geen hebben. */
@Composable private fun FotoRegel(midden: Pair<Double, Double>?) { val g = midden?.let { Luchtfoto.gebied(it.first, it.second) }
    if (midden != null && g == null) Text(tr("Hier hebben we geen satellietbeeld, alleen in Nederland en Vlaanderen."), Modifier.padding(14.dp, 0.dp, 14.dp, 10.dp).glas(K.copy(glas = K.grond), RoundedCornerShape(18.dp)).padding(14.dp, 10.dp), fontWeight = FontWeight.SemiBold, fontSize = 15.sp, textAlign = TextAlign.Center)
    else Text(if (g == Luchtfoto.Gebied.VLAANDEREN) "Bron: Luchtopnamen Digitaal Vlaanderen" else "Beeldmateriaal.nl, PDOK (CC BY 4.0)", Modifier.padding(bottom = 8.dp).clip(RoundedCornerShape(6.dp)).background(K.glas).padding(6.dp, 1.dp), K.tekst, fontSize = 11.sp, lineHeight = 15.sp) }
@Composable private fun Tegel(icoon: androidx.compose.ui.graphics.vector.ImageVector, t: String, vol: Boolean, m: Modifier, klik: () -> Unit) { val vlak = if (!vol) K.vlak else if (K.donker) Limoen else Paars; val voor = if (!vol) K.tekst else if (K.donker) Inkt else Color.White
    Column(m.fillMaxHeight().heightIn(min = 76.dp).clip(RoundedCornerShape(20.dp)).background(vlak).clickable(role = Role.Button, onClick = klik).padding(14.dp, 12.dp), Arrangement.spacedBy(6.dp)) { Icon(if (vol) icoon else Icons.Outlined.Add, null, Modifier.size(24.dp), if (vol) voor else K.accent); Text(t, color = voor, fontWeight = FontWeight.Bold, fontSize = 16.sp, maxLines = 1) } }

/** Wat bij navigatie boven elk scherm kan komen: instellingen, bestemming kiezen, melden en vragen. */
@Composable fun BoxScope.NaviLagen(staat: Staat) { val rit = staat.rit; val navi = staat.navi
    if (staat.naviPagina) NaviPagina(staat) { staat.naviPagina = false }
    if (staat.naviZoek) NaviZoek(staat) { staat.naviZoek = false }
    if (rit.waar) Blad({ rit.waar = false }) { WaarBenIk(staat) }
    staat.eigen?.let { w -> EigenPlekBlad(staat, w) { staat.eigen = null } }
    if (staat.meldt) Blad({ staat.meldt = false }) { MeldInhoud(rit.meldKeuzes) { staat.meldt = false; rit.meld(it) } }
    if (!rit.bezig || staat.naviPagina) rit.bericht?.let { Bericht(it, Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(20.dp, 0.dp, 20.dp, 24.dp)) }
    staat.wacht?.let { o -> androidx.compose.material3.AlertDialog({ staat.wacht = null }, { androidx.compose.material3.TextButton({ staat.voer(o) }) { Text(tr("Stop en ga verder"), fontWeight = FontWeight.Bold) } }, dismissButton = { androidx.compose.material3.TextButton({ staat.wacht = null }) { Text(tr("Blijf rijden")) } },
        title = { Groot(tr("Je bent al onderweg"), maat = 24) }, text = { Text(tr("Je rijdt naar %1. Wil je die rit stoppen?", rit.doel?.naam.orEmpty())) }, containerColor = K.vlak) }
    var bewaard by remember { mutableStateOf(navi.rit.takeIf { !rit.bezig }) }      // draait het scherm onderweg, dan is dit de rit van nu
    bewaard?.takeIf { !rit.bezig }?.let { b -> val weg = { bewaard = null; navi.bewaarRit(null) }
        if (!b.geldig(System.currentTimeMillis())) SideEffect { weg() }
        else androidx.compose.material3.AlertDialog(weg, { androidx.compose.material3.TextButton({ bewaard = null; rit.verder(b) }) { Text(tr("Verder"), fontWeight = FontWeight.Bold) } }, dismissButton = { androidx.compose.material3.TextButton(weg) { Text(tr("Nee")) } },
            title = { Groot(tr("Verder met je rit naar %1?", b.doel.naam), maat = 24) }, text = if (b.via.isEmpty()) null else ({ Text(if (b.via.size == 1) tr("Met 1 stop onderweg.") else tr("Met %1 stops onderweg.", b.via.size)) }), containerColor = K.vlak) }
}

@Composable fun Welkom(klaar: () -> Unit) {
    val pager = rememberPagerState { 3 }; val scope = rememberCoroutineScope()
    val vraag = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { klaar() }
    Column(Modifier.fillMaxSize().systemBarsPadding().padding(24.dp)) {
        HorizontalPager(pager, Modifier.weight(1f)) { i ->
            Column(Modifier.fillMaxSize(), Arrangement.spacedBy(18.dp, Alignment.CenterVertically)) {
                WelkomBeeld(i, Modifier.fillMaxWidth().weight(1f, false).heightIn(max = 340.dp).fillMaxHeight().clip(RoundedCornerShape(32.dp)))
                Groot(listOf(tr("Navigeren zonder volger"), tr("Zie wat eraan komt"), tr("Jouw ritten blijven van jou"))[i], maat = 34)
                Text(listOf(tr("Geen account, geen reclame en niemand die meekijkt waar je heen gaat."), tr("Afslagen met stem en rijstroken, live files in Nederland, Duitsland en Vlaanderen, ook in de auto op het scherm."),
                    tr("Thuis, werk en je ritten staan alleen op deze telefoon. Je locatie is nodig om je de weg te wijzen."))[i], color = K.grijs, fontSize = 18.sp, lineHeight = 26.sp)
            }
        }
        Row(Modifier.padding(vertical = 20.dp).align(Alignment.CenterHorizontally), Arrangement.spacedBy(8.dp)) { repeat(3) { Box(Modifier.size(if (it == pager.currentPage) 22.dp else 8.dp, 8.dp).clip(CircleShape).background(if (it == pager.currentPage) K.accent else K.lijn)) } }
        Knop(if (pager.currentPage < 2) tr("Verder") else tr("Gebruik mijn locatie"), Modifier.fillMaxWidth()) {
            if (pager.currentPage < 2) scope.launch { pager.animateScrollToPage(pager.currentPage + 1) } else vraag.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION))
        }
        Text(if (pager.currentPage < 2) tr("Overslaan") else tr("Nu niet"), Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).clickable(role = Role.Button, onClick = klaar).padding(14.dp), K.grijs, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
    }
}
/** De pijl uit het icoon, op weg: het spoor achter hem vervaagt. */
@Composable private fun WelkomBeeld(i: Int, m: Modifier) { val vlak = if (i == 1) K.bezetVlak else K.vrijVlak; val pijl = if (K.donker) Color(0xFFB9A2F5) else Paars; val stip = if (i == 1) Oranje else if (K.donker) Limoen else Paars
    androidx.compose.foundation.Canvas(m.background(vlak)) { val u = size.height / 340f; val x = size.width * listOf(.5f, .56f, .44f)[i]
        fun p(dx: Float, dy: Float) = androidx.compose.ui.geometry.Offset(x + dx * u, 128 * u + dy * u)
        repeat(3) { n -> drawCircle(stip.copy(alpha = listOf(1f, .55f, .28f)[n]), listOf(15f, 11f, 7f)[n] * u, p(listOf(0f, -26f, 26f)[i] * (n + 1) * .5f, 62f + n * 38f)) }
        val pad = androidx.compose.ui.graphics.Path().apply { p(0f, -96f).let { moveTo(it.x, it.y) }; p(74f, 40f).let { lineTo(it.x, it.y) }; p(0f, 18f).let { lineTo(it.x, it.y) }; p(-74f, 40f).let { lineTo(it.x, it.y) }; close() }
        drawPath(pad, pijl); drawPath(pad, pijl, style = androidx.compose.ui.graphics.drawscope.Stroke(18 * u, join = androidx.compose.ui.graphics.StrokeJoin.Round)) } }

/** De donkere kaartstijl heeft zelf geen hoogte in de gebouwen; in 3D wil je die wel zien. */
private fun gebouwen(s: org.maplibre.android.maps.Style) { val id = s.sources.firstOrNull { it is org.maplibre.android.style.sources.VectorSource }?.id ?: return
    s.addLayer(org.maplibre.android.style.layers.FillExtrusionLayer("rv_3d", id).apply { sourceLayer = "building"; minZoom = 14f }.withProperties(org.maplibre.android.style.layers.PropertyFactory.fillExtrusionColor("#3B2F60"), org.maplibre.android.style.layers.PropertyFactory.fillExtrusionOpacity(.7f),
        org.maplibre.android.style.layers.PropertyFactory.fillExtrusionHeight(org.maplibre.android.style.expressions.Expression.get("render_height")), org.maplibre.android.style.layers.PropertyFactory.fillExtrusionBase(org.maplibre.android.style.expressions.Expression.get("render_min_height")))) }

/** Rustige kaart zonder rit. Volgt je niet: hij springt alleen naar je toe als je erom vraagt. */
@Composable fun BeginKaart(staat: Staat, m: Modifier) { val c = LocalContext.current; val donker = K.donker; val dpi = androidx.compose.ui.platform.LocalDensity.current.density
    var kaart by remember(donker) { mutableStateOf<org.maplibre.android.maps.MapLibreMap?>(null) }; var stijl by remember(donker) { mutableStateOf<org.maplibre.android.maps.Style?>(null) }
    val v = remember(donker) { val h = staat.hier; org.maplibre.android.MapLibre.getInstance(c.applicationContext); Luchtfoto.voorbereid()
        org.maplibre.android.maps.MapView(c, org.maplibre.android.maps.MapLibreMapOptions.createFromAttributes(c).textureMode(true).logoEnabled(false).compassEnabled(false).camera(org.maplibre.android.camera.CameraPosition.Builder().target(org.maplibre.android.geometry.LatLng(h?.first ?: 51.6, h?.second ?: 5.6)).zoom(if (h == null) 6.3 else 14.5).build())).apply { onCreate(null); onStart(); onResume()
            getMapAsync { k -> k.uiSettings.attributionGravity = android.view.Gravity.BOTTOM or android.view.Gravity.START; kaart = k
                var gebaar = false; k.addOnCameraMoveStartedListener { gebaar = it == org.maplibre.android.maps.MapLibreMap.OnCameraMoveStartedListener.REASON_API_GESTURE }
                k.addOnCameraIdleListener { val p = k.cameraPosition; p.target?.let { staat.midden = it.latitude to it.longitude }; if (gebaar) staat.schuin = p.tilt > 20 } } } }
    LaunchedEffect(kaart, staat.satelliet) { val k = kaart ?: return@LaunchedEffect; stijl = null
        k.setStyle(if (donker && !staat.satelliet) "https://tiles.openfreemap.org/styles/dark" else "https://tiles.openfreemap.org/styles/liberty") { s -> s.addSource(org.maplibre.android.style.sources.GeoJsonSource("ik")); s.addImage("ik", RitBeeld.icoon("stip", (44 * dpi).toInt()))
            if (staat.satelliet) Luchtfoto.leg(s) else if (donker) gebouwen(s)
            s.addLayer(org.maplibre.android.style.layers.SymbolLayer("l_ik", "ik").withProperties(org.maplibre.android.style.layers.PropertyFactory.iconImage("ik"), org.maplibre.android.style.layers.PropertyFactory.iconAllowOverlap(true))); stijl = s } }
    LaunchedEffect(kaart, staat.paneelHoog) { kaart?.uiSettings?.setAttributionMargins((10 * dpi).toInt(), 0, 0, staat.paneelHoog + (8 * dpi).toInt()) }
    LaunchedEffect(kaart, staat.schuin) { val k = kaart ?: return@LaunchedEffect; val p = k.cameraPosition
        if (staat.schuin != p.tilt > 20) k.animateCamera(org.maplibre.android.camera.CameraUpdateFactory.newCameraPosition(org.maplibre.android.camera.CameraPosition.Builder(p).tilt(if (staat.schuin) 60.0 else 0.0).bearing(0.0).build()), 800) }
    DisposableEffect(v) { onDispose { v.onPause(); v.onStop(); v.onDestroy() } }
    LaunchedEffect(stijl, staat.hier) { val h = staat.hier; if (h != null) stijl?.getSourceAs<org.maplibre.android.style.sources.GeoJsonSource>("ik")?.setGeoJson(org.maplibre.geojson.Point.fromLngLat(h.second, h.first)) }
    LaunchedEffect(kaart, staat.naarMij) { val h = staat.hier; if (h != null && staat.naarMij > 0) kaart?.animateCamera(org.maplibre.android.camera.CameraUpdateFactory.newCameraPosition(org.maplibre.android.camera.CameraPosition.Builder().target(org.maplibre.android.geometry.LatLng(h.first, h.second)).zoom(15.0).tilt(if (staat.schuin) 60.0 else 0.0).padding(0.0, 0.0, 0.0, staat.paneelHoog.toDouble()).build()), 700) }
    androidx.compose.ui.viewinterop.AndroidView({ v }, m) }
