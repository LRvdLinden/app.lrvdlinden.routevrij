package app.lrvdlinden.routevrij

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Hectometerpalen en tekstborden. */
@RunWith(RobolectricTestRunner::class) @Config(sdk = [34], application = RoutevrijApp::class)
class BordTest {
    private val app get() = RuntimeEnvironment.getApplication() as RoutevrijApp
    @org.junit.Before fun palen() { Taal.vast = "nl"; if (!Palen.klaar) Palen.lees(app.resources.openRawResource(R.raw.palen)) }
    private val basis = leesNavi(javaClass.getResource("/navi.json")!!.readText()).routes[0]
    private val json = """[{"op":9000,"id":"b1","soort":"bord","tekst":"N3 dicht","lat":52.0,"lon":5.0,"koers":270,"bord":"letop","regels":["N3 DICHT"],"klopt":true,"zin":"N3 dicht: volg Breda","beeld":"x"},{"op":4000,"id":"b2","soort":"bord","tekst":"","lat":52.0,"lon":5.0,"bord":"tijd","regels":["A1 10 min"],"klopt":true,"tijden":[{"weg":"A1","naar":"Amersfoort","min":10},{"weg":"N2","naar":""}]},{"kapot":1}]"""

    @Test fun zoeken() {
        val l = Palen.zoek("a2 173,5"); assertEquals(listOf("A2 Li 173,5", "A2 Re 173,5"), l.map { it.naam }); assertEquals("Valkenswaard", l[0].gemeente)
        assertEquals(l[1], Palen.zoek("hectometerpaal A 2 rechts 173 komma 5").single()); assertEquals(l[0], Palen.zoek("A2 Li 173.5").single())
        assertNull(Palen.vraag("Dorpsstraat 12")); assertNull(Palen.vraag("7311 LG")); assertTrue(Palen.zoek("A2 9999").isEmpty()); assertTrue(Palen.zoek("N311 5").isNotEmpty()) }
    @Test fun juisteKant() {
        val l = Palen.zoek("A2 173,5"); for (p in l) { val q = Palen.bij(Punt(p.lat, p.lon), p.koers)!!; assertEquals(p.naam, q.naam); assertTrue(p.richting!!.startsWith("rijrichting ")) }
        // midden op de weg beslist je rijrichting
        val m = Punt((l[0].lat + l[1].lat) / 2, (l[0].lon + l[1].lon) / 2); assertEquals("Li", Palen.bij(m, l[0].koers)!!.zijde); assertEquals("Re", Palen.bij(m, l[1].koers)!!.zijde)
        assertNull(Palen.bij(Punt(51.05, 3.72), null)); assertNull(Palen.bij(Punt(50.94, 6.96), null)) }
    @Test fun lezen() { val l = leesBorden(org.json.JSONArray(json), 100); assertEquals(2, l.size); assertEquals(9100, l[0].op); assertTrue(l[0].letOp); assertEquals(270, l[0].koers); assertNull(l[1].tijden[1].min); assertEquals(10, l[1].tijden[0].min)
        assertTrue(NaviKeuzes().toont(l[0]) && !NaviKeuzes().toont(l[1]) && NaviKeuzes(borden = "alles").toont(l[1]) && !NaviKeuzes(borden = "uit").toont(l[0]))
        assertEquals(NaviKeuzes(borden = "alles", bordStem = false, palen = false), NaviKeuzes.lees(NaviKeuzes(borden = "alles", bordStem = false, palen = false).json())) }
    @Test fun onderweg() {
        val r = basis.copy(borden = leesBorden(org.json.JSONArray(json)).sortedBy { it.op }, verkeer = emptyList()); val v = Voortgang(r); val gezegd = ArrayList<String>(); val gezien = HashSet<String>(); var m = 0.0; var t = 0L
        while (m < 10_000) { m += 25; t += 1000; val p = v.spoor.plek(m); v.gps(p.lat, p.lon, 25.0, null, 5.0, true, t); gezegd += v.waarschuwen; v.waarschuwen.clear(); v.bord?.let { gezien += it.id } }
        assertEquals(setOf("b1"), gezien); assertEquals(1, gezegd.size); assertTrue(gezegd[0], gezegd[0].startsWith("Let op. Over anderhalve kilometer ") && gezegd[0].endsWith("staat op het bord: N3 dicht: volg Breda.")); assertNull(v.bord)
        assertEquals(0, r.rij(r.borden[0], v.spoor)) }
    @Test fun meerijden() {
        val sp = Spoor(basis); val q = sp.plek(9000.0); val w = sp.plek(9800.0); val k = koersVan(q, w); val b = leesBorden(org.json.JSONArray(json))[0].copy(lat = w.lat, lon = w.lon, koers = k.toInt())
        val m = Mee { NaviKeuzes() }; m.nieuw(Rondom(true, emptyList(), emptyList(), true, listOf(b))); m.gps(q.lat, q.lon, 27.0, k); assertEquals("b1", m.bord?.first?.id); assertEquals(1, m.waarschuwen.size)
        m.nieuw(Rondom(true, emptyList(), emptyList(), true, listOf(b.copy(koers = (k.toInt() + 180) % 360)))); m.gps(q.lat, q.lon, 27.0, k); assertNull(m.bord) }
    @Test fun voorbeeld() { DemoBorden.zet(app, false); val rit = app.staat.rit; assertEquals("d", rit.v!!.bord!!.id); assertEquals("A1", rit.hecto!!.weg); assertNotNull(bordBeeld(rit.v!!.bord!!)); rit.stop() }
    @Test fun vraag() { assertTrue(Net.naviVraag(Punt(52.0, 5.0), Punt(53.0, 6.0), 90, emptyList(), "auto", NaviKeuzes(), emptySet()).getBoolean("borden")); assertFalse(Net.naviVraag(Punt(52.0, 5.0), Punt(53.0, 6.0), 90, emptyList(), "fiets", NaviKeuzes(), emptySet()).getBoolean("borden")) }
}
