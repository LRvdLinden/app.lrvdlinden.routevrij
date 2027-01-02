package app.lrvdlinden.routevrij

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.geometry.LatLngBounds
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.expressions.Expression.*
import org.maplibre.android.style.layers.LineLayer
import org.maplibre.android.style.layers.PropertyFactory.*
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.GeoJsonSource
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.LineString
import org.maplibre.geojson.Point

/** Wereldkaart (OpenStreetMap via OpenFreeMap) schuin van achter de auto. Voor de telefoon en voor Android Auto. */
class RitKaart(private val c: Context, private val rit: Rit, private val donker: Boolean, private val dpi: Float) {
    init { MapLibre.getInstance(c.applicationContext); Luchtfoto.voorbereid() }
    val view: MapView = MapView(c, MapLibreMapOptions.createFromAttributes(c).textureMode(true).logoEnabled(false).attributionEnabled(true).compassEnabled(false).camera(CameraPosition.Builder().target(LatLng(52.13, 5.29)).zoom(7.0).build()))
    private var kaart: MapLibreMap? = null; private var stijl: Style? = null; private var soort = ""
    private val bron = android.widget.TextView(c).apply { textSize = 11f; setTextColor(-1); setBackgroundColor(0x99000000.toInt()); setPadding((6 * dpi).toInt(), (1 * dpi).toInt(), (6 * dpi).toInt(), (1 * dpi).toInt()); visibility = android.view.View.GONE }
    private var lijn = -1; private var stap = -1; private var heel = false; private var icoon = ""; private var lichten: List<Int>? = null
    /** Ruimte die panelen innemen, in pixels: links, boven, rechts, onder. */
    var rand = intArrayOf(60, 60, 60, 60); set(x) { if (!field.contentEquals(x)) { field = x; heel = false; werkBij() } }
    var los = false; set(x) { field = x; opLos?.invoke(x); if (!x) werkBij() }
    var opLos: ((Boolean) -> Unit)? = null

    fun start() { view.addView(bron, android.widget.FrameLayout.LayoutParams(-2, -2, android.view.Gravity.BOTTOM or android.view.Gravity.START)); view.onCreate(null); view.onStart(); view.onResume()
        view.getMapAsync { m -> kaart = m; m.uiSettings.isTiltGesturesEnabled = false; m.uiSettings.setAttributionMargins((8 * dpi).toInt(), 0, 0, (8 * dpi).toInt())
            m.addOnCameraMoveStartedListener { if (it == MapLibreMap.OnCameraMoveStartedListener.REASON_API_GESTURE && (rit.fase == Fase.RIJDEN || rit.fase == Fase.MEERIJDEN)) los = true }
            laadStijl(m) } }
    fun stop() { view.onPause(); view.onStop(); view.onDestroy(); kaart = null; stijl = null }

    private fun laadStijl(m: MapLibreMap) { soort = rit.navi.keuzes.kaart; stijl = null
        m.setStyle(KaartSoort.stijl(soort, donker)) { s -> stijl = s; if (soort == KaartSoort.SATELLIET) Luchtfoto.leg(s); lagen(s); lijn = -1; stap = -1; heel = false; icoon = ""; lichten = null; werkBij() } }
    /** Van wie de foto is moet in beeld blijven. */
    private fun toonBron(p: LatLng?) { val t = if (soort == KaartSoort.SATELLIET && p != null) KaartSoort.bron(Luchtfoto.gebied(p.latitude, p.longitude)) else ""
        bron.visibility = if (t.isEmpty()) android.view.View.GONE else android.view.View.VISIBLE; if (bron.text != t) bron.text = t; bron.translationX = rand[0] + 4 * dpi; bron.translationY = -(rand[3] + 76 * dpi) }

    private fun lagen(s: Style) {
        s.layers.filter { it.id.startsWith("poi") }.forEach { it.setProperties(visibility("none")) }      // winkels en prullenbakken leiden af tijdens het rijden
        listOf("anders", "route", "file", "traject", "bocht", "lichten", "punten", "auto").forEach { s.addSource(GeoJsonSource(it)) }
        val m = (40 * dpi).toInt(); for (n in SOORTEN) s.addImage("v_$n", Bitmap.createScaledBitmap(BitmapFactory.decodeResource(c.resources, beeldVan(n), BitmapFactory.Options().apply { inScaled = false }), m, m, true))
        s.addImage("finish", RitBeeld.vlag((58 * dpi).toInt())); s.addImage("licht", RitBeeld.licht((32 * dpi).toInt())); for (i in 1..MAX_STOPS) s.addImage("stop$i", RitBeeld.stop(i, (34 * dpi).toInt()))
        val rond = arrayOf(lineCap("round"), lineJoin("round"))
        val paars = if (donker) "#CDF24E" else "#5B2CC9"
        val boven = s.layers.let { l -> l.getOrNull(l.indexOfLast { it !is SymbolLayer } + 1)?.id }      // boven alle wegen, onder de plaatsnamen
        fun leg(l: LineLayer) = if (boven != null) s.addLayerBelow(l, boven) else s.addLayer(l)
        leg(LineLayer("l_anders", "anders").withProperties(lineColor(if (donker) "#7C6BB0" else "#A999D8"), lineWidth(7f), lineOpacity(.75f), *rond))
        leg(LineLayer("l_rand", "route").withProperties(lineColor(if (donker) "#1C1533" else "#FFFFFF"), lineWidth(breed(10f, 19f)), *rond))
        leg(LineLayer("l_route", "route").withProperties(lineColor(paars), lineWidth(breed(6.5f, 13f)), *rond))
        leg(LineLayer("l_file", "file").withProperties(lineColor(get("kleur")), lineWidth(breed(6.5f, 13f)), *rond))
        leg(LineLayer("l_traject", "traject").withProperties(lineColor("#FF9A4D"), lineWidth(3.5f), lineDasharray(arrayOf(1.2f, 1.2f))))
        leg(LineLayer("l_bocht", "bocht").withProperties(lineColor(if (donker) "#5B2CC9" else "#CDF24E"), lineWidth(6f), *rond))
        s.addLayer(SymbolLayer("l_lichten", "lichten").withProperties(iconImage("licht"), iconAllowOverlap(true), iconIgnorePlacement(true), iconAnchor("bottom")))
        s.addLayer(SymbolLayer("l_punten", "punten").withProperties(iconImage(get("beeld")), iconAllowOverlap(true), iconAnchor(match(get("beeld"), literal("center"), stop("finish", "bottom-left"))), iconOffset(match(get("beeld"), literal(arrayOf(0f, 0f)), stop("finish", literal(arrayOf(-58 * .16f, 58 * .05f)))))))
        s.addLayer(SymbolLayer("l_auto", "auto").withProperties(iconImage("auto"), iconAllowOverlap(true), iconIgnorePlacement(true), iconRotationAlignment("map"), iconPitchAlignment("map"), iconRotate(get("koers"))))
    }
    private fun breed(a: Float, b: Float) = interpolate(linear(), zoom(), stop(8, a), stop(16, b))
    private fun streep(p: List<Punt>) = LineString.fromLngLats(p.map { Point.fromLngLat(it.lon, it.lat) })
    private fun zet(n: String, f: List<Feature>) { stijl?.getSourceAs<GeoJsonSource>(n)?.setGeoJson(FeatureCollection.fromFeatures(f)) }

    fun werkBij() {
        val m = kaart ?: return; if (soort != rit.navi.keuzes.kaart) { laadStijl(m); return }; if (stijl == null) return; toonBron(m.cameraPosition.target); val g = rit.v
        val i = rit.navi.keuzes.icoon.let { if (it == "auto" && rit.modus != "auto") "pijl" else it }; if (icoon != i) { icoon = i; stijl?.addImage("auto", RitBeeld.icoon(i, (64 * dpi).toInt()))
            stijl?.getLayer("l_auto")?.setProperties(iconPitchAlignment(if (i == "pijl") "map" else "viewport")) }      // op een schuine kaart zouden auto en stip platgedrukt worden
        rit.mee?.let { rijMee(m, it); return }
        if (g == null) { listOf("anders", "route", "file", "traject", "bocht", "lichten", "punten", "auto").forEach { zet(it, emptyList()) }; lijn = rit.lijn; return }
        if (rit.fase == Fase.RIJDEN) g.lichten.let { l -> if (l != lichten) { lichten = l; zet("lichten", l.map { o -> g.spoor.plek(o.toDouble()).let { punt(it.lat, it.lon, "licht") } }) } }
        if (lijn != rit.lijn) { lijn = rit.lijn; stap = -1; heel = false; teken(g) }
        if (rit.fase == Fase.RIJDEN && stap != g.stap) { stap = g.stap; val o = g.spoor.stapOp[stap]; zet("bocht", if (g.huidig.soort == "aankomst") emptyList() else listOf(Feature.fromGeometry(streep(g.spoor.stuk(maxOf(0.0, o - 45), minOf(g.spoor.lengte, o + 45)))))) }
        val p = g.plek
        if (p != null) zet("auto", listOf(Feature.fromGeometry(Point.fromLngLat(p.lon, p.lat)).apply { addNumberProperty("koers", g.koers) }))
        if (rit.fase != Fase.RIJDEN || rit.overzicht || rit.gepauzeerd) {
            if (!heel) { heel = true; val l = if (rit.fase == Fase.RIJDEN) g.spoor.stuk(g.op, g.spoor.lengte) else g.spoor.punten
                if (l.size > 1) runCatching { m.cancelTransitions(); m.moveCamera(CameraUpdateFactory.newCameraPosition(CameraPosition.Builder(m.cameraPosition).tilt(0.0).bearing(0.0).padding(0.0, 0.0, 0.0, 0.0).build())); m.moveCamera(CameraUpdateFactory.newLatLngBounds(LatLngBounds.Builder().includes(l.map { LatLng(it.lat, it.lon) }).build(), rand[0], rand[1], rand[2], rand[3])) } }
            return
        }
        heel = false; if (los || p == null) return
        val z = when { rit.modus == "lopen" -> 17.6; g.kmu > 85 -> 15.6; g.kmu > 55 -> 16.1; g.totStap < 350 -> 17.2; else -> 16.7 }
        volg(m, p, g.koers, z)
    }
    /** Achter je aan, met je rijrichting of het noorden boven, schuin of plat. */
    private fun volg(m: MapLibreMap, p: Punt, koers: Double, z: Double) { val k = rit.navi.keuzes
        // je staat op ongeveer tweederde van de vrije hoogte: zo zie je meer van wat komt. Met het noorden boven sta je in het midden
        val vrij = view.height - rand[1] - rand[3]
        m.animateCamera(CameraUpdateFactory.newCameraPosition(CameraPosition.Builder().target(LatLng(p.lat, p.lon)).zoom(if (k.drieD) z else z - .4).tilt(if (k.drieD) 58.0 else 0.0).bearing(if (k.noord) 0.0 else koers).padding(rand[0].toDouble(), rand[1] + (if (k.noord) 0.0 else vrij * .45), rand[2].toDouble(), rand[3].toDouble()).build()), 1100)
    }
    /** Meerijden: geen route, wel alles wat er om je heen speelt. */
    private fun rijMee(m: MapLibreMap, x: Mee) {
        if (lijn != rit.lijn) { lijn = rit.lijn; lichten = null; listOf("anders", "route", "file", "bocht", "lichten").forEach { zet(it, emptyList()) }
            zet("traject", x.flitsen.filter { it.lijn != null }.map { Feature.fromGeometry(streep(ontcijfer(it.lijn!!))) })
            zet("punten", x.verkeer.filter { it.soort in SOORTEN }.map { punt(it.lat, it.lon, "v_${it.soort}") } + x.flitsen.mapNotNull { f -> val b = f.lijn?.let { ontcijfer(it).firstOrNull() } ?: Punt(f.lat ?: return@mapNotNull null, f.lon ?: return@mapNotNull null); punt(b.lat, b.lon, "v_${f.soort}") }) }
        val p = x.plek ?: return; zet("auto", listOf(Feature.fromGeometry(Point.fromLngLat(p.lon, p.lat)).apply { addNumberProperty("koers", x.koers) }))
        if (!los) volg(m, p, x.koers, if (x.kmu > 85) 14.9 else 15.6)
    }
    private fun teken(g: Voortgang) {
        zet("anders", if (rit.fase == Fase.KIEZEN) rit.routes.filterIndexed { i, _ -> i != rit.keuze }.map { Feature.fromGeometry(streep(ontcijfer(it.lijn))) } else emptyList())
        zet("route", listOf(Feature.fromGeometry(streep(g.spoor.punten))))
        zet("file", g.route.verkeer.filter { it.soort == "file" && it.lengte > 0 }.map { x -> Feature.fromGeometry(streep(g.spoor.stuk(x.op.toDouble(), (x.op + x.lengte).toDouble()))).apply { addStringProperty("kleur", if (x.kmu in 1..24) "#C3261C" else "#FF9A4D") } })
        val k = rit.navi.keuzes; val auto = rit.modus == "auto"; val flits = if (!k.flits || !auto) emptyList() else g.route.flits.filter { k.anderen || it.stem == null }
        zet("traject", flits.filter { it.soort == "traject" }.map { Feature.fromGeometry(streep(g.spoor.stuk(it.op.toDouble(), (it.op + it.lengte).toDouble()))) })
        if (rit.fase != Fase.RIJDEN) { lichten = null; zet("lichten", emptyList()) }
        zet("punten", g.route.verkeer.filter { it.soort in SOORTEN && k.toont(it) }.map { x -> val q = if (x.soort == "file" || x.lat == 0.0) g.spoor.plek(x.op.toDouble()) else Punt(x.lat, x.lon); punt(q.lat, q.lon, "v_${x.soort}") } + flits.map { x -> g.spoor.plek(x.op.toDouble()).let { punt(it.lat, it.lon, "v_${x.soort}") } }
            + rit.via.mapIndexed { i, x -> punt(x.lat, x.lon, "stop${minOf(MAX_STOPS, i + 1)}") } + listOfNotNull(rit.doel?.let { punt(it.lat, it.lon, "finish") }))
    }
    private fun punt(la: Double, lo: Double, b: String) = Feature.fromGeometry(Point.fromLngLat(lo, la)).apply { addStringProperty("beeld", b) }

    private companion object { val SOORTEN = listOf("file", "ongeval", "pech", "obstakel", "werk", "dicht", "kruis", "brug", "zicht", "glad", "hulpdienst", "flitspaal", "roodlicht", "traject", "flitser", "dier", "persoon", "spookrijder", "wegdek", "verkeerscamera") }
}
