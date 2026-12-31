package app.lrvdlinden.routevrij

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.activity.compose.BackHandler
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.*
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.Year

@Composable fun Pagina(m: Modifier = Modifier, inhoud: @Composable ColumnScope.() -> Unit) = Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), Alignment.TopCenter) {
    Column(m.widthIn(max = 620.dp).fillMaxWidth().statusBarsPadding().padding(20.dp, 20.dp, 20.dp, 0.dp), Arrangement.spacedBy(16.dp)) { inhoud(); Spacer(Modifier.navigationBarsPadding().height(20.dp)) }
}

/** Vraagt toestemming voor meldingen en doet dan iets; stuurt naar de instellingen als dat eerder geweigerd is. */
@Composable fun metMeldingen(): (() -> Unit) -> Unit {
    val c = LocalContext.current; var daarna by remember { mutableStateOf<(() -> Unit)?>(null) }
    val naarInstellingen = { runCatching { c.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, c.packageName)) }; Unit }
    val vraag = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { ja -> if (ja) daarna?.invoke() else naarInstellingen(); daarna = null }
    return { f -> when { Meldingen.mag(c) -> f(); Build.VERSION.SDK_INT >= 33 -> { daarna = f; vraag.launch(Manifest.permission.POST_NOTIFICATIONS) }; else -> naarInstellingen() } }
}

@Composable fun Regel(icoon: ImageVector, t: String, onder: String? = null, klik: () -> Unit) = Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = klik).heightIn(min = 52.dp).padding(12.dp, 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
    Icon(icoon, null, tint = K.accent); Column(Modifier.weight(1f)) { Text(t, fontWeight = FontWeight.SemiBold); onder?.let { Klein(it) } }; Icon(Icons.AutoMirrored.Outlined.KeyboardArrowRight, null, tint = K.grijs)
}
@Composable fun Schakel(t: String, onder: String, aan: Boolean, actief: Boolean = true, zet: (Boolean) -> Unit) = Row(Modifier.fillMaxWidth().clickable(actief, role = Role.Switch) { zet(!aan) }.padding(vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
    Column(Modifier.weight(1f)) { Text(t, fontWeight = FontWeight.Bold, color = if (actief) K.tekst else K.grijs); Klein(onder) }
    Switch(aan, null, enabled = actief, colors = SwitchDefaults.colors(checkedTrackColor = if (K.donker) Limoen else Paars, checkedThumbColor = if (K.donker) Inkt else Color.White, uncheckedTrackColor = K.lijn, uncheckedBorderColor = K.lijn, uncheckedThumbColor = if (K.donker) K.grijs else Color.White))
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable fun TijdKiezer(m: Int, weg: () -> Unit, kies: (Int) -> Unit) {
    val t = rememberTimePickerState(m / 60 % 24, m % 60, true)
    AlertDialog(weg, { TextButton({ kies(t.hour * 60 + t.minute) }) { Text("Klaar", fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton(weg) { Text("Annuleren") } }, text = { TimePicker(t) }, containerColor = K.vlak)
}

@Composable fun InstellingenScherm(staat: Staat, s: Stand, weg: () -> Unit) = Box(Modifier.fillMaxSize().background(K.grond)) { BackHandler { weg() }; Pagina {
    val c = LocalContext.current; var nieuw by remember { mutableStateOf(false) }
    fun web(u: String) = Staat.naar(c, Uri.parse(u))
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { GlasKnop(Icons.AutoMirrored.Outlined.ArrowBack, "Terug", klik = weg); Groot("Instellingen", maat = 32) }
    s.nieuweVersie?.let { Knop("Installeer versie $it", Modifier.fillMaxWidth(), Icons.Outlined.Download) { web("${Net.SITE}/android/") } }
    Vlak(ruimte = 6.dp) {
        Regel(Icons.Outlined.Navigation, "Navigatie", "Jouw icoon, routes, stem en waarschuwingen") { staat.naviPagina = true }
        Regel(Icons.Outlined.VisibilityOff, "Jouw privacy", "Wat je telefoon verlaat, en wat niet") { staat.privacy = true }
    }
    Groot("Weergave", maat = 22)
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { listOf("system" to "Automatisch", "light" to "Licht", "dark" to "Donker").forEach { (w, t) -> Pil(t, s.weergave == w, Modifier.weight(1f)) { staat.opslag.wijzig { it.copy(weergave = w) } } } }
    if (Build.VERSION.SDK_INT >= 33) Vlak(ruimte = 6.dp) { Regel(Icons.Outlined.Language, "Taal", "Nederlands, Deutsch, Français of English") { runCatching { c.startActivity(Intent(Settings.ACTION_APP_LOCALE_SETTINGS, Uri.parse("package:${c.packageName}"))) } } }
    Groot("Over Routevrij", maat = 22)
    Vlak(ruimte = 6.dp) {
        Regel(Icons.Outlined.PrivacyTip, "Privacyverklaring") { web("${Net.SITE}/${webTaal()}privacy/") }
        Regel(Icons.AutoMirrored.Outlined.HelpOutline, "Support") { web("${Net.SITE}/${webTaal()}support/") }
        Regel(Icons.Outlined.AutoAwesome, "Wat is nieuw") { nieuw = true }
        Regel(Icons.Outlined.WavingHand, "Toon het welkomstscherm") { weg(); staat.opslag.wijzig { it.copy(welkomKlaar = false) } }
    }
    Klein("Kaart en routes: © OpenStreetMap-bijdragers, via OpenFreeMap en FOSSGIS. Verkeer: NDW, Autobahn GmbH en Vlaams Verkeerscentrum. Adressen in Nederland: PDOK, Kadaster.")
    Groot("Ontdekken", maat = 22); MeerApps { web("https://lrvdlinden.app") }
    Column(Modifier.fillMaxWidth().padding(vertical = 14.dp), Arrangement.spacedBy(5.dp), Alignment.CenterHorizontally) {
        Box(Modifier.size(64.dp).clip(RoundedCornerShape(15.dp)).background(Paars)) { Image(androidx.compose.ui.res.painterResource(R.drawable.ic_voor), null, Modifier.fillMaxSize().scale96()) }
        Spacer(Modifier.height(5.dp)); Klein("Versie: ${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})"); Klein("© ${Year.now().value} Routevrij")
    }
    if (nieuw) AlertDialog({ nieuw = false }, { TextButton({ nieuw = false }) { Text("Sluiten") } }, title = { Groot("Wat is nieuw", maat = 26) }, containerColor = K.vlak, text = { Text("Dit is de eerste versie van Routevrij. Navigeren met stem, rijstroken en live verkeer, zonder account en zonder dat iemand je volgt.", Modifier.verticalScroll(rememberScrollState())) })
} }
/** De site is Nederlands op de hoofdmap en heeft een map per andere taal. */
fun webTaal() = if (Taal.code == "nl") "" else Taal.code + "/"

/** Eerlijk overzicht: wat blijft hier, wat gaat weg en naar wie. Klopt dit niet meer met de code, dan moet het hier ook anders. */
@Composable fun PrivacyScherm(staat: Staat, weg: () -> Unit) = Box(Modifier.fillMaxSize().background(K.grond)) { BackHandler { weg() }; var wis by remember { mutableStateOf(false) }; Pagina {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { GlasKnop(Icons.AutoMirrored.Outlined.ArrowBack, "Terug", klik = weg); Groot("Jouw privacy", maat = 32) }
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(K.vrijVlak).padding(20.dp), Arrangement.spacedBy(10.dp)) { Groot("Niemand volgt je rit", maat = 26, kleur = K.vrijTekst)
        listOf("Geen account", "Geen reclame", "Geen statistieken over jou", "Geen toestelcode bij je route").forEach { t -> Row(Modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(10.dp), Alignment.CenterVertically) { Icon(Icons.Outlined.Check, null, tint = K.vrijTekst); Text(t, color = K.vrijTekst, fontWeight = FontWeight.SemiBold) } } }
    Groot("Blijft op dit toestel", maat = 22)
    Vlak { Text("Thuis en werk, favorieten, recente bestemmingen, opgeslagen routes, je ritten en waar je auto staat.") }
    Groot("Verlaat je telefoon", maat = 22)
    Vlak { Column(verticalArrangement = Arrangement.spacedBy(14.dp)) { listOf(
        "Een route" to "Je beginpunt, stops en bestemming gaan naar onze server. Die vraagt de route op bij FOSSGIS in Duitsland, zonder te vertellen wie je bent. We bewaren niets.",
        "Verkeer onderweg" to "Elke paar minuten gaat het stuk route dat nog komt naar onze server. Bij Meerijden is dat je plek en rijrichting. We bewaren niets.",
        "Zoeken" to "Wat je typt gaat voor Nederland naar PDOK van het Kadaster en voor andere landen via onze server naar Photon.",
        "De kaart" to "OpenFreeMap levert de kaart en ziet je IP-adres en welk stuk kaart je bekijkt.",
        "Een melding" to "Alleen als je zelf iets meldt: soort, plek, richting en tijd, met een code die niet naar jou te herleiden is. Binnen 24 uur gewist.").forEach { (k, t) -> Column(verticalArrangement = Arrangement.spacedBy(3.dp)) { Text(k, fontWeight = FontWeight.Bold); Klein(t) } } } }
    Knop("Wis alles op dit toestel", Modifier.fillMaxWidth(), Icons.Outlined.Delete, stil = true) { wis = true } }
    if (wis) AlertDialog({ wis = false }, { TextButton({ wis = false; staat.wisAlles(); staat.rit.zegBericht("Alles is gewist") }) { Text("Wis alles", color = K.bezetTekst, fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton({ wis = false }) { Text("Annuleren") } }, title = { Groot("Alles wissen?", maat = 24) }, text = { Text("Thuis, werk, favorieten, routes en instellingen verdwijnen. Dit kun je niet terugdraaien.") }, containerColor = K.vlak)
}
private fun Modifier.scale96() = this.then(androidx.compose.ui.Modifier.requiredSize(96.dp))

@Composable fun MeerApps(klik: () -> Unit) {
    val d = K.donker; val accent = if (d) Color(0xFF8A9DFF) else Color(0xFF2747E8); val v = RoundedCornerShape(22.dp)
    Row(Modifier.fillMaxWidth().clip(v).background(if (d) Color(0xFF161B27) else Color.White).border(1.dp, if (d) Color(0xFF262D3D) else Color(0xFFDDE2EC), v).clickable(role = Role.Button, onClick = klik).padding(16.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
        Canvas(Modifier.size(56.dp).clip(RoundedCornerShape(13.dp)).background(Color(0xFF121726))) { scale(size.width / 512, androidx.compose.ui.geometry.Offset.Zero) {
            drawPath(Path().apply { moveTo(132f, 146f); lineTo(132f, 370f); lineTo(232f, 370f); moveTo(292f, 370f); lineTo(292f, 146f); lineTo(340f, 146f); arcTo(androidx.compose.ui.geometry.Rect(278f, 146f, 402f, 270f), -90f, 180f, false); lineTo(292f, 270f); moveTo(338f, 270f); lineTo(390f, 370f) }, Color.White, style = Stroke(46f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            drawCircle(Color(0xFF4C6BFF), 34f, androidx.compose.ui.geometry.Offset(404f, 126f)) } }
        Column(Modifier.weight(1f)) { Text("Meer apps van de ontwikkelaar", color = accent, fontWeight = FontWeight.Bold); Klein("Apps voor iPhone, iPad, Apple TV en Homey") }
        Text("Bekijk", Modifier.clip(CircleShape).background(accent).padding(14.dp, 7.dp), if (d) Color(0xFF0D1018) else Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
    }
}
