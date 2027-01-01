package app.lrvdlinden.routevrij

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.util.Base64
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.MyLocation
import androidx.compose.material.icons.outlined.Phone
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.core.location.LocationListenerCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.location.LocationRequestCompat
import java.util.Locale

fun bordBeeld(b: NaviBord): android.graphics.Bitmap? = b.beeld?.let { runCatching { Base64.decode(it, Base64.DEFAULT).let { d -> BitmapFactory.decodeByteArray(d, 0, d.size, BitmapFactory.Options().apply { inScaled = false }) } }.getOrNull() }

/** Het tekstbord dat eraan komt: het echte beeld van nu, met ernaast wat het voor jou betekent. `mijn`: de regel met jouw route. */
@Composable fun BordKaart(b: NaviBord, over: Double, mijn: Int? = null) {
    val beeld = remember(b.beeld) { bordBeeld(b)?.asImageBitmap() }; val breed = beeld != null && beeld.width > beeld.height * 2.6; val kop = if (over > 30) tr("Bord over %1", NaviTekst.afstand(over)) else tr("Bord")
    val m = Modifier.fillMaxWidth().shadow(10.dp, RoundedCornerShape(24.dp)).background(if (b.letOp) K.bezetVlak else K.vlak, RoundedCornerShape(24.dp)).clearAndSetSemantics { contentDescription = "$kop. ${b.zin ?: b.regels.joinToString(", ")}" }.padding(12.dp)
    if (breed) Column(m, Arrangement.spacedBy(10.dp)) { Scherm(b, beeld, Modifier.fillMaxWidth()); Uitleg(b, kop, mijn) }
    else Row(m, Arrangement.spacedBy(12.dp)) { Scherm(b, beeld, Modifier.width(142.dp)); Box(Modifier.weight(1f)) { Uitleg(b, kop, mijn) } }
}
/** Op een laag scherm: alleen wat erop staat. */
@Composable fun BordRegel(b: NaviBord, over: Double) = Column(Modifier.fillMaxWidth().shadow(8.dp, RoundedCornerShape(20.dp)).background(if (b.letOp) K.bezetVlak else K.vlak, RoundedCornerShape(20.dp)).semantics(mergeDescendants = true) {}.padding(14.dp, 8.dp)) {
    Text(if (over > 30) tr("Bord over %1", NaviTekst.afstand(over)) else tr("Bord"), color = if (b.letOp) K.bezetTekst else K.grijs, fontSize = 13.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    Text(if (b.zin == null && b.tijden.isNotEmpty()) b.tijden.take(3).joinToString(", ") { "${it.weg.ifEmpty { it.naar }} ${it.min?.let { m -> "$m min" } ?: "-"}" } else b.kort, color = if (b.letOp) K.bezetKlein else K.tekst, fontSize = 15.sp, lineHeight = 19.sp, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis) }
@Composable private fun Scherm(b: NaviBord, i: ImageBitmap?, m: Modifier) = Box(m.heightIn(max = 108.dp).background(Color.Black, RoundedCornerShape(10.dp)).padding(6.dp), Alignment.Center) {
    if (i != null) Image(i, null, Modifier.fillMaxWidth(), contentScale = ContentScale.Fit, filterQuality = FilterQuality.None)
    else Column { b.regels.forEach { Text(it, color = Color(0xFFFFDB8C), fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, fontSize = 12.sp, lineHeight = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis) } } }
@Composable private fun Uitleg(b: NaviBord, kop: String, mijn: Int?) = Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
    Text(kop, color = if (b.letOp) K.bezetTekst else K.grijs, fontSize = 15.sp, lineHeight = 19.sp, fontWeight = FontWeight.SemiBold)
    if (b.letOp && b.zin != null) Text(b.zin, color = K.bezetKlein, fontSize = 17.sp, lineHeight = 21.sp, fontWeight = FontWeight.Bold, maxLines = 4, overflow = TextOverflow.Ellipsis)
    else b.tijden.take(3).forEachIndexed { i, t -> val k = if (i == mijn) Inkt else K.tekst
        Row(Modifier.fillMaxWidth().background(if (i == mijn) Limoen else K.grond, RoundedCornerShape(9.dp)).padding(9.dp, 4.dp), Arrangement.spacedBy(6.dp)) { Text(t.weg.ifEmpty { t.naar }, Modifier.weight(1f), k, fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis); Text(t.min?.let { "$it min" } ?: "-", color = k, fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.Bold, maxLines = 1) } }
}

/** Een hectometerbordje zoals langs de weg: de weg in een rood of geel schildje, Re of Li rechtsboven, het getal eronder. */
@Composable fun HectoBord(p: HectoPaal, maat: Float = 1f, m: Modifier = Modifier) { val groen = Color(0xFF0E6158); val n = p.weg.startsWith("N"); val d = LocalDensity.current
    fun g(x: Float) = (x * maat).dp
    @Composable fun T(t: String, x: Float, k: Color = Color.White, mm: Modifier = Modifier) = Text(t, mm, k, fontSize = with(d) { g(x).toSp() }, lineHeight = with(d) { g(x * 1.16f).toSp() }, fontWeight = FontWeight.ExtraBold, maxLines = 1, softWrap = false)
    Column(m.background(groen, RoundedCornerShape(g(7f))).padding(g(2f)).border(g(2f), Color.White, RoundedCornerShape(g(5f))).padding(g(8f), g(4f)).width(IntrinsicSize.Max).widthIn(min = g(68f)).clearAndSetSemantics { contentDescription = p.gesproken }, Arrangement.spacedBy(g(1f))) {
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            T(p.weg, 14f, if (n) Color.Black else Color.White, Modifier.background(if (n) Color(0xFFFFB02E) else Color(0xFFA80000), RoundedCornerShape(g(3f))).border(g(1f), if (n) Color.Black else Color.White, RoundedCornerShape(g(3f))).padding(g(5f), g(1f)))
            if (p.zijde.isNotEmpty()) T(p.zijde, 14f, mm = Modifier.padding(start = g(8f))) }
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(g(4f))) { T(p.getal, 24f); if (p.letter.isNotEmpty()) T(p.letter, 17f) } } }
/** Het paaltje tijdens het rijden. Tikken opent "Waar ben ik?". */
@Composable fun PaalKnop(p: HectoPaal, klik: () -> Unit) { val w = tr("Waar ben ik?"); HectoBord(p, 1f, Modifier.shadow(6.dp, RoundedCornerShape(7.dp)).clickable(onClickLabel = w, role = Role.Button, onClick = klik)) }
/** Een gevonden paal in de zoekresultaten. */
@Composable fun PaalRegel(p: HectoPaal, klik: () -> Unit) = Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = klik).semantics(mergeDescendants = true) {}.padding(12.dp, 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
    HectoBord(p); Column(Modifier.weight(1f)) { Text(p.kop, fontWeight = FontWeight.SemiBold); if (p.onder.isNotEmpty()) Klein(p.onder) } }

/** Waar sta ik precies? Voor pech of een noodgeval. Werkt zonder internet; je plek gaat nergens heen tot je hem zelf deelt. */
@SuppressLint("MissingPermission")
@Composable fun ColumnScope.WaarBenIk(staat: Staat, voorbeeld: Pair<Punt, Double>? = null) { val c = LocalContext.current; val rit = staat.rit
    fun mag() = listOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION).any { ContextCompat.checkSelfPermission(c, it) == PackageManager.PERMISSION_GRANTED }
    var toestemming by remember { mutableStateOf(mag()) }; var gevraagd by remember { mutableStateOf(false) }; var klaar by remember { mutableStateOf(Palen.klaar) }
    var plek by remember { mutableStateOf(voorbeeld?.first) }; var fout by remember { mutableDoubleStateOf(0.0) }
    // de laatste rijrichting zegt ook na het stoppen nog aan welke kant je staat
    var koers by remember { mutableStateOf(voorbeeld?.second ?: rit.v?.koers?.takeIf { rit.fase == Fase.RIJDEN } ?: rit.mee?.koers) }
    val vraag = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { toestemming = mag(); gevraagd = true }
    LaunchedEffect(Unit) { Palen.wacht(c); klaar = Palen.klaar; if (!toestemming && voorbeeld == null) vraag.launch(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)) }
    DisposableEffect(toestemming) {
        val lm = c.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val zet = { l: Location -> if (l.hasBearing() && l.speed > 2) koers = l.bearing.toDouble(); plek = Punt(l.latitude, l.longitude); fout = if (l.hasAccuracy()) l.accuracy.toDouble() else 0.0 }
        val luister = LocationListenerCompat { l -> zet(l) }
        if (toestemming && voorbeeld == null) runCatching {
            val b = lm.getProviders(true); (b.mapNotNull { runCatching { lm.getLastKnownLocation(it) }.getOrNull() }.maxByOrNull { it.time })?.takeIf { System.currentTimeMillis() - it.time < 30_000 }?.let(zet)
            listOf("fused", LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER).firstOrNull { it in b }?.let { LocationManagerCompat.requestLocationUpdates(lm, it, LocationRequestCompat.Builder(1000).setQuality(LocationRequestCompat.QUALITY_HIGH_ACCURACY).build(), ContextCompat.getMainExecutor(c), luister) } }
        onDispose { runCatching { LocationManagerCompat.removeUpdates(lm, luister) } }
    }
    val hier = plek; val paal = remember(hier, koers, klaar) { hier?.let { Palen.bij(it, koers) ?: Palen.bij(it, koers, 1000.0) } }; val ver = if (hier != null && paal != null) meters(hier.lat, hier.lon, paal.lat, paal.lon) else 0.0
    Groot(tr("Waar ben ik?"), maat = 28)
    Column(Modifier.fillMaxWidth().background(K.vlak, RoundedCornerShape(24.dp)).padding(18.dp), Arrangement.spacedBy(10.dp), Alignment.CenterHorizontally) {
        if (paal != null) {
            val lees = tr("Lees voor"); HectoBord(paal, 2.3f, Modifier.clickable(onClickLabel = lees, role = Role.Button) { rit.zegNu(tr("Je bent bij hectometerpaal %1. Gemeente %2.", paal.gesproken, paal.gemeente)) })
            Text(paal.kop, fontWeight = FontWeight.Bold, fontSize = 18.sp, textAlign = TextAlign.Center); if (paal.onder.isNotEmpty()) Klein(paal.onder)
            if (ver > 90) Text(tr("Deze paal staat %1 bij je vandaan", NaviTekst.afstand(ver)), color = K.bezetTekst, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
        } else if (hier != null && klaar) { Icon(Icons.Outlined.MyLocation, null, Modifier.size(34.dp), K.accent); Text(tr("Er is geen hectometerpaal bij je in de buurt."), fontWeight = FontWeight.Bold, textAlign = TextAlign.Center) }
        else if (!toestemming && gevraagd) Text(tr("We weten niet waar je bent. Zet je locatie aan."), fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        else { CircularProgressIndicator(color = K.accent); Text(tr("Je locatie zoeken"), fontWeight = FontWeight.Bold) }
        if (hier != null) { Klein(String.format(Locale.ROOT, "%.5f, %.5f", hier.lat, hier.lon)); if (fout > 40) Text(tr("Je locatie klopt nu op ongeveer %1", NaviTekst.afstand(fout)), color = K.bezetTekst, fontSize = 15.sp, textAlign = TextAlign.Center) }
    }
    fun bel(n: String) { runCatching { c.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$n")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } }
    val telefoon = remember { c.packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY) || voorbeeld != null }
    Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), Arrangement.spacedBy(10.dp)) {
        if (telefoon) Box(Modifier.weight(1f).fillMaxHeight().heightIn(min = 54.dp).clip(RoundedCornerShape(18.dp)).background(Color(0xFFC21C29)).clickable(role = Role.Button) { bel("112") }.padding(8.dp), Alignment.Center) { Text(tr("Bel 112"), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 17.sp, textAlign = TextAlign.Center) }
        if (hier != null) Knop(tr("Deel mijn plek"), Modifier.weight(1f).fillMaxHeight()) {
            val kaart = String.format(Locale.ROOT, "https://www.openstreetmap.org/?mlat=%.5f&mlon=%.5f#map=17/%.5f/%.5f", hier.lat, hier.lon, hier.lat, hier.lon)
            val t = (if (paal != null && ver <= 90) tr("Ik ben bij hectometerpaal %1 (gemeente %2).", paal.naam, paal.gemeente) else tr("Ik ben hier:")) + " " + kaart
            runCatching { c.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, t), null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } }
    }
    if (hier != null && voorbeeld == null) WaarExtra(staat, hier)
    Column(Modifier.fillMaxWidth().background(K.vlak, RoundedCornerShape(20.dp)).padding(16.dp), Arrangement.spacedBy(8.dp)) {
        Text(tr("Pech op de snelweg?"), fontWeight = FontWeight.Bold, fontSize = 17.sp)
        Text(tr("Zet je alarmlichten aan, stap rechts uit en wacht achter de vangrail. Noem aan de telefoon de weg, het nummer en links of rechts."), fontSize = 15.sp, lineHeight = 21.sp)
        Text(tr("Bel 112 bij acuut gevaar of als je op een open spitsstrook staat."), fontSize = 15.sp, lineHeight = 21.sp)
        // het nummer van Rijkswaterstaat helpt alleen in Nederland
        if (paal != null) { Text(tr("Is het op een andere manier onveilig, bel dan Rijkswaterstaat."), fontSize = 15.sp, lineHeight = 21.sp)
            if (telefoon) Row(Modifier.clip(RoundedCornerShape(12.dp)).clickable(role = Role.Button) { bel("08008002") }.heightIn(min = 48.dp).padding(end = 12.dp), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) { Icon(Icons.Outlined.Phone, null, tint = K.accent); Text("0800-8002", color = K.accent, fontWeight = FontWeight.Bold, fontSize = 17.sp) } }
    }
}
