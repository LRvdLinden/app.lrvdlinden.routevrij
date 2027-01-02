package app.lrvdlinden.routevrij

import org.junit.After
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class) @Config(sdk = [34], application = RoutevrijApp::class)
class TaalTest {
    @After fun terug() { Taal.vast = "nl" }
    private fun <T> op(t: String, f: () -> T): T { Taal.vast = t; return f() }
    @Test fun codesBlijvenCodes() { for (t in Taal.TALEN) op(t) {      // een vertaald codewoord zou waarschuwingen en instellingen stilletjes stukmaken
        assertEquals(setOf("file", "ongeval", "pech", "obstakel", "kruis", "dicht", "brug", "zicht", "glad", "dier", "persoon", "wegdek", "hulpdienst"), Voortgang.LET_OP)
        assertEquals(listOf("flitser", "flitspaal", "pech", "ongeval", "werk", "file", "wegdek", "obstakel", "dier", "persoon", "spookrijder", "glad", "limiet", "verkeerscamera", "zicht"), Rit.MELDINGEN.map { it.first }); assertEquals(NaviKeuzes(rustig = true, tol = true), NaviKeuzes.lees(NaviKeuzes(rustig = true, tol = true).json()))
        assertTrue(Net.naviVraag(Punt(52.0, 5.0), Punt(53.0, 6.0), null, emptyList(), "auto", NaviKeuzes(rustig = true), emptySet()).let { it.getBoolean("rustig") && it.getString("taal") == t }) } }
    @Test fun gesproken() { val f = NaviFlits("a", "flitspaal", limiet = 80); val u = NaviMelding("x", "ongeval", "Unfall", 0.0, 0.0, 0, 0, 0, 0, null, null)
        assertEquals("Achtung. In 600 Metern kommt ein Blitzer. Das Tempolimit ist 80.", op("de") { flitsZin(f, 600.0) }); assertEquals("Attention. Dans 600 mètres, radar fixe. La vitesse maximale est de 80.", op("fr") { flitsZin(f, 600.0) }); assertEquals("Attention. Speed camera in 600 metres. The speed limit is 80.", op("en") { flitsZin(f, 600.0) })
        assertEquals("Achtung. In 800 Metern: Unfall.", op("de") { letOpZin(u, 800.0) }); assertEquals("Attention. Dans 800 mètres, accident.", op("fr") { letOpZin(u.copy(tekst = "Accident"), 800.0) }) }
    @Test fun lijsten() { assertEquals("Speed trap", op("en") { Rit.MELDINGEN[0].second }); assertEquals("Blitzer", op("de") { Rit.MELDINGEN[0].second }); assertEquals("1,2 km", op("de") { NaviTekst.afstand(1210.0) }); assertEquals("1.2 km", op("en") { NaviTekst.afstand(1210.0) }); assertEquals("Belgique", op("fr") { landNaam("BE") }) }
    @Test fun onbekendeTaalWordtEngels() { Taal.vast = null; java.util.Locale.setDefault(java.util.Locale("es", "ES")); assertEquals("en", Taal.code); assertEquals("Settings", tr("Instellingen")); java.util.Locale.setDefault(java.util.Locale.US) }
    @Test fun alleZinnenInVierTalen() { val o = org.json.JSONObject(RuntimeEnvironment.getApplication().assets.open("talen.json").bufferedReader().readText()); assertTrue(o.length() > 400); o.keys().forEach { k -> for (t in listOf("de", "fr", "en")) assertTrue("$k $t", o.getJSONObject(k).getString(t).isNotBlank()) } }
}
