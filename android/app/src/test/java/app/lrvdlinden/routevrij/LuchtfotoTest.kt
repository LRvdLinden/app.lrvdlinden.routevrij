package app.lrvdlinden.routevrij

import org.junit.Assert.*
import org.junit.Test

class LuchtfotoTest {
    private fun g(la: Double, lo: Double) = Luchtfoto.gebied(la, lo)
    @Test fun gebieden() {
        listOf(52.21 to 5.96, 53.08 to 4.80, 50.85 to 5.69, 53.18 to 7.20, 51.44 to 3.57).forEach { assertEquals(Luchtfoto.Gebied.NEDERLAND, g(it.first, it.second)) }
        listOf(51.05 to 3.72, 50.85 to 4.35, 50.75 to 5.78).forEach { assertEquals(Luchtfoto.Gebied.VLAANDEREN, g(it.first, it.second)) }
        listOf(50.46 to 4.86, 51.83 to 6.25, 50.94 to 6.96, 52.52 to 13.40).forEach { assertNull(g(it.first, it.second)) }
    }
    @Test fun tegels() { assertTrue(Luchtfoto.binnen(16, 33852, 21581)); assertFalse(Luchtfoto.binnen(8, 132, 84)); assertFalse(Luchtfoto.binnen(16, 33445, 21900)) }
    @Test fun witVanafDeRand() { val w = 8; val p = IntArray(64) { 0xFFFFFFFF.toInt() }
        for (x in 3..7) for (y in 0..7) p[y * w + x] = 0xFF406040.toInt(); p[3 * w + 5] = 0xFFFFFFFF.toInt()      // wit dak midden in de foto blijft staan
        assertEquals(40, Luchtfoto.wis(p, w, w)); assertEquals(0, p[0]); assertEquals(0xFFFFFFFF.toInt(), p[3 * w + 5]) }
}
