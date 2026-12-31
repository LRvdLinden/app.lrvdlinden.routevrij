package app.lrvdlinden.routevrij

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import kotlin.random.Random

@RunWith(RobolectricTestRunner::class)
class NaviTest {
    @org.junit.Before fun nederlands() { Taal.vast = "nl" }
    private val a = leesNavi(javaClass.getResource("/navi.json")!!.readText())

    @Test fun lijnHeenEnTerug() { val r = a.routes[0]; assertEquals(r.lijn, vercijfer(ontcijfer(r.lijn))); assertEquals(r.m.toDouble(), Spoor(r).lengte, r.m * 0.01) }

    /** Rijdt de hele route Apeldoorn - Amersfoort met een onnauwkeurige gps en kijkt wat de stem zegt. */
    @Test fun heleRit() {
        val v = Voortgang(a.routes[0]); val s = v.spoor; val gek = Random(3); var m = 0.0; var rest = v.restSeconden + 60; val gezegd = ArrayList<Pair<Int, String>>(); var n = 0
        while (!v.er && n++ < 6000) {
            val kmu = if (m in 5500.0..42500.0) 100.0 else 45.0; m += kmu / 3.6; val p = s.plek(m); val q = s.plek(m + 10)
            v.gps(p.lat + gek.nextDouble(-8.0, 8.0) / 111_000, p.lon + gek.nextDouble(-8.0, 8.0) / 68_000, kmu / 3.6, koersVan(p, q), 8.0, true)
            assertEquals("plek", minOf(m, s.lengte), v.op, 40.0); assertTrue(v.restSeconden <= rest + 25); rest = v.restSeconden
            (v.zeggen + v.waarschuwen).forEach { gezegd += v.op.toInt() to it }; v.zeggen.clear(); v.waarschuwen.clear()
        }
        gezegd.forEach { println("${it.first} ${it.second}") }
        assertTrue(v.er); assertEquals(0, v.ernaast)
        val t = gezegd.map { it.second }
        assertTrue(t.any { it.startsWith("Over 800 meter, houd rechts aan, richting Zwolle en Amersfoort. Kies een van de twee rechter rijstroken.") })
        assertTrue(t.any { it == "Neem afslag 8, richting Amersfoort en Hoevelaken." }); assertTrue(t.any { it.startsWith("Op de rotonde: neem de derde afslag") })
        assertTrue(t.any { it.startsWith("Let op.") && "rechterrijstrook dicht" in it }); assertEquals("elke zin één keer per plek", t.size, gezegd.distinct().size); assertTrue("niet te veel praten: ${t.size}", t.size in 20..60)
    }
    @Test fun vanDeRouteAf() { val v = Voortgang(a.routes[0]); val p = v.spoor.plek(12000.0); v.gps(v.spoor.plek(8000.0).lat, v.spoor.plek(8000.0).lon, 25.0, null, 5.0, false)
        repeat(4) { v.gps(p.lat + 0.004, p.lon, 25.0, 0.0, 5.0, false) }; assertEquals(4, v.ernaast) }
    @Test fun matrixbordGaatVoor() { val v = Voortgang(a.routes[0]); for (m in 1..190) v.spoor.plek(m * 100.0).let { v.gps(it.lat, it.lon, 25.0, null, 5.0, false) }; assertEquals(70, v.limiet); assertEquals("ongeval", v.route.verkeer.first { it.op > 18300 }.soort) }
    @Test fun teksten() {
        assertEquals("1,2 km", NaviTekst.afstand(1210.0)); assertEquals("850 m", NaviTekst.afstand(840.0)); assertEquals("anderhalve kilometer", NaviTekst.gesproken(1500.0))
        val s = { g: String -> g.map { NaviStrook(listOf("recht"), it == '1', null) } }
        assertEquals("Kies een van de twee rechter rijstroken", NaviTekst.stroken(s("0011"))); assertEquals("Houd de linkerrijstrook aan", NaviTekst.stroken(s("100"))); assertEquals("Kies de tweede rijstrook van links", NaviTekst.stroken(s("010"))); assertNull(NaviTekst.stroken(s("11")))
        assertEquals("Rechterrijstrook dicht", NaviTekst.kruis(listOf("70", "70", "x"))); assertEquals("1 u 5 min", NaviTekst.duur(3900))
    }
    @Test fun uitdunnen() { val p = ontcijfer(a.routes[0].lijn); val d = uitgedund(p); assertTrue(d.size < p.size); assertEquals(p.first(), d.first()); assertEquals(p.last(), d.last()) }
}
