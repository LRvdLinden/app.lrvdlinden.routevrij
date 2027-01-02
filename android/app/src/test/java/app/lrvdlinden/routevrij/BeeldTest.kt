package app.lrvdlinden.routevrij

import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.unit.dp
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Maakt schermafbeeldingen in de map RV_BEELD, in de taal RV_TAAL. Zonder die map slaat hij over. De kaart zelf ontbreekt: die heeft een echt toestel nodig. */
@RunWith(RobolectricTestRunner::class) @GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = RoutevrijApp::class, qualifiers = "w400dp-h866dp-xhdpi")
class BeeldTest {
    private val map = System.getenv("RV_BEELD"); private val taal = System.getenv("RV_TAAL") ?: "nl"
    @org.junit.Before fun strak() { org.junit.Assume.assumeTrue(map != null); Taal.vast = taal; android.provider.Settings.Global.putFloat(org.robolectric.RuntimeEnvironment.getApplication().contentResolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 0f) }
    @get:Rule val r = createAndroidComposeRule<androidx.activity.ComponentActivity>()
    private val app get() = r.activity.application as RoutevrijApp
    private fun bewaar(naam: String) = r.runOnUiThread { val v = r.activity.window.decorView; val b = Bitmap.createBitmap(v.width, v.height, Bitmap.Config.ARGB_8888); v.draw(android.graphics.Canvas(b)); File(map, "$taal-$naam.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) } }
    private fun toon(naam: String, donker: Boolean = false, f: @Composable () -> Unit) { r.setContent { RoutevrijThema(if (donker) "dark" else "light") { f() } }; r.mainClock.autoAdvance = false; r.mainClock.advanceTimeBy(1200); bewaar(naam) }
    private fun plekken() { val n = app.staat.navi; n.zetThuis(Plek("thuis", "Thuis", 52.21, 5.95)); n.bezocht(Plek("adres", "Grote Markt 1, Antwerpen", 51.22, 4.40)); n.bezocht(Plek("adres", "Domkloster 4, Köln", 50.94, 6.96)); app.staat.hier = 52.2136 to 5.9545 }
    private fun begin(naam: String, donker: Boolean = false, s: Stand = Stand(welkomKlaar = true), doe: (Staat) -> Unit = {}) { plekken(); doe(app.staat); toon(naam, donker) { Hoofd(app.staat, s) { m -> Box(m.background(Color(if (donker) 0xFF201838 else 0xFFDFE6D8))) } } }
    private fun rit(naam: String, scherm: String, donker: Boolean = false) { if (scherm.startsWith("bord")) DemoBorden.zet(app, scherm == "bordtijd") else DemoRit.zet(app, scherm); toon(naam, donker) { RitScherm(app.staat, app.opslag.stand.value) { m, _, _, _ -> Box(m.background(Color(if (donker) 0xFF201838 else 0xFFDFE6D8))) } } }
    private fun blad(naam: String, donker: Boolean = false, f: @Composable ColumnScope.() -> Unit) = toon(naam, donker) { Column(Modifier.fillMaxSize().background(K.grond).padding(20.dp), Arrangement.spacedBy(12.dp), content = f) }
    @Test fun beginLicht() = begin("begin"); @Test fun beginDonker() = begin("begin-donker", true)
    @Test fun beginFoto() = begin("begin-foto") { it.navi.zet(NaviKeuzes(begin = "satelliet", foto = true)); it.midden = 52.21 to 5.96 }; @Test fun beginVlaanderen() = begin("begin-vlaanderen", true) { it.navi.zet(NaviKeuzes(begin = "satelliet", foto = true)); it.midden = 51.05 to 3.72 }; @Test fun beginGeenFoto() = begin("begin-geenfoto") { it.navi.zet(NaviKeuzes(begin = "satelliet", foto = true)); it.midden = 50.94 to 6.96 }; @Test fun fotoVraag() = begin("begin-fotovraag") { it.vraagtFoto = false }
    @Test fun welkom() = begin("welkom", s = Stand())
    @Test fun instellingen() = begin("instellingen") { it.instellingen = true }
    @Test fun privacy() = begin("privacy") { it.privacy = true }; @Test fun privacyDonker() = begin("privacy-donker", true) { it.privacy = true }
    @Test fun navigatie() = begin("navigatie") { it.naviPagina = true }
    @Test fun keuze() = rit("keuze", "keuze"); @Test fun drie() = rit("drie", "drie"); @Test fun navi() = rit("navi", "navi"); @Test fun rijstrook() = rit("rijstrook", "rijstrook", true); @Test fun file() = rit("file", "file"); @Test fun rotonde() = rit("rotonde", "rotonde")
    @Test fun er() = rit("er", "er"); @Test fun mee() = rit("mee", "mee", true); @Test fun traject() = rit("traject", "traject"); @Test fun bevestig() = rit("bevestig", "bevestig"); @Test fun pauze() = rit("pauze", "pauze")
    @Test @Config(sdk = [34], qualifiers = "w320dp-h600dp-xhdpi", fontScale = 1.5f) fun beginKlein() = begin("begin-klein")
    @Test @Config(sdk = [34], qualifiers = "w320dp-h600dp-xhdpi", fontScale = 1.5f) fun naviKlein() = rit("navi-klein", "navi")
    @Test @Config(sdk = [34], qualifiers = "w891dp-h411dp-land-xhdpi") fun liggend() = rit("liggend", "rijstrook")
    @Test fun bestemming() = blad("bestemming") { remember { plekken() }; BestemmingInhoud(app.staat, false, {}) {} }
    @Test fun melden() = blad("melden") { MeldInhoud(Rit.MELDINGEN, {}) { _, _ -> } }; @Test fun melden2() = blad("melden2", true) { MeldInhoud(Rit.MELDINGEN, {}, 1) { _, _ -> } }; @Test fun meldenLimiet() = blad("melden-limiet") { MeldInhoud(Rit.MELDINGEN, {}, 0, true) { _, _ -> } }
    @Test fun vertrek() = blad("vertrek") { VertrekInhoud(Vertrek(true, Vertrek.straks(9 * 60)), 3000, "Amersfoort", {}, {}) }
    @Test fun thuis() = blad("thuis") { EigenPlekInhoud("Thuis", null, false, Punt(52.2, 5.9), false, { _, _ -> }, {}) }

    // ---- borden en hectometerpalen
    @Test fun bord1() = rit("h-bord", "bord"); @Test fun bord2() = rit("h-bordtijd", "bordtijd", true)
    @Test @Config(sdk = [34], qualifiers = "w320dp-h600dp-xhdpi", fontScale = 1.5f) fun bordKlein() = rit("h-bord-klein", "bord")
    @Test @Config(sdk = [34], qualifiers = "w891dp-h411dp-land-xhdpi") fun bordLiggend() = rit("h-bord-liggend", "bord")
    private fun waar(naam: String, donker: Boolean, p: Boolean) { val w = if (p) Punt(51.37414, 5.52009) to 329.0 else Punt(51.05, 3.72) to 10.0; Palen.lees(r.activity.resources.openRawResource(R.raw.palen)); blad(naam, donker) { androidx.compose.foundation.layout.Column(androidx.compose.ui.Modifier, androidx.compose.foundation.layout.Arrangement.spacedBy(androidx.compose.ui.unit.Dp(12f))) { WaarBenIk(app.staat, w) } } }
    @Test fun waar1() = waar("h-waar", false, true); @Test fun waar2() = waar("h-waar-donker", true, true); @Test fun waar3() = waar("h-waar-buitenland", false, false)
    @Test @Config(sdk = [34], qualifiers = "w320dp-h1500dp-xhdpi", fontScale = 1.5f) fun waarKlein() = waar("h-waar-klein", false, true)
    @Test fun palen() { Palen.lees(r.activity.resources.openRawResource(R.raw.palen)); blad("h-palen") { androidx.compose.foundation.layout.Column(androidx.compose.ui.Modifier, androidx.compose.foundation.layout.Arrangement.spacedBy(androidx.compose.ui.unit.Dp(12f))) { Vlak { (Palen.zoek("A2 173,5") + Palen.zoek("N311 5")).forEach { PaalRegel(it) {} } } } } }
}
