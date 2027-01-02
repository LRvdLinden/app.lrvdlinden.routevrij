package app.lrvdlinden.routevrij

import android.content.Intent
import androidx.car.app.model.*
import androidx.car.app.navigation.model.*
import androidx.car.app.testing.SessionController
import androidx.car.app.testing.TestCarContext
import androidx.car.app.testing.TestScreenManager
import androidx.car.app.ScreenManager
import androidx.lifecycle.Lifecycle
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper

/** Alle schermen van Android Auto: de bibliotheek keurt een ongeldig sjabloon af met een fout. */
@RunWith(RobolectricTestRunner::class) @Config(sdk = [34], application = RoutevrijApp::class)
class AutoTest {
    @org.junit.Before fun nederlands() { Taal.vast = "nl" }
    private val app get() = RuntimeEnvironment.getApplication() as RoutevrijApp
    private fun scherm(doe: (androidx.car.app.Screen) -> Unit) {
        val c = TestCarContext.createCarContext(app); niveau(c, 7); val s = SessionController(AutoSessie(), c, Intent().setComponent(android.content.ComponentName(app, AutoDienst::class.java)))
        s.moveToState(Lifecycle.State.RESUMED); ShadowLooper.idleMainLooper(); val m = c.getCarService(ScreenManager::class.java) as TestScreenManager; doe(m.top); s.moveToState(Lifecycle.State.DESTROYED)
    }
    private fun niveau(c: TestCarContext, n: Int) = c.updateHandshakeInfo(androidx.car.app.HandshakeInfo("test", n))
    private fun sjabloon(naam: String): Template { DemoRit.zet(app, naam); var t: Template? = null; scherm { t = it.onGetTemplate() }; return t!! }
    @Test fun lijst() { app.staat.rit.stop(); app.staat.hier = 52.2136 to 5.9545
        scherm { val t = it.onGetTemplate() as PlaceListNavigationTemplate; assertEquals(0, t.itemList!!.items.size) }
        // Thuis, Werk en recent, en ook zonder bekende plek keurt de bibliotheek het goed
        val n = app.staat.navi; n.zetThuis(Plek("thuis", "Thuis", 52.2, 5.9)); n.zetWerk(Plek("werk", "Werk", 52.1, 5.4)); n.bezocht(Plek("adres", "Markt 1", 52.0, 5.0))
        listOf(52.2136 to 5.9545, null).forEach { h -> scherm { app.staat.hier = h; val t = it.onGetTemplate() as PlaceListNavigationTemplate; assertEquals(3, t.itemList!!.items.size); assertEquals(2, t.actionStrip!!.actions.size) } }
        repeat(9) { i -> n.bezocht(Plek("adres", "Markt $i", 52.0 + i / 100.0, 5.0)) }; scherm { val t = it.onGetTemplate() as PlaceListNavigationTemplate; assertTrue(t.itemList!!.items.size <= 6); assertEquals("Recent en opgeslagen", (t.itemList!!.items.last() as Row).title.toString()) }; app.staat.wisAlles() }
    @Test fun rijden() = listOf("stad", "navi", "kruis", "file", "rijstrook", "afslag", "rotonde", "heel").forEach { n ->
        val t = sjabloon(n) as NavigationTemplate; val i = t.navigationInfo as RoutingInfo; assertNotNull(n, i.currentStep!!.maneuver); assertNotNull(t.destinationTravelEstimate)
        if (n == "rijstrook") { assertTrue(i.currentStep!!.lanes.isNotEmpty()); assertNotNull(i.currentStep!!.lanesImage) }
        if (n == "rotonde") assertTrue(i.currentStep!!.maneuver!!.roundaboutExitNumber >= 1)
        assertEquals(listOf("Melden", "Meer", "Stop"), t.actionStrip!!.actions.map { it.title.toString() }) }
    @Test fun nieuweRitschermen() { listOf("stops", "bevestig", "traject", "tehard", "flitspaal", "licht", "hulpdienst", "lopen").forEach { n -> assertNotNull(n, (sjabloon(n) as NavigationTemplate).navigationInfo) }
        val p = sjabloon("pauze") as NavigationTemplate; assertEquals("Gepauzeerd", (p.navigationInfo as MessageInfo).title.toString()); assertEquals("Hervatten", p.actionStrip!!.actions[0].title.toString())
        val e = sjabloon("er") as NavigationTemplate; assertEquals("Je bent er", (e.navigationInfo as MessageInfo).title.toString()); assertEquals(2, e.actionStrip!!.actions.size)
        val m = sjabloon("mee") as NavigationTemplate; assertEquals("Flitspaal", (m.navigationInfo as MessageInfo).title.toString()) }
    @Test fun drieRoutesMetKenmerk() { val t = sjabloon("drie") as RoutePreviewNavigationTemplate; val r = t.itemList!!.items.map { it as Row }; assertEquals(3, r.size); assertEquals("Zonder snelweg, met veerpont", r[1].texts[1].toString()); assertEquals("Kortste, bevat tol", r[2].texts[1].toString()) }
    /** Loopt met tikken door de lijsten: elk scherm moet geldig zijn en de juiste regels hebben. */
    @Test fun lijsten() { DemoRit.zet(app, "stops"); scherm { s -> val m = s.screenManager as TestScreenManager
        fun tik(naam: String) { val t = m.top.onGetTemplate(); val r = (t as ListTemplate).singleList!!.items.map { it as Row }.first { it.title.toString() == naam }; r.onClickDelegate!!.sendClick(object : androidx.car.app.OnDoneCallback {}); ShadowLooper.idleMainLooper() }
        fun knop(i: Int) { (m.top.onGetTemplate() as NavigationTemplate).actionStrip!!.actions[i].onClickDelegate!!.sendClick(object : androidx.car.app.OnDoneCallback {}); ShadowLooper.idleMainLooper() }
        fun wakker() = m.screensPushed.forEach { if (it.lifecycle.currentState == Lifecycle.State.INITIALIZED) androidx.car.app.testing.ScreenController(it).moveToState(Lifecycle.State.STARTED) }
        fun regels() = (m.top.onGetTemplate() as ListTemplate).singleList!!.items.map { (it as Row).title.toString() }
        fun rooster() = (m.top.onGetTemplate() as GridTemplate).singleList!!.items.map { it as GridItem }
        knop(0); val alles = ArrayList<String>(); while (true) { val r = rooster(); assertTrue(r.size <= 6); if (r.last().title.toString() != "Volgende") { alles += r.map { it.title.toString() }; break }; alles += r.dropLast(1).map { it.title.toString() }; r.last().onClickDelegate!!.sendClick(object : androidx.car.app.OnDoneCallback {}); ShadowLooper.idleMainLooper() }
        assertEquals(Rit.MELDINGEN.map { it.second }, alles)
        wakker(); m.popToRoot(); knop(1); assertTrue("Sla volgende stop over" in regels()); tik("Stop langs de route"); assertEquals(Rit.LANGS.map { it.second }, regels()); tik("Koffie"); assertNotNull(m.top.onGetTemplate())
        wakker(); m.popToRoot(); assertTrue(m.top.onGetTemplate() is NavigationTemplate) } }
    /** Op een ouder autoscherm bestaan er geen waarschuwingen over de kaart: dan is het een kort bericht, en de rit blijft werken. */
    @Test fun oudAutoscherm() { DemoRit.zet(app, "flitspaal"); val c = TestCarContext.createCarContext(app); niveau(c, 1); val s = SessionController(AutoSessie(), c, Intent().setComponent(android.content.ComponentName(app, AutoDienst::class.java))); s.moveToState(Lifecycle.State.RESUMED); ShadowLooper.idleMainLooper()
        val h = (c.getCarService(ScreenManager::class.java) as TestScreenManager).top; androidx.car.app.testing.ScreenController(h).moveToState(Lifecycle.State.RESUMED); ShadowLooper.idleMainLooper(); val t = h.onGetTemplate() as NavigationTemplate; assertNull(t.mapActionStrip); val a = c.getCarService(androidx.car.app.AppManager::class.java) as androidx.car.app.testing.TestAppManager; assertTrue(a.toastsShown.toString(), a.toastsShown.any { it.toString().startsWith("Flitspaal over ") }); s.moveToState(Lifecycle.State.DESTROYED) }
    @Test fun opdrachtVanDeAssistent() { app.staat.rit.stop(); val c = TestCarContext.createCarContext(app); val s = SessionController(AutoSessie(), c, Intent(androidx.car.app.CarContext.ACTION_NAVIGATE, android.net.Uri.parse("geo:0,0?q=52.1,5.2(Markt)")).setComponent(android.content.ComponentName(app, AutoDienst::class.java))); s.moveToState(Lifecycle.State.RESUMED)
        assertEquals("Markt", app.staat.rit.doel?.naam); assertNotEquals(Fase.RIJDEN, app.staat.rit.fase); s.moveToState(Lifecycle.State.DESTROYED); app.staat.rit.stop() }
}
