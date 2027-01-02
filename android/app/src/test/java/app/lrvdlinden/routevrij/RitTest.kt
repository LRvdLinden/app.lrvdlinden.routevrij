package app.lrvdlinden.routevrij

import android.content.Intent
import android.location.Location
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper
import java.time.ZoneId
import java.time.ZonedDateTime

/** Navigatie van 1.0.0 build 7: traject, stops, pauze, bewaarde rit, links, meerijden en meldingen. */
@RunWith(RobolectricTestRunner::class) @Config(sdk = [34], application = RoutevrijApp::class)
class RitTest {
    @org.junit.Before fun nederlands() { Taal.vast = "nl" }
    private val app get() = RuntimeEnvironment.getApplication() as RoutevrijApp
    private fun tekst(n: String) = javaClass.getResource("/$n")!!.readText()
    private val basis = leesNavi(tekst("navi.json")).routes[0]
    private val alles = NaviKeuzes(flits = true)
    private fun rijd(v: Voortgang, van: Double, tot: Double, kmu: Double, begin: Long): Long { var m = van; var t = begin; while (v.op < van - 300) { val p = v.spoor.plek(v.op + 200); v.gps(p.lat, p.lon, 30.0, null, 5.0, true, t) }
         while (m < tot) { m += kmu / 3.6; t += 1000; val p = v.spoor.plek(m); v.gps(p.lat, p.lon, kmu / 3.6, null, 5.0, true, t) }; return t }

    // ---- server

    @Test fun nieuweVelden() { val r = leesNavi(tekst("navi-v2.json")).routes[0]; assertEquals(setOf("flitser", "roodlicht", "traject"), r.flits.map { it.soort }.toSet()); assertTrue(r.lichten.size > 10 && r.lichten == r.lichten.sorted()); assertTrue(r.snelweg); val m = r.verkeer.first { it.gebruiker }; assertEquals(m.id, m.mid); assertEquals(2, m.n); assertEquals(1, r.stappen.count { it.soort == "stop" })
        val o = leesNavi(tekst("navi.json")).routes[0]; assertTrue(o.flits.isEmpty() && o.lichten.isEmpty() && o.kenmerk.isEmpty())
        val d = leesRond(tekst("rond.json")); assertTrue(d.inNl); val x = d.flits.first { it.soort == "traject" }; assertEquals(x.lengte.toDouble(), Spoor(ontcijfer(x.lijn!!)).lengte, x.lengte * .03); assertNull(x.stem)
        val g = leesGarages(tekst("parkeren.json")); assertNull(g[0].vrij); assertEquals("409 plekken, op 250 m", garageOnder(g[0])); assertEquals("279 van 279 plekken vrij, op 450 m", garageOnder(g[1])); assertEquals("Vol, op 450 m", garageOnder(g[1].copy(vrij = 0))); assertTrue(leesLangs(tekst("langs.json")).let { l -> l.isNotEmpty() && l.map { it.op } == l.map { it.op }.sorted() }) }
    @Test fun vraagAanDeServer() { val v = listOf(Via("Bakker", 52.1, 5.5))
        val o = Net.naviVraag(Punt(52.0, 5.0), Punt(53.0, 6.0), 90, v, "fiets", NaviKeuzes(tol = true, flits = true), setOf("veer", "tol")); assertEquals(3, o.getInt("v")); assertEquals("nl", o.getString("taal")); assertEquals("[\"tol\",\"veer\"]", o.getJSONArray("vermijd").toString()); assertFalse("flits alleen met de auto", o.getBoolean("flits")); assertEquals("stop", o.getJSONArray("via").getJSONObject(0).getString("soort")) }
    /** De belofte van de app: niets in een routevraag wijst naar jou, en ook de naam van een stop blijft hier. */
    @Test fun geenToestelcodeBijEenRoute() { app.staat.navi.nummer.let { n -> val o = Net.naviVraag(Punt(52.0, 5.0), Punt(53.0, 6.0), 90, listOf(Via("Dokter Jansen", 52.1, 5.5)), "auto", NaviKeuzes(), emptySet()).toString(); assertFalse(n in o); assertFalse("install" in o); assertFalse("Jansen" in o) } }
    @Test fun wereldAdressen() { val l = Net.leesWereld("""{"plekken":[{"naam":"Domkloster 4, 50667 Köln, Deutschland","straat":"Domkloster","nummer":"4","plaats":"Köln","land":"DE","lat":50.9413,"lon":6.958}]}"""); assertEquals("DE", l.single().land); val a = EigenAdres("Domkloster", "4", "Köln", "DE"); assertEquals(AdresUitslag.Gevonden(l), AdresZoeker.koppelBuitenland(a, l)) }
    @Test fun allesWissen() { val n = app.staat.navi; n.zetThuis(Plek("thuis", "Thuis", 52.0, 5.0)); n.bezocht(Plek("adres", "x", 52.0, 5.0)); val oud = n.nummer; app.staat.wisAlles(); assertNull(n.thuis); assertTrue(n.recent.isEmpty()); assertNull(NaviOpslag(app).thuis); assertNotEquals(oud, n.nummer) }

    // ---- traject en flits

    @Test fun trajectGemiddelde() {
        val r = basis.copy(flits = listOf(NaviFlits("t", "traject", 10_000, 6000, 100))); val v = Voortgang(r, keuzes = { alles })
        var t = rijd(v, 9000.0, 9950.0, 100.0, 1_000_000); assertNull(v.traject); assertNotNull(v.flits)
        t = rijd(v, 9950.0, 13_000.0, 120.0, t); assertEquals("t", v.traject!!.id); assertEquals(120.0, v.gemiddeld!!, 2.0)
        t = rijd(v, 13_000.0, 15_900.0, 80.0, t); val uren = 3000 / 120e3 + 2900 / 80e3; assertEquals(5.9 / uren, v.gemiddeld!!, 2.0)
        rijd(v, 15_900.0, 16_200.0, 80.0, t); assertNull(v.traject); assertNull(v.gemiddeld)
    }
    /** Nieuw verkeer of een nieuwe route mag de meting niet op nul zetten. */
    @Test fun trajectBlijftNaVerversen() { val m = TrajectMeting(); val r = basis.copy(flits = listOf(NaviFlits("t", "traject", 10_000, 6000, 100))); val v = Voortgang(r, HashSet(), m) { alles }; val t = rijd(v, 9950.0, 12_000.0, 90.0, 1_000_000); val voor = v.gemiddeld!!
        v.verkeer(NaviStand(emptyList(), listOf("NL"), emptyList(), null)); assertEquals("t", v.traject!!.id); assertEquals(voor, v.gemiddeld!!, .01)
        // een nieuwe route begint waar je bent: het traject ligt dan aan het begin
        val w = Voortgang(basis.copy(flits = listOf(NaviFlits("t", "traject", 0, 3950, 100))), HashSet(), m) { alles }; rijd(w, 0.0, 500.0, 90.0, t); assertEquals("t", w.traject!!.id); assertEquals(voor, w.gemiddeld!!, 3.0) }
    @Test fun flitsZinnen() { val r = basis.copy(flits = listOf(NaviFlits("a", "flitspaal", 12_000, 0, 100), NaviFlits("b", "flitser", 14_000), NaviFlits("c", "traject", 16_000, 2000, 100))); val gezegd = ArrayList<String>()
        val v = Voortgang(r, keuzes = { alles }); rijd(v, 9900.0, 10_000.0, 90.0, 0); var m = 10_000.0; while (m < 17_000) { m += 27; val p = v.spoor.plek(m); v.gps(p.lat, p.lon, 27.0, null, 5.0, true, m.toLong() * 37); gezegd += v.waarschuwen; v.waarschuwen.clear() }
        assertTrue(gezegd.toString(), "Let op. Over 600 meter een flitspaal. De maximumsnelheid is 100." in gezegd); assertTrue("Let op. Over 600 meter is een snelheidscontrole gemeld." in gezegd); assertTrue("Let op. Over 600 meter begint een trajectcontrole. De maximumsnelheid is 100." in gezegd); assertEquals(gezegd.size, gezegd.distinct().size)
        val uit = Voortgang(r); rijd(uit, 11_000.0, 11_700.0, 90.0, 0); assertNull("standaard uit", uit.flits); assertTrue(uit.waarschuwen.none { "flits" in it }) }
    /** Trajecten op de A2 bestaan uit delen die op elkaar aansluiten. */
    @Test fun aansluitendTraject() { val v = Voortgang(basis.copy(flits = listOf(NaviFlits("a", "traject", 12_000, 2000, 100), NaviFlits("b", "traject", 14_001, 2000, 100))), keuzes = { alles }); rijd(v, 11_000.0, 15_000.0, 100.0, 0); assertEquals(1, v.waarschuwen.count { "trajectcontrole" in it }); assertEquals("b", v.traject!!.id) }
    @Test fun verkeerslichtInDeZin() { val i = basis.stappen.indexOfFirst { it.zin.startsWith("Sla") && it.m > 300 }; val o = Spoor(basis).stapOp[i]; val v = Voortgang(basis.copy(lichten = listOf(o.toInt() + 20))); val l = ArrayList<String>(); var m = maxOf(0.0, o - 400)
        while (m < o) { m += 12; val p = v.spoor.plek(m); v.gps(p.lat, p.lon, 12.0, null, 5.0, true); l += v.zeggen; v.zeggen.clear() }
        assertTrue(l.toString(), l.any { it.contains("la bij de verkeerslichten ") }) }
    @Test fun spookrijderGaatVoor() { fun m(s: String, op: Int) = Spoor(basis).plek(op.toDouble()).let { NaviMelding(s, s, NaviTekst.standaard(s), it.lat, it.lon, op, 0, 0, 0, null, null) }
        val v = Voortgang(basis.copy(verkeer = listOf(m("verkeerscamera", 10_500), m("pech", 11_000), m("spookrijder", 14_000)))); rijd(v, 9900.0, 10_100.0, 90.0, 0); assertTrue(v.waarschuwen.first(), v.waarschuwen.first().contains("spookrijder") && "haal niet in" in v.waarschuwen.first()); assertEquals("pech", v.straks?.soort) }
    @Test fun wegwerkUitEnBrugAan() { fun m(s: String, g: Boolean = false) = NaviMelding(s, s, s, 0.0, 0.0, 0, 0, 0, 0, null, null, gebruiker = g)
        val k = NaviKeuzes(werk = false, files = false, anderen = false)
        assertFalse(k.toont(m("werk"))); assertFalse(k.toont(m("file"))); assertTrue(k.toont(m("brug"))); assertFalse(k.toont(m("pech", true))); assertTrue(k.toont(m("hulpdienst"))); assertTrue(k.toont(m("dicht"))) }
    @Test fun vraagNaEenMelding() { val x = Spoor(basis).plek(12_000.0); val r = basis.copy(verkeer = listOf(NaviMelding("m1", "pech", "Stilstaande auto", x.lat, x.lon, 12_000, 0, 0, 0, null, null, 2, true, "m1")))
        val v = Voortgang(r); rijd(v, 11_500.0, 12_030.0, 90.0, 0); assertTrue(v.voorbij.isEmpty()); rijd(v, 12_030.0, 12_300.0, 90.0, 0); assertEquals(listOf("m1"), v.voorbij.map { it.mid })
        val w = Voortgang(r, keuzes = { NaviKeuzes(bevestig = false) }); rijd(w, 11_500.0, 12_300.0, 90.0, 0); assertTrue(w.voorbij.isEmpty()) }

    // ---- stops

    private fun op(m: Double, naam: String) = Spoor(basis).plek(m).let { Via(naam, it.lat, it.lon) }
    @Test fun nieuweStopOpDeRoute() { val s = Spoor(basis); val l = listOf(op(8000.0, "a"), op(30_000.0, "b")); val van = s.plek(0.0); val naar = s.plek(s.lengte)
        assertEquals(listOf("a", "x", "b"), Stops.plaats(l, op(20_000.0, "x"), s, 0.0, van, naar).map { it.naam }); assertEquals(listOf("x", "a", "b"), Stops.plaats(l, op(3000.0, "x"), s, 0.0, van, naar).map { it.naam }); assertEquals(listOf("a", "x", "b"), Stops.voegIn(l, op(20_000.0, "x"), van, naar).map { it.naam }) }
    @Test fun schuiven() { val l = listOf(op(1.0, "a"), op(2.0, "b"), op(3.0, "c")); assertEquals(listOf("b", "c", "a"), Stops.schuif(l, 0, 2).map { it.naam }); assertEquals(listOf("c", "a", "b"), Stops.schuif(l, 2, 0).map { it.naam }); assertEquals(l, Stops.schuif(l, 0, 3)) }

    // ---- rit

    private fun plek(p: Punt, ms: Double, t: Long = System.currentTimeMillis()) = Location("t").apply { latitude = p.lat; longitude = p.lon; speed = ms.toFloat(); accuracy = 5f; time = t }
    @Test fun tussenstopGehaaldEnBewaard() { DemoRit.zet(app, "stops"); val r = app.staat.rit; val s = r.via.first(); assertEquals(1, r.via.size)
        r.verwerk(plek(Punt(s.lat, s.lon), 1.0)); assertTrue(r.via.isEmpty()); assertEquals(Fase.RIJDEN, r.fase); assertTrue(app.staat.navi.rit!!.via.isEmpty()); r.stop() }
    @Test fun tussenstopVoorbijgereden() { DemoRit.zet(app, "stops"); val r = app.staat.rit; val g = r.v!!; val o = g.spoor.stapOp[g.route.stappen.indexOfFirst { it.soort == "stop" }]; var m = g.op; while (m < o + 60) { m += 30; r.verwerk(plek(g.spoor.plek(m), 30.0)) }; assertEquals(1, r.via.size); repeat(3) { m += 30; r.verwerk(plek(g.spoor.plek(m), 30.0)) }; assertTrue(r.via.isEmpty()); r.stop() }
    @Test fun voorstelVervaltBijNieuweStop() { DemoRit.zet(app, "file"); val r = app.staat.rit; assertNotNull(r.voorstel); val p = r.v!!.spoor.plek(35_000.0); r.voegToe(Plek("adres", "Bakker", p.lat, p.lon)); assertNull(r.voorstel); assertEquals("Bakker", r.via.last().naam); r.stop()
        DemoRit.zet(app, "file"); r.zetTussen(listOf(Via("Bakker", p.lat, p.lon))); assertNull(r.voorstel); r.stop() }
    @Test fun bewaardeRitBlijftNaMislukken() { DemoRit.zet(app, "stops"); val r = app.staat.rit; r.pauzeer(); val b = app.staat.navi.rit!!; r.stop(); app.staat.navi.bewaarRit(b); r.verder(b); assertEquals("geen toestemming voor locatie", Fase.FOUT, r.fase); assertEquals(b, app.staat.navi.rit); r.opnieuw(); assertEquals(Fase.FOUT, r.fase); assertEquals("nog steeds met de stops", b.via, r.via); r.stop(); assertEquals(b, app.staat.navi.rit); app.staat.navi.bewaarRit(null) }
    @Test fun pauzeEnHervatten() { DemoRit.zet(app, "navi"); val r = app.staat.rit; val op = r.v!!.op; r.pauzeer(); assertTrue(r.gepauzeerd); assertFalse(r.onderweg); assertEquals("bewaard", r.doel, app.staat.navi.rit!!.doel)
        r.verwerk(plek(r.v!!.spoor.plek(op + 500), 30.0)); assertEquals("staat stil", op, r.v!!.op, 0.0); r.hervat(); assertFalse(r.gepauzeerd); r.verwerk(plek(r.v!!.spoor.plek(op + 500), 30.0)); assertEquals(op + 500, r.v!!.op, 5.0); r.stop() }
    @Test fun bewaardeRit() { DemoRit.zet(app, "stops"); val r = app.staat.rit; r.pauzeer(); val b = NaviOpslag(app).rit!!; assertEquals("Kamp 12, Amersfoort", b.doel.naam); assertEquals("Bakker Bart, Barneveld", b.via.single().naam); assertTrue(b.geldig(b.at + 5 * 3600_000L)); assertFalse(b.geldig(b.at + 7 * 3600_000L)); assertFalse(b.geldig(b.at - 1000))
        assertEquals(b, leesRit(b.json())); assertNull(leesRit("kapot")); r.stop(); assertNull("gestopt = weg", app.staat.navi.rit) }
    @Test fun aankomst() { DemoRit.zet(app, "rotonde"); val r = app.staat.rit; val g = r.v!!; var m = g.op; while (r.fase == Fase.RIJDEN && m < g.spoor.lengte + 100) { m += 8; r.verwerk(plek(g.spoor.plek(m), 8.0)) }; assertEquals(Fase.ER, r.fase); assertTrue(r.aankomstVan!!.meters > 40_000); assertNull(app.staat.navi.rit)
        r.parkeer(); assertNotNull(app.staat.navi.auto); r.stop(); app.staat.navi.parkeer(null) }
    @Test fun vertrekken() { val v = Vertrek(true, 9 * 3600_000L); assertEquals(8 * 3600_000L + 600_000, v.vertrek(3000)); assertEquals(9 * 3600_000L, v.er(3000)); val z = ZoneId.of("Europe/Amsterdam"); val nu = ZonedDateTime.of(2026, 12, 30, 17, 0, 0, 0, z)
        assertEquals(31, java.time.Instant.ofEpochMilli(Vertrek.straks(9 * 60, nu)).atZone(z).dayOfMonth); assertEquals(30, java.time.Instant.ofEpochMilli(Vertrek.straks(18 * 60, nu)).atZone(z).dayOfMonth) }
    @Test fun herinnering() { Shadows.shadowOf(app).grantPermissions(android.Manifest.permission.POST_NOTIFICATIONS); val g = Gepland(Plek("a", "Markt 1", 52.0, 5.0), emptyList(), "auto", System.currentTimeMillis() + 3600_000, System.currentTimeMillis() + 7200_000); Herinnering.zet(app, g); val m = Shadows.shadowOf(app.getSystemService(android.app.AlarmManager::class.java)); assertEquals(g.vertrek - Vertrek.VOORAF, m.nextScheduledAlarm!!.triggerAtTime)
        assertEquals(g, NaviOpslag(app).gepland); Herinnering().onReceive(app, Intent("app.lrvdlinden.routevrij.VERTREK")); assertNotNull(Shadows.shadowOf(app.getSystemService(android.app.NotificationManager::class.java)).getNotification(4)); Herinnering.wis(app); assertNull(app.staat.navi.gepland) }
    @Test fun plaatsen() { val n = app.staat.navi; val a = Plek("adres", "Markt 1", 52.0, 5.0); n.bezocht(a); n.bezocht(a.copy(naam = "Markt 1, Ede")); assertEquals(1, n.recent.size); n.favoriet(a); assertTrue(n.isFavoriet(a)); n.bewaarRoute("  Naar oma ", a, listOf(Via("x", 1.0, 2.0)), "fiets"); val r = NaviOpslag(app).routes.single(); assertEquals("Naar oma", r.naam); assertEquals("1 tussenstop, Fiets", routeOnder(r).substringAfter("Markt 1, ")); val k = NaviKeuzes(icoon = "auto", flits = true, volume = 2, noord = true); assertEquals(k, NaviKeuzes.lees(k.json())); assertEquals(NaviKeuzes(), NaviKeuzes.lees(JSONObject("{\"icoon\":\"tank\"}"))) }

    // ---- Thuis en Werk

    private fun t(straat: String, nr: String, plaats: String) = Treffer(straat, nr, plaats, "$straat $nr, $plaats".replace(" ,", ","), 52.0, 5.0)
    @Test fun straatEnPlaatsHerkennen() { fun s(a: String, b: String) = AdresZoeker.zelfdeStraat(a, b)
        assertTrue(s("marktplein", "Marktplein")); assertTrue(s("Burg. van Reenensingel", "Burgemeester van Reenensingel")); assertTrue(s("Molenstr.", "Molenstraat")); assertTrue(s("Prins Willem Alexanderlaan", "Prins Willem-Alexanderlaan")); assertTrue(s("Lindelan", "Lindelaan")); assertTrue(s("Curacaostraat", "Curaçaostraat"))
        assertFalse(s("Kerkstraat", "Nieuwe Kerkstraat")); assertFalse(s("Spui", "Spuit")); assertFalse(s("", "Spui")); assertTrue(AdresZoeker.zelfdePlaats("Den Haag", "'s-Gravenhage")); assertTrue(AdresZoeker.zelfdePlaats("den bosch", "'s-Hertogenbosch")); assertFalse(AdresZoeker.zelfdePlaats("Ede", "Epe"))
        assertEquals("12a", AdresZoeker.nummer(" 12 - A ")); assertEquals(12, AdresZoeker.cijfers("12-A")); assertNull(AdresZoeker.cijfers("A12")) }
    @Test fun adresKoppelen() { val a = EigenAdres("Kerkstraat", "1", "Amsterdam"); val wegen = listOf(t("Nieuwe Kerkstraat", "", "Amsterdam"), t("Kerkstraat", "", "Amsterdam"), t("Kerkstraat", "", "Weesp")); val s = AdresZoeker.straten(a, wegen); assertEquals(listOf("Kerkstraat" to "Amsterdam"), s.map { it.straat to it.plaats })
        fun k(nr: String, vararg l: Treffer) = AdresZoeker.koppel(a.copy(nummer = nr), s, l.toList())
        val een = t("Kerkstraat", "1", "Amsterdam"); val eenA = t("Kerkstraat", "1A", "Amsterdam"); val eenB = t("Kerkstraat", "1-B", "Amsterdam")
        assertEquals(AdresUitslag.Gevonden(listOf(een)), k("1", t("Nieuwe Kerkstraat", "1", "Amsterdam"), eenA, een)); assertEquals(AdresUitslag.Gevonden(listOf(eenB)), k("1b", eenA, eenB, een)); assertEquals("kiezen", AdresUitslag.Gevonden(listOf(eenB, eenA)), k("1", eenA, eenB))
        assertEquals("nooit stilletjes de straat", AdresUitslag.GeenNummer(s[0]), k("9999")); assertEquals("toevoeging klopt niet", AdresUitslag.GeenNummer(een), k("1X", een)); assertEquals(AdresUitslag.Niet, AdresZoeker.koppel(a, emptyList(), listOf(een))) }
    @Test fun adresBuitenland() { val a = EigenAdres("Rue de la Loi", "16", "Brussel", "BE"); val g = t("Rue de la Loi", "16", "Bruxelles"); assertEquals(AdresUitslag.Gevonden(listOf(g)), AdresZoeker.koppelBuitenland(a, listOf(g))); assertTrue(AdresZoeker.koppelBuitenland(a, listOf(g.copy(nummer = ""))) is AdresUitslag.GeenNummer); assertEquals(AdresUitslag.Niet, AdresZoeker.koppelBuitenland(a, listOf(g.copy(straat = "", nummer = "")))); assertEquals("Rue de la Loi 16, Brussel, België", a.regel) }
    @Test fun adresBewaren() { val a = EigenAdres.ontleed("Marktplein 20A-1, 7311LR Apeldoorn"); assertEquals(listOf("Marktplein", "20A-1", "Apeldoorn"), listOf(a.straat, a.nummer, a.plaats)); assertEquals("Plein 1944", EigenAdres.ontleed("Plein 1944 12, 6511JC Nijmegen").straat); assertFalse(EigenAdres.ontleed("Apeldoorn").compleet)
        val n = app.staat.navi; n.zetThuis(Plek("thuis", "Thuis", 52.0, 5.0), a); val o = NaviOpslag(app); assertEquals(a, o.thuisAdres); assertEquals("Marktplein 20A-1, Apeldoorn", o.thuisAdres!!.regel); n.zetThuis(null); assertNull(NaviOpslag(app).thuisAdres)
        app.staat.openUri(android.net.Uri.parse("routevrij://naar/huis")); assertEquals("Thuis", app.staat.eigen); app.staat.eigen = null
        val p = Net.leesTreffers("""{"response":{"docs":[{"woonplaatsnaam":"'s-Gravenhage","huis_nlt":"70","weergavenaam":"Spui 70, 2511BT 's-Gravenhage","centroide_ll":"POINT(4.31663955 52.0775912)","straatnaam":"Spui"}]}}""").single(); assertEquals(52.0775912, p.lat, 0.0); assertEquals("70", p.nummer) }

    // ---- links

    @Test fun bekendeLinks() { mapOf("naar/huis" to Opdracht.Huis, "naar/werk" to Opdracht.Werk, "meerijden" to Opdracht.Meerijden, "melden" to Opdracht.Melden, "auto" to Opdracht.Auto).forEach { (l, o) -> assertEquals(o, Links.lees("routevrij://$l")) }
        listOf(null, "", "routevrij:", "routevrij://", "routevrij://naar/buren", "routevrij://melden/flitser", "routevrij://melden?soort=file", "https://naar/huis", "routevrij:naar/huis", "javascript:alert(1)", "geo:", "geo:abc", "geo:0,0", "geo:91,5", "geo:52.1,190", "geo:NaN,5", "google.navigation:", "google.navigation:q=95.0,5.0").forEach { assertNull("$it", Links.lees(it)) } }
    @Test fun plekLinks() { fun n(l: String) = Links.lees(l) as Opdracht.Naar
        assertEquals(52.1, n("geo:52.1,5.2").plek.lat, 0.0); assertEquals(5.2, n("geo:52.1,5.2;u=30?z=15").plek.lon, 0.0); assertEquals("Café 't Hoekje", n("geo:0,0?q=52.1,5.2(Caf%C3%A9+'t+Hoekje)").plek.naam); assertEquals(Opdracht.Zoek("Markt 1, Ede"), Links.lees("geo:0,0?q=Markt+1%2C%20Ede"))
        val g = n("google.navigation:q=52.1,-5.2&mode=w&avoid=tf"); assertEquals(-5.2, g.plek.lon, 0.0); assertEquals("lopen", g.modus); assertEquals(setOf("tol", "veer"), g.vermijd); assertEquals(Opdracht.Zoek("Ede", "fiets"), Links.lees("google.navigation:q=Ede&mode=b"))
        assertEquals("Naam met regel", n("geo:0,0?q=52.1,5.2(Naam%0Amet%E2%80%AE%20regel)").plek.naam); assertTrue((Links.lees("geo:0,0?q=" + "a".repeat(900)) as Opdracht.Zoek).tekst.length <= 200) }
    /** Een link opent hooguit een scherm: hij plaatst geen melding, begint niet te rijden en breekt geen rit af. */
    @Test fun kapotteLinkCrashtNiet() { for (l in listOf("routevrij:paal?id=1", "routevrij:", "routevrij:x")) app.staat.openUri(android.net.Uri.parse(l)); assertNull(app.staat.rit.doel) }
    @Test fun linkDoetNietsZonderTik() { val s = app.staat; s.openUri(android.net.Uri.parse("routevrij://melden")); assertTrue(s.meldt); assertNull(s.rit.bericht); s.meldt = false
        DemoRit.zet(app, "navi"); val d = s.rit.doel; s.openUri(android.net.Uri.parse("geo:52.1,5.2")); assertEquals(Fase.RIJDEN, s.rit.fase); assertEquals(d, s.rit.doel); assertTrue(s.wacht is Opdracht.Naar); s.voer(s.wacht!!); assertNotEquals(Fase.RIJDEN, s.rit.fase); assertNull(s.wacht); s.rit.stop() }

    // ---- meerijden

    @Test fun meerijden() { val s = Spoor(basis); val m = Mee { alles }; val x = s.plek(12_600.0); val k = koersVan(s.plek(12_000.0), s.plek(12_030.0)); fun punt(id: String, koers: Double) = NaviMelding(id, "pech", "Stilstaande auto", x.lat, x.lon, 0, 0, 0, 0, null, null, 2, true, id, koers.toInt() % 360)
        m.nieuw(Rondom(true, listOf(punt("tegen", k + 180), punt("mee", koersVan(s.plek(12_580.0), x))), emptyList())); val l = ArrayList<String>(); val v = ArrayList<Vraag>()
        var o = 11_800.0; while (o < 13_000) { o += 27; val p = s.plek(o); m.gps(p.lat, p.lon, 27.0, koersVan(s.plek(o - 15), p), (o * 37).toLong()); l += m.waarschuwen; m.waarschuwen.clear(); v += m.voorbij; m.voorbij.clear() }
        assertEquals(l.toString(), 1, l.size); assertTrue(l[0].startsWith("Let op. Over ")); assertEquals(listOf("mee"), v.map { it.mid }) }
    @Test fun meerijdenZegtAlleenWatHetWeet() { val m = Mee { alles }; val leeg = Rondom(true, emptyList(), emptyList()); assertEquals("Verkeer ophalen", m.regel); m.mislukt(); assertEquals("Verkeer ophalen", m.regel); m.nieuw(leeg); assertEquals("Niets bijzonders op je weg", m.regel)
        m.mislukt(); assertEquals("nog vers", "Niets bijzonders op je weg", m.regel); m.mislukt(System.currentTimeMillis() + 301_000); assertEquals("Verkeer ophalen", m.regel); m.nieuw(leeg.copy(inNl = false, vers = false)); assertTrue(m.regel, m.regel.startsWith("Hier hebben we geen live verkeer")); m.nieuw(leeg.copy(inNl = false)); assertEquals("Vlaanderen", "Niets bijzonders op je weg", m.regel)
        assertFalse(leesRond("{\"inNl\":true,\"verkeerIn\":[],\"verkeer\":[],\"flits\":[]}").vers); assertFalse(leesRond("{\"inNl\":false,\"verkeer\":[],\"flits\":[]}").vers) }
    @Test fun trajectBijMeerijden() { val s = Spoor(basis); val lijn = s.stuk(12_000.0, 15_000.0); val m = Mee { alles }; m.nieuw(Rondom(true, emptyList(), listOf(NaviFlits("t", "traject", lengte = 3000, limiet = 100, lijn = vercijfer(lijn))))); var o = 11_900.0; var t = 0L; var gem: Double? = null
        while (o < 15_300) { o += 30; t += 1000; val p = s.plek(o); m.gps(p.lat, p.lon, 30.0, koersVan(s.plek(o - 15), p), t); if (o in 13_000.0..14_900.0) { assertNotNull("$o", m.traject); gem = m.gemiddeld } }; assertEquals(108.0, gem!!, 3.0); assertNull(m.traject) }

    // ---- melding van de rit

    @Test fun ritMelding() { DemoRit.zet(app, "navi"); val c = Robolectric.buildService(RitService::class.java, Intent()).create(); c.get().onStartCommand(Intent(), 0, 1); val n = Shadows.shadowOf(c.get()).lastForegroundNotification; assertTrue(n.extras.getString("android.title")!!.contains(": ")); assertEquals(listOf("Stop", "Pauze", "Melden"), n.actions.map { it.title.toString() }); assertNotNull(n.getLargeIcon())
        c.get().onStartCommand(Intent().setAction("pauze"), 0, 2); assertTrue(app.staat.rit.gepauzeerd); assertEquals("Hervatten", c.get().melding(app.staat.rit).actions[1].title.toString()); c.get().onStartCommand(Intent().setAction("stop"), 0, 3); assertFalse(app.staat.rit.bezig); c.destroy(); ShadowLooper.idleMainLooper() }
}
