package app.lrvdlinden.routevrij

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

val LIMIETEN = listOf(15, 30, 50, 60, 70, 80, 90, 100, 110, 120, 130)

/** Kies wat je ziet: grote ronde knoppen, acht op een bladzijde, geen tekst invoeren. */
@Composable fun ColumnScope.MeldInhoud(soorten: List<Pair<String, String>>, dicht: (() -> Unit)? = null, blad: Int = 0, beginLimiet: Boolean = false, meld: (String, Int?) -> Unit) {
    var limiet by remember { mutableStateOf(beginLimiet) }; val groot = LocalDensity.current.fontScale > 1.25f; val c = LocalConfiguration.current
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        if (limiet) IconButton({ limiet = false }) { Icon(Icons.AutoMirrored.Outlined.ArrowBack, tr("Terug"), tint = K.tekst) }
        Box(Modifier.weight(1f)) { Groot(if (limiet) tr("Welke snelheid geldt hier?") else tr("Melden"), maat = if (limiet) 23 else 28) }
        if (dicht != null) IconButton(dicht) { Icon(Icons.Outlined.Close, tr("Sluiten"), tint = K.tekst) }
    }
    val kies: (String) -> Unit = { if (it == "limiet") limiet = true else meld(it, null) }
    if (limiet) {
        LIMIETEN.chunked(if (c.screenWidthDp >= 560) 6 else 3).forEach { rij -> Row(Modifier.fillMaxWidth(), Arrangement.SpaceEvenly) { rij.forEach { n ->
            Box(Modifier.size(88.dp).clip(CircleShape).background(Color.White).border(10.dp, Color(0xFFC3261C), CircleShape).clickable(role = Role.Button) { meld("limiet", n) }.semantics { contentDescription = "$n km/u" }, Alignment.Center) { Text("$n", color = Inkt, fontWeight = FontWeight.ExtraBold, fontSize = with(LocalDensity.current) { (if (n > 99) 29.dp else 35.dp).toSp() }) } }
            repeat((if (c.screenWidthDp >= 560) 6 else 3) - rij.size) { Spacer(Modifier.size(88.dp)) } } }
        Klein(tr("Klopt de snelheid in de app niet? Kies wat er op het bord staat. We kijken het na en verbeteren de kaart."))
    } else {
        // bladeren alleen als acht knoppen passen; anders (liggend, tablet, grote letters) één lijst
        if (groot || c.screenWidthDp >= 560 || c.screenHeightDp < 620) { val n = if (c.screenWidthDp >= 560) 5 else if (groot) 1 else 2
            soorten.chunked(n).forEach { rij -> Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { rij.forEach { (w, t) -> MeldKnop(w, t, 78, Modifier.weight(1f), groot) { kies(w) } }; repeat(n - rij.size) { Spacer(Modifier.weight(1f)) } } }
        } else { val bladen = soorten.chunked(8); val pager = rememberPagerState(blad) { bladen.size }; val maat = if (c.screenHeightDp < 760) 76 else 94
            HorizontalPager(pager, Modifier.fillMaxWidth(), pageSpacing = 16.dp, verticalAlignment = Alignment.Top) { i -> Column(Modifier.fillMaxWidth().heightIn(min = (4 * (maat + 42)).dp), Arrangement.spacedBy(10.dp)) {
                bladen[i].chunked(2).forEach { rij -> Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) { rij.forEach { (w, t) -> MeldKnop(w, t, maat, Modifier.weight(1f)) { kies(w) } }; if (rij.size == 1) Spacer(Modifier.weight(1f)) } } } }
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally)) { bladen.indices.forEach { i -> Box(Modifier.size(9.dp).clip(CircleShape).background(if (i == pager.currentPage) K.tekst else K.grijs.copy(alpha = .4f))) } }
        }
        Klein(if (soorten.any { it.first == "flitser" }) tr("Meld alleen als het veilig kan. Een flitser is een snelheidscontrole.") else tr("Meld alleen als het veilig kan."))
    }
}
@Composable private fun MeldKnop(w: String, t: String, maat: Int, m: Modifier, groot: Boolean = false, klik: () -> Unit) = Column(m.clip(androidx.compose.foundation.shape.RoundedCornerShape(20.dp)).clickable(role = Role.Button, onClick = klik).padding(vertical = 2.dp), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
    Image(painterResource(beeldVan(w)), null, Modifier.size(maat.dp).shadow(4.dp, CircleShape)); Text(t, color = K.tekst, fontWeight = FontWeight.Bold, fontSize = 16.sp, maxLines = if (groot) 2 else 1, overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center) }
