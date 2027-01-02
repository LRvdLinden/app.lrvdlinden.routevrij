package app.lrvdlinden.routevrij

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.VolumeUp
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

val FLITS_UITLEG get() = tr("Werkt alleen in Nederland. In Duitsland, Frankrijk en Zwitserland zijn flitswaarschuwingen verboden. In Zwitserland mag een app die dit kan niet eens op je telefoon staan. Verwijder Routevrij voordat je Zwitserland in rijdt.")

@Composable fun IcoonBeeld(soort: String, maat: Dp) { val n = with(LocalDensity.current) { maat.roundToPx() }; Image(remember(soort, n) { RitBeeld.icoon(soort, n).asImageBitmap() }, null, Modifier.size(maat)) }

/** Instellingen > Navigatie. */
@Composable fun NaviPagina(staat: Staat, weg: () -> Unit) {
    val rit = staat.rit; val navi = staat.navi; val k = navi.keuzes; var uitleg by remember { mutableStateOf(false) }; var naam by remember { mutableStateOf<Opgeslagen?>(null) }
    fun zet(n: NaviKeuzes) = rit.zet(n)
    BackHandler { weg() }
    Box(Modifier.fillMaxSize().background(K.grond)) { Pagina {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) { GlasKnop(Icons.AutoMirrored.Outlined.ArrowBack, tr("Terug"), klik = weg); Groot(tr("Navigatie"), maat = 32) }
        Groot(tr("Jouw icoon"), maat = 22)
        NaviKeuzes.ICONEN.chunked(if (LocalDensity.current.fontScale > 1.25f) 2 else 4).forEach { rij -> Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { rij.forEach { (w, t) -> val aan = k.icoon == w; val v = RoundedCornerShape(20.dp)
            Column(Modifier.weight(1f).clip(v).background(if (aan) K.vrijVlak else K.vlak).border(2.dp, if (aan) K.accent else Color.Transparent, v).clickable(role = Role.RadioButton) { zet(k.copy(icoon = w)) }.semantics { selected = aan }.padding(vertical = 12.dp), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
                IcoonBeeld(w, 52.dp); Text(t, color = if (aan) K.vrijTekst else K.tekst, fontWeight = FontWeight.Bold, fontSize = 14.sp, maxLines = 1, softWrap = false) } } } }
        Groot(tr("Routes"), maat = 22)
        Vlak {
            Schakel(tr("Snelwegen vermijden"), tr("Over gewone wegen, meestal langzamer"), k.snelweg) { zet(k.copy(snelweg = it)) }
            Schakel(tr("Tol vermijden"), tr("Zonder tolwegen als dat kan"), k.tol) { zet(k.copy(tol = it)) }
            Schakel(tr("Veerponten vermijden"), tr("Liever om het water heen"), k.veer) { zet(k.copy(veer = it)) }
            Schakel(tr("Rustige route"), tr("Over wegen waar je hooguit 90 km/u rijdt"), k.rustig) { zet(k.copy(rustig = it)) }
            Schakel(tr("Zelf omrijden bij file"), tr("Als een andere route minstens 3 minuten scheelt"), k.omrijden) { zet(k.copy(omrijden = it)) }
        }
        Klein(tr("Vermijden lukt niet altijd. Zit er toch tol of een veerpont in de route, dan zie je dat voor je vertrekt."))
        Groot(tr("Kaart"), maat = 22)
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { Pil(tr("Rijrichting boven"), !k.noord, Modifier.weight(1f)) { zet(k.copy(noord = false)) }; Pil(tr("Noorden boven"), k.noord, Modifier.weight(1f)) { zet(k.copy(noord = true)) } }
        KaartPillen(tr("Kaart onderweg"), k.kaart) { staat.kiesKaart(true, it) }
        KaartPillen(tr("Kaart bij het openen"), k.begin) { staat.kiesKaart(false, it) }
        Groot(tr("Stem"), maat = 22)
        Vlak {
            Schakel(tr("Gesproken aanwijzingen"), tr("Muziek gaat even zachter"), !k.stil) { zet(k.copy(stil = !it)) }
            Schakel(tr("Alleen waarschuwingen"), tr("Geen afslagen, wel files en gevaar"), k.alleenLetOp, !k.stil) { zet(k.copy(alleenLetOp = it)) }
        }
        if (!k.stil) { Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { listOf(tr("Zacht"), tr("Normaal"), tr("Hard")).forEachIndexed { i, t -> Pil(t, k.volume == i, Modifier.weight(1f)) { zet(k.copy(volume = i)); rit.proefStem() } } } }
        Groot(tr("Waarschuwingen"), maat = 22)
        Vlak {
            Schakel(tr("Files"), tr("En langzaam rijdend verkeer"), k.files) { zet(k.copy(files = it)) }
            Schakel(tr("Ongevallen en pech"), tr("Ook slecht zicht, gladheid en iets op de weg"), k.ongevallen) { zet(k.copy(ongevallen = it)) }
            Schakel(tr("Wegwerk"), tr("Werkzaamheden op je route"), k.werk) { zet(k.copy(werk = it)) }
            Schakel(tr("Open bruggen"), tr("Een brug die open is of zo open gaat"), k.bruggen) { zet(k.copy(bruggen = it)) }
            Schakel(tr("Verkeerslichten tonen"), tr("De eerstvolgende twee, alleen in Nederland"), k.lichten) { zet(k.copy(lichten = it)) }
            Schakel(tr("Snelheid te hoog"), tr("Kleurt rood als je meer dan 5 km/u te hard rijdt"), k.teHard) { zet(k.copy(teHard = it)) }
            Schakel(tr("Flitspalen en trajectcontroles"), tr("Alleen in Nederland"), k.flits) { if (it) uitleg = true else zet(k.copy(flits = false)) }
        }
        Groot(tr("Borden en palen"), maat = 22)
        Klein(tr("Tekstborden boven de weg"))
        Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { BORDKEUZES.forEach { b -> Pil(bordKeuze(b), k.borden == b, Modifier.fillMaxWidth()) { zet(k.copy(borden = b)) } } }
        Vlak {
            Schakel(tr("Borden voorlezen"), tr("Alleen waarschuwingen"), k.bordStem, k.borden != "uit") { zet(k.copy(bordStem = it)) }
            Schakel(tr("Hectometerpaal tonen"), tr("Alleen in Nederland"), k.palen) { zet(k.copy(palen = it)) }
        }
        Klein(tr("Belangrijk is een afgesloten weg, een omleiding of werk. Reistijden zie je bij Alle borden. Werkt alleen in Nederland."))
        Groot(tr("Meldingen van anderen"), maat = 22)
        Vlak {
            Schakel(tr("Meldingen van anderen tonen"), tr("Wat andere gebruikers van Routevrij onderweg melden"), k.anderen) { zet(k.copy(anderen = it)) }
            Schakel(tr("Vraag mij om te bevestigen"), tr("Kort de vraag of iets er nog is"), k.bevestig, k.anderen) { zet(k.copy(bevestig = it)) }
        }
        Klein(tr("Als je iets meldt, bewaren we soort, plek, richting en tijd met een code die niet naar jou te herleiden is. Binnen 24 uur wissen we dat. Meld je een vaste flitspaal, verkeerscamera of maximumsnelheid, dan houden we plek, richting en dag langer vast voor de kaart, zonder code."))
        Groot(tr("Thuis en Werk"), maat = 22)
        Vlak(ruimte = 6.dp) { listOf(Triple(Staat.THUIS, navi.thuis, navi.thuisAdres), Triple(Staat.WERK, navi.werk, navi.werkAdres)).forEach { (t, p, a) -> Regel(if (t == Staat.THUIS) Icons.Outlined.Home else Icons.Outlined.WorkOutline, if (p != null) tr(t) else if (t == Staat.THUIS) tr("Thuis instellen") else tr("Werk instellen"), if (p == null) null else a?.regel?.ifEmpty { null } ?: tr("Tik om te wijzigen")) { staat.eigen = t } } }
        if (navi.routes.isNotEmpty()) { Groot(tr("Opgeslagen routes"), maat = 22)
            Vlak(ruimte = 6.dp) { navi.routes.forEach { r -> Row(Modifier.fillMaxWidth().padding(start = 12.dp), verticalAlignment = Alignment.CenterVertically) { Column(Modifier.weight(1f)) { Text(r.naam, fontWeight = FontWeight.SemiBold); Klein(routeOnder(r)) }
                IconButton({ naam = r }) { Icon(Icons.Outlined.Edit, tr("Hernoem %1", r.naam), tint = K.accent) }; IconButton({ navi.wisRoute(r.id) }) { Icon(Icons.Outlined.Delete, tr("Verwijder %1", r.naam), tint = K.grijs) } } } } }
        if (navi.recent.isNotEmpty()) Knop(tr("Wis recente bestemmingen"), Modifier.fillMaxWidth(), stil = true) { navi.wisRecent() }
        Klein(tr("Je plekken, ritten en waar je auto staat blijven op dit toestel."))
    } }
    if (uitleg) AlertDialog({ uitleg = false }, { TextButton({ uitleg = false; zet(k.copy(flits = true)) }) { Text(tr("Aanzetten"), fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton({ uitleg = false }) { Text(tr("Laat uit")) } }, title = { Groot(tr("Flitspalen en trajectcontroles"), maat = 24) }, text = { Text(FLITS_UITLEG) }, containerColor = K.vlak)
    naam?.let { r -> NaamVraag(tr("Route hernoemen"), r.naam, { naam = null }) { navi.hernoemRoute(r.id, it); naam = null } }
}
fun routeOnder(r: Opgeslagen) = listOfNotNull(r.doel.naam.takeIf { it != r.naam }, if (r.tussen.isEmpty()) null else if (r.tussen.size == 1) tr("1 tussenstop") else tr("%1 tussenstops", r.tussen.size), when (r.modus) { "fiets" -> tr("Fiets"); "lopen" -> tr("Lopen"); else -> null }).joinToString(", ").ifEmpty { tr("Auto") }
@Composable fun NaamVraag(kop: String, begin: String, weg: () -> Unit, klaar: (String) -> Unit) { var t by remember { mutableStateOf(begin) }
    AlertDialog(weg, { TextButton({ klaar(t) }, enabled = t.isNotBlank()) { Text(tr("Bewaar"), fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton(weg) { Text(tr("Annuleren")) } }, title = { Groot(kop, maat = 24) }, text = { OutlinedTextField(t, { t = it.take(60) }, label = { Text(tr("Naam")) }, singleLine = true, shape = RoundedCornerShape(16.dp)) }, containerColor = K.vlak) }
