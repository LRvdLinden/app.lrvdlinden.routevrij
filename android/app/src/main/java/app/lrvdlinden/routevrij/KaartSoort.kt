package app.lrvdlinden.routevrij

import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import org.maplibre.android.maps.Style
import org.maplibre.android.style.expressions.Expression.get
import org.maplibre.android.style.layers.FillExtrusionLayer
import org.maplibre.android.style.layers.PropertyFactory.*
import org.maplibre.android.style.sources.VectorSource

/** Hoe de kaart eruitziet. De code staat in NaviKeuzes: 'kaart' voor onderweg (ook Android Auto), 'begin' voor de kaart waar de app mee opent. */
object KaartSoort { const val NORMAAL = "normaal"; const val DRIED = "3d"; const val SATELLIET = "satelliet"; val ALLE = listOf(NORMAAL, DRIED, SATELLIET)
    fun naam(s: String) = when (s) { DRIED -> tr("3D"); SATELLIET -> tr("Satelliet"); else -> tr("Normaal") }
    /** Op een foto leest de lichte stijl het best: die krijgt witte namen. */
    fun stijl(s: String, donker: Boolean) = if (donker && s != SATELLIET) "https://tiles.openfreemap.org/styles/dark" else "https://tiles.openfreemap.org/styles/liberty"
    /** De donkere kaartstijl heeft zelf geen hoogte in de gebouwen; in 3D wil je die wel zien. */
    fun gebouwen(s: Style) { val id = s.sources.firstOrNull { it is VectorSource }?.id ?: return
        s.addLayer(FillExtrusionLayer("rv_3d", id).apply { sourceLayer = "building"; minZoom = 14f }.withProperties(fillExtrusionColor("#3B2F60"), fillExtrusionOpacity(.7f), fillExtrusionHeight(get("render_height")), fillExtrusionBase(get("render_min_height")))) }
    fun bron(g: Luchtfoto.Gebied?) = when (g) { Luchtfoto.Gebied.NEDERLAND -> "Beeldmateriaal.nl, PDOK (CC BY 4.0)"; Luchtfoto.Gebied.VLAANDEREN -> "Bron: Luchtopnamen Digitaal Vlaanderen"; null -> "" }
}

/** Ronde knop op de kaart: normaal, 3D of satelliet. */
@Composable fun KaartKeuze(gekozen: String, kies: (String) -> Unit) { var open by remember { mutableStateOf(false) }; val aan = gekozen != KaartSoort.NORMAAL; val uitleg = tr("Kaart"); val stand = KaartSoort.naam(gekozen)
    Box { Box(Modifier.size(48.dp).glas(K, CircleShape).then(if (aan) Modifier.background(if (K.donker) Limoen else Paars) else Modifier).clickable(role = Role.Button) { open = true }.semantics { contentDescription = uitleg; stateDescription = stand }, Alignment.Center) { Icon(Icons.Outlined.Layers, null, Modifier.size(22.dp), if (aan) (if (K.donker) Inkt else Color.White) else K.tekst) }
        DropdownMenu(open, { open = false }, containerColor = K.vlak) { KaartSoort.ALLE.forEach { s -> DropdownMenuItem({ Text(KaartSoort.naam(s), color = K.tekst, fontWeight = if (s == gekozen) FontWeight.Bold else FontWeight.Normal) }, { open = false; kies(s) },
            leadingIcon = { Icon(when (s) { KaartSoort.DRIED -> Icons.Outlined.ViewInAr; KaartSoort.SATELLIET -> Icons.Outlined.SatelliteAlt; else -> Icons.Outlined.Map }, null, tint = K.accent) }, trailingIcon = if (s == gekozen) ({ Icon(Icons.Outlined.Check, null, tint = K.accent) }) else null) } } } }
/** Dezelfde keuze in de instellingen. */
@Composable fun KaartPillen(kop: String, gekozen: String, kies: (String) -> Unit) { Text(kop, fontWeight = FontWeight.Bold); Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { KaartSoort.ALLE.forEach { s -> Pil(KaartSoort.naam(s), s == gekozen, Modifier.weight(1f)) { kies(s) } } } }

/** Eén keer, voor de eerste foto: wie ziet wat je bekijkt. */
@Composable fun FotoVraag(staat: Staat) { if (staat.vraagtFoto == null) return
    AlertDialog({ staat.vraagtFoto = null }, { TextButton({ staat.fotoAkkoord() }) { Text(tr("Zet aan"), fontWeight = FontWeight.Bold) } }, dismissButton = { TextButton({ staat.vraagtFoto = null }) { Text(tr("Annuleren")) } },
        title = { Groot(tr("Satellietbeeld aanzetten?"), maat = 24) }, text = { Text(tr("De foto's komen van de overheid: PDOK in Nederland en Digitaal Vlaanderen in België. Zij zien je IP-adres en welk stuk kaart je bekijkt. Digitaal Vlaanderen bewaart dat hooguit 90 dagen. Zonder satellietbeeld gaat er niets naar hen toe."), Modifier.verticalScroll(rememberScrollState())) }, containerColor = K.vlak) }
