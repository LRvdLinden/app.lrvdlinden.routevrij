package app.lrvdlinden.routevrij

import kotlin.math.max

/** Rijden zonder route: wat ligt er voor je, in jouw richting. Zonder klok, scherm of netwerk, net als Voortgang. */
class Mee(private val meting: TrajectMeting = TrajectMeting(), private val keuzes: () -> NaviKeuzes = { NaviKeuzes() }) {
    var plek: Punt? = null; private set
    var koers = 0.0; private set
    var kmu = 0.0; private set
    var rond = Rondom(true, emptyList(), emptyList()); private set
    /** Het verkeer van de laatste vijf minuten is binnen; zonder dat zeggen we niet dat de weg vrij is. */
    var bekend = false; private set
    private var gehaald = 0L
    fun mislukt(nu: Long = System.currentTimeMillis()) { if (nu - gehaald > 300_000) bekend = false }
    val regel get() = if (!rond.inNl && !rond.vers) tr("Hier hebben we geen live verkeer") else if (straks != null || flits != null || bord?.first?.letOp == true) tr("Let op je weg") else if (!bekend) tr("Verkeer ophalen") else tr("Niets bijzonders op je weg")
    /** Het eerste dat eraan komt, met de afstand in meters (hemelsbreed). */
    var straks: Pair<NaviMelding, Double>? = null; private set
    var flits: Pair<NaviFlits, Double>? = null; private set
    var traject: NaviFlits? = null; private set
    /** Het tekstbord voor je, met de afstand (hemelsbreed). */
    var bord: Pair<NaviBord, Double>? = null; private set
    val gemiddeld: Double? get() = if (traject == null) null else meting.gemiddeld
    val waarschuwen = ArrayList<String>(); val voorbij = ArrayList<Vraag>()
    private val gezegd = HashSet<String>(); private val dichtbij = HashMap<String, Vraag>(); private var sporen: Map<String, Spoor> = emptyMap(); private var op = 0.0; private var vervolg: Set<String> = emptySet()

    val verkeer get() = rond.verkeer.filter { keuzes().toont(it) }
    val flitsen get() = keuzes().let { k -> if (!k.flits) emptyList() else if (k.anderen) rond.flits else rond.flits.filter { it.stem == null } }
    fun nieuw(r: Rondom) { rond = r; if (r.vers) { bekend = true; gehaald = System.currentTimeMillis() } else mislukt(); sporen = r.flits.filter { it.soort == "traject" && it.lijn != null }.associate { it.id to Spoor(ontcijfer(it.lijn!!)) }.filterValues { it.punten.size > 1 }
        // trajecten die op elkaar aansluiten melden we één keer
        vervolg = sporen.filter { (i, s) -> sporen.any { (j, v) -> i != j && meters(v.punten.last().lat, v.punten.last().lon, s.punten.first().lat, s.punten.first().lon) < 100 } }.keys }

    fun gps(lat: Double, lon: Double, snelheid: Double, richting: Double?, tijd: Long = System.currentTimeMillis()) {
        val oud = plek; val p = Punt(lat, lon); val rijdt = snelheid > 3; plek = p; kmu = max(0.0, snelheid) * 3.6; if (rijdt && richting != null) koers = richting
        volgTraject(p, rijdt, tijd, oud?.let { meters(it.lat, it.lon, lat, lon) } ?: 0.0)
        val ver = max(600.0, kmu * 20)
        straks = if (!rijdt) null else verkeer.filter { it.soort != "snelheid" && it.soort != "verkeerscamera" }.mapNotNull { x -> voor(p, x.lat, x.lon, x.koers, if (x.soort == "spookrijder") 5000.0 else ver)?.let { x to it } }.minWithOrNull(compareBy({ it.first.soort != "spookrijder" }, { it.second }))
        flits = if (!rijdt) null else flitsen.filter { it.id != traject?.id && it.id !in vervolg }.mapNotNull { x -> val b = sporen[x.id]?.punten?.first(); voor(p, b?.lat ?: x.lat ?: return@mapNotNull null, b?.lon ?: x.lon ?: return@mapNotNull null, x.koers, 600.0)?.let { x to it } }.minByOrNull { it.second }
        straks?.let { (x, d) -> if ((x.soort in Voortgang.LET_OP || x.soort == "spookrijder") && gezegd.add("v" + x.id)) waarschuwen += letOpZin(x, d) }
        flits?.let { (x, d) -> if (gezegd.add("f" + x.id)) waarschuwen += flitsZin(x, d) }
        // tekstborden staan langs de weg: vooruit in een kegel en voor jouw rijrichting
        bord = if (!rijdt) null else rond.borden.filter { keuzes().toont(it) }.map { it to meters(lat, lon, it.lat, it.lon) }.filter { (b, d) -> d < (if (b.letOp) 1500 else 900) && hoek(koersVan(p, Punt(b.lat, b.lon)), koers) < (if (d < 300) 45 else 15) && (b.koers == null || hoek(b.koers.toDouble(), koers) < 50) }.minByOrNull { it.second }
        bord?.let { (b, d) -> if (keuzes().bordStem && d > 150 && d < max(900.0, kmu * 15)) bordZin(b, d)?.let { if (gezegd.add("b" + b.id + b.zin)) waarschuwen += it } }
        if (keuzes().bevestig) langs(p, rijdt)
    }
    private fun langs(p: Punt, rijdt: Boolean) {
        fun bij(id: String, v: Vraag, la: Double, lo: Double, k: Int?) { val d = meters(p.lat, p.lon, la, lo)
            if (d < 80 && rijdt && (k == null || hoek(k.toDouble(), koers) < 60)) dichtbij[id] = v else if (d > 100) dichtbij.remove(id)?.let { if (gezegd.add("b" + it.mid)) voorbij += it } }
        for (x in verkeer) if (x.mid != null) bij(x.id, Vraag(x.mid, x.soort, NaviTekst.melding(x.copy(lengte = 0))), x.lat, x.lon, x.koers)
        for (x in flitsen) if (x.stem != null && x.lat != null && x.lon != null) bij(x.id, Vraag(x.stem!!, x.soort, NaviTekst.flits(x.soort)), x.lat, x.lon, x.koers)
    }
    private fun volgTraject(p: Punt, rijdt: Boolean, tijd: Long, d: Double) {
        val nu = traject; val r = koers.takeIf { rijdt }
        val raak = flitsen.firstNotNullOfOrNull { x -> val s = sporen[x.id] ?: return@firstNotNullOfOrNull null; val q = s.raak(p, r, if (nu?.id == x.id) op else 0.0, if (nu?.id == x.id) 2000.0 else 1e9) ?: return@firstNotNullOfOrNull null
            if (q.naast < 45 && q.op > 0 && q.op < s.lengte - 1) x to q.op else null }
        traject = raak?.first; op = raak?.second ?: 0.0
        if (raak != null) meting.bij(raak.first.id, d, tijd) else meting.weg()
    }
    /** Afstand als het voor je ligt en bij jouw rijrichting hoort, anders null. Vlakbij is de hoek ruimer: dan telt een rijbaan breedte al mee. */
    private fun voor(p: Punt, la: Double, lo: Double, k: Int?, ver: Double): Double? { val d = meters(p.lat, p.lon, la, lo)
        if (d > ver || d < 20 || k != null && hoek(k.toDouble(), koers) > 60) return null
        return d.takeIf { hoek(koersVan(p, Punt(la, lo)), koers) < (if (d < 200) 45 else 25) } }
}
