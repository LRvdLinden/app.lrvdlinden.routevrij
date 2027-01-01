package app.lrvdlinden.routevrij

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import okhttp3.Interceptor
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Protocol
import okhttp3.Response
import okhttp3.ResponseBody.Companion.toResponseBody
import org.maplibre.android.maps.Style
import org.maplibre.android.module.http.HttpRequestUtil
import org.maplibre.android.style.layers.FillExtrusionLayer
import org.maplibre.android.style.layers.PropertyFactory.*
import org.maplibre.android.style.layers.RasterLayer
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.RasterSource
import org.maplibre.android.style.sources.TileSet
import java.io.ByteArrayOutputStream
import kotlin.math.PI
import kotlin.math.atan
import kotlin.math.sinh

/**
 * Het satellietbeeld op Android: luchtfoto's van de overheid, zonder sleutel en zonder Google.
 * Nederland: Beeldmateriaal.nl via PDOK (CC BY 4.0). Vlaanderen en Brussel: Digitaal Vlaanderen (Modellicentie voor gratis hergebruik, bronvermelding verplicht;
 * die dienst bewaart het IP-adres hooguit 90 dagen en vraagt dat vooraf te melden, zie LuchtfotoVraag). Voor Duitsland is er geen open landelijke luchtfoto.
 */
object Luchtfoto {
    private const val PDOK = "https://service.pdok.nl/hwh/luchtfotorgb/wmts/v1_0/Actueel_orthoHR/EPSG:3857"
    private const val VLAANDEREN = "https://geo.api.vlaanderen.be/OMWRGBMRVL/wmts?service=WMTS&request=GetTile&version=1.0.0&layer=omwrgbmrvl&style=&format=image/png&tilematrixset=GoogleMapsVL&tilematrix={z}&tilecol={x}&tilerow={y}"
    enum class Gebied { NEDERLAND, VLAANDEREN }

    // vereenvoudigde grenzen (ongeveer 500 m) uit de Bestuurlijke gebieden van het Kadaster en het Voorlopig referentiebestand van Digitaal Vlaanderen
    private val nl by lazy { lees(NL) }; private val vl by lazy { lees(VL) }
    private fun lees(s: String) = s.split("|").map { g -> g.split(" ").map { p -> p.split(",").let { Punt(it[0].toDouble(), it[1].toDouble()) } } }
    private fun in_(v: List<Punt>, la: Double, lo: Double): Boolean { var b = false; var j = v.size - 1
        for (i in v.indices) { if ((v[i].lat > la) != (v[j].lat > la) && lo < (v[j].lon - v[i].lon) * (la - v[i].lat) / (v[j].lat - v[i].lat) + v[i].lon) b = !b; j = i }; return b }
    /** Van wie de luchtfoto op deze plek is; null waar we er geen hebben. */
    fun gebied(la: Double, lo: Double): Gebied? = if (nl.any { in_(it, la, lo) }) Gebied.NEDERLAND else if (vl.any { in_(it, la, lo) }) Gebied.VLAANDEREN else null

    /** Let op: TileSet.setBounds met losse getallen roept in MapLibre 11.8 eindeloos zichzelf aan, vandaar de arrays. Foto onder de namen; waar geen foto is blijft de gewone kaart staan. */
    fun leg(s: Style) {
        s.addSource(RasterSource("foto_nl", TileSet("2.2.0", "$PDOK/{z}/{x}/{y}.jpeg").apply { minZoom = 6f; maxZoom = 19f; setBounds(arrayOf(3.2f, 50.74f, 7.24f, 53.6f)); attribution = "Luchtfoto Nederland: Beeldmateriaal.nl, PDOK (CC BY 4.0)" }, 256))
        s.addSource(RasterSource("foto_vl", TileSet("2.2.0", VLAANDEREN).apply { minZoom = 6f; maxZoom = 19f; setBounds(arrayOf(2.53f, 50.685f, 5.92f, 51.52f)); attribution = "Bron: Luchtopnamen Digitaal Vlaanderen" }, 256))
        val eerste = s.layers.let { l -> l.getOrNull(l.indexOfLast { it !is SymbolLayer } + 1)?.id }
        s.layers.filter { it is FillExtrusionLayer }.forEach { it.setProperties(visibility("none")) }      // grijze blokken over een foto zijn lelijk
        for (n in listOf("foto_nl", "foto_vl")) RasterLayer("l_$n", n).let { if (eerste != null) s.addLayerBelow(it, eerste) else s.addLayer(it) }
        s.layers.filterIsInstance<SymbolLayer>().filter { "shield" !in it.id && it.id != "l_ik" }.forEach { it.setProperties(textColor("#FFFFFF"), textHaloColor("rgba(28,21,51,0.9)"), textHaloWidth(1.6f)) }
    }

    private var klaar = false
    /** Eén keer, voordat de eerste kaart opent: PDOK stuurt buiten Nederland witte tegels, die maken we doorzichtig. */
    fun voorbereid() { if (klaar) return; klaar = true; HttpRequestUtil.setOkHttpClient(OkHttpClient.Builder().addInterceptor(Interceptor { k -> val v = k.request(); val a = k.proceed(v); if (v.url.host == "service.pdok.nl") schoon(a) else a }).build()) }
    private fun schoon(a: Response): Response {
        val d = a.request.url.pathSegments.takeLast(3); val z = d[0].toIntOrNull(); val x = d[1].toIntOrNull(); val y = d[2].substringBefore(".").toIntOrNull()
        if (!a.isSuccessful || z == null || x == null || y == null || binnen(z, x, y)) return a
        val b = a.body?.bytes() ?: return a; val p = zonderWit(b)
        val n = a.newBuilder().removeHeader("Content-Length").removeHeader("Content-Encoding")
        return if (p == null) n.protocol(Protocol.HTTP_1_1).code(404).message("Geen luchtfoto").body(ByteArray(0).toResponseBody(null)).build() else n.header("Content-Type", "image/png").body(p.toResponseBody("image/png".toMediaType())).build()
    }
    /** Ligt deze tegel helemaal in Nederland? Dan is wit gewoon een dak. */
    fun binnen(z: Int, x: Int, y: Int): Boolean { val n = (1L shl z).toDouble(); if (z < 9) return false
        for (i in 0..2) for (j in 0..2) { val lo = (x + i / 2.0) / n * 360 - 180; val la = Math.toDegrees(atan(sinh(PI * (1 - 2 * (y + j / 2.0) / n)))); if (gebied(la, lo) != Gebied.NEDERLAND) return false }; return true }
    /** Wit dat aan de rand van de tegel vastzit wordt doorzichtig. Null als er niets overblijft. */
    private fun zonderWit(b: ByteArray): ByteArray? { val m = BitmapFactory.decodeByteArray(b, 0, b.size) ?: return null; val w = m.width; val h = m.height; val p = IntArray(w * h); m.getPixels(p, 0, w, 0, 0, w, h); m.recycle()
        val over = wis(p, w, h); if (over == 0) return null
        return ByteArrayOutputStream().also { Bitmap.createBitmap(p, w, h, Bitmap.Config.ARGB_8888).compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray() }
    /** Vult vanaf de rand en geeft terug hoeveel beeldpunten er overblijven. */
    fun wis(p: IntArray, w: Int, h: Int): Int { val rij = IntArray(w * h); var n = 0; var i = 0
        fun probeer(q: Int) { val c = p[q]; if (c ushr 24 != 0 && (c shr 16 and 255) > 246 && (c shr 8 and 255) > 246 && (c and 255) > 246) { p[q] = 0; rij[n++] = q } }
        for (x in 0 until w) { probeer(x); probeer((h - 1) * w + x) }; for (y in 0 until h) { probeer(y * w); probeer(y * w + w - 1) }
        while (i < n) { val q = rij[i++]; val x = q % w; if (x > 0) probeer(q - 1); if (x < w - 1) probeer(q + 1); if (q >= w) probeer(q - w); if (q < w * (h - 1)) probeer(q + w) }
        return p.count { it ushr 24 != 0 } }

    private const val NL = "51.319,3.356 51.367,3.355 51.434,3.304 51.595,3.385 51.620,3.452 51.590,3.499 51.608,3.565 51.737,3.683 51.831,3.857 51.858,3.928 51.887,3.942 51.922,3.937 51.992,3.951 52.015,4.117 52.114,4.241 52.170,4.329 52.289,4.440 52.406,4.521 52.469,4.515 52.489,4.553 52.514,4.572 52.728,4.620 52.821,4.662 52.859,4.657 52.889,4.626 52.925,4.630 52.960,4.610 52.981,4.609 53.010,4.669 53.049,4.683 53.089,4.711 53.171,4.800 53.216,4.815 53.236,4.839 53.318,5.026 53.326,5.066 53.344,5.087 53.371,5.099 53.388,5.150 53.412,5.175 53.436,5.358 53.475,5.548 53.498,5.613 53.476,5.707 53.488,5.956 53.500,6.090 53.527,6.125 53.518,6.189 53.530,6.318 53.570,6.428 53.569,6.604 53.580,6.637 53.473,6.861 53.461,6.918 53.391,6.961 53.333,7.020 53.334,7.191 53.181,7.231 53.133,7.204 53.079,7.204 53.006,7.221 52.939,7.185 52.862,7.108 52.813,7.080 52.641,7.059 52.629,7.040 52.639,6.985 52.636,6.919 52.647,6.886 52.639,6.800 52.610,6.770 52.561,6.771 52.524,6.754 52.483,6.767 52.465,6.799 52.464,6.855 52.443,6.928 52.449,6.953 52.473,6.985 52.469,6.996 52.433,7.018 52.402,7.062 52.375,7.076 52.351,7.076 52.295,7.046 52.269,7.050 52.242,7.070 52.232,7.064 52.216,6.995 52.178,6.953 52.161,6.899 52.127,6.875 52.111,6.807 52.097,6.784 52.068,6.770 52.035,6.774 52.014,6.791 51.996,6.830 51.970,6.836 51.926,6.790 51.895,6.734 51.908,6.665 51.850,6.474 51.848,6.440 51.823,6.402 51.845,6.336 51.845,6.305 51.864,6.268 51.861,6.201 51.837,6.167 51.850,6.065 51.830,6.018 51.810,6.000 51.776,5.995 51.747,6.007 51.719,6.048 51.676,6.071 51.659,6.121 51.621,6.116 51.596,6.124 51.515,6.215 51.476,6.227 51.429,6.222 51.400,6.231 51.358,6.229 51.316,6.166 51.261,6.128 51.219,6.138 51.188,6.184 51.156,6.179 51.145,6.165 51.132,6.105 51.087,6.024 51.054,5.997 51.016,6.000 50.985,6.030 50.948,6.042 50.931,6.063 50.921,6.098 50.871,6.092 50.844,6.077 50.818,6.039 50.751,6.023 50.749,5.849 50.763,5.774 50.753,5.739 50.755,5.679 50.792,5.674 50.845,5.635 50.865,5.638 50.893,5.680 50.925,5.707 50.964,5.717 50.996,5.747 51.036,5.755 51.087,5.787 51.129,5.788 51.168,5.757 51.178,5.731 51.181,5.657 51.200,5.630 51.219,5.559 51.267,5.539 51.288,5.502 51.277,5.449 51.258,5.418 51.267,5.366 51.258,5.237 51.301,5.193 51.312,5.132 51.357,5.113 51.391,5.068 51.422,5.050 51.435,5.026 51.433,4.993 51.390,4.921 51.405,4.883 51.406,4.786 51.445,4.721 51.418,4.641 51.428,4.580 51.419,4.535 51.436,4.509 51.438,4.482 51.411,4.443 51.360,4.433 51.350,4.384 51.354,4.340 51.372,4.307 51.369,4.270 51.290,4.168 51.241,4.063 51.235,4.005 51.212,3.960 51.196,3.887 51.207,3.858 51.211,3.789 51.247,3.773 51.266,3.745 51.289,3.618 51.277,3.559 51.242,3.529 51.241,3.427 51.275,3.373"
    private const val VL = "50.757,5.680 50.767,5.720 50.760,5.734 50.784,5.765 50.785,5.777 50.773,5.784 50.758,5.811 50.772,5.887 50.750,5.896 50.735,5.913 50.708,5.884 50.715,5.861 50.712,5.822 50.746,5.778 50.743,5.749 50.751,5.736 50.744,5.722|51.092,2.540 51.125,2.615 51.183,2.787 51.308,3.081 51.329,3.151 51.365,3.186 51.363,3.220 51.350,3.255 51.375,3.364 51.335,3.387 51.315,3.368 51.304,3.380 51.278,3.385 51.244,3.448 51.248,3.518 51.256,3.523 51.289,3.514 51.295,3.574 51.308,3.590 51.258,3.796 51.227,3.791 51.215,3.797 51.214,3.859 51.225,3.889 51.205,3.903 51.219,3.919 51.219,3.956 51.247,4.014 51.246,4.058 51.295,4.165 51.346,4.229 51.376,4.217 51.380,4.335 51.361,4.345 51.357,4.379 51.366,4.419 51.380,4.423 51.420,4.382 51.436,4.391 51.446,4.378 51.452,4.382 51.480,4.476 51.484,4.538 51.473,4.550 51.449,4.533 51.428,4.539 51.435,4.575 51.425,4.643 51.428,4.662 51.446,4.665 51.455,4.692 51.502,4.752 51.507,4.774 51.482,4.844 51.459,4.846 51.441,4.828 51.425,4.832 51.415,4.862 51.427,4.891 51.405,4.918 51.411,4.945 51.443,4.998 51.474,5.009 51.489,5.032 51.488,5.042 51.473,5.049 51.473,5.080 51.431,5.107 51.400,5.079 51.390,5.079 51.348,5.133 51.317,5.140 51.313,5.162 51.325,5.200 51.307,5.243 51.273,5.231 51.264,5.237 51.265,5.334 51.278,5.346 51.265,5.415 51.302,5.482 51.297,5.516 51.267,5.558 51.223,5.565 51.202,5.647 51.188,5.663 51.184,5.709 51.191,5.750 51.180,5.778 51.159,5.786 51.170,5.825 51.145,5.858 51.130,5.842 51.122,5.819 51.100,5.836 51.091,5.826 51.090,5.807 51.059,5.801 51.056,5.775 51.036,5.767 51.022,5.778 50.999,5.769 50.973,5.742 50.950,5.760 50.925,5.731 50.908,5.725 50.908,5.703 50.879,5.681 50.874,5.656 50.863,5.647 50.845,5.644 50.829,5.655 50.814,5.689 50.802,5.688 50.803,5.658 50.773,5.611 50.754,5.531 50.741,5.525 50.722,5.479 50.729,5.465 50.719,5.454 50.717,5.420 50.742,5.387 50.744,5.352 50.714,5.304 50.725,5.279 50.713,5.258 50.719,5.207 50.714,5.187 50.694,5.165 50.706,5.121 50.705,5.070 50.722,5.042 50.740,5.038 50.763,5.004 50.767,4.984 50.741,4.925 50.748,4.905 50.763,4.896 50.761,4.834 50.796,4.791 50.805,4.751 50.787,4.716 50.791,4.653 50.771,4.643 50.754,4.657 50.741,4.635 50.739,4.604 50.755,4.587 50.745,4.576 50.739,4.539 50.725,4.523 50.749,4.485 50.752,4.463 50.734,4.425 50.728,4.379 50.714,4.373 50.715,4.318 50.700,4.311 50.692,4.291 50.697,4.263 50.688,4.242 50.706,4.208 50.705,4.181 50.720,4.169 50.724,4.148 50.704,4.099 50.709,4.073 50.693,4.059 50.699,4.049 50.692,4.032 50.696,4.007 50.685,3.988 50.691,3.909 50.701,3.906 50.712,3.887 50.728,3.892 50.748,3.883 50.739,3.839 50.748,3.810 50.746,3.775 50.772,3.747 50.768,3.682 50.737,3.646 50.721,3.642 50.719,3.631 50.730,3.607 50.731,3.541 50.748,3.543 50.762,3.531 50.756,3.497 50.761,3.465 50.744,3.410 50.728,3.396 50.725,3.373 50.708,3.360 50.721,3.323 50.738,3.320 50.751,3.306 50.749,3.265 50.763,3.223 50.754,3.176 50.787,3.144 50.789,3.115 50.771,3.087 50.779,3.058 50.769,3.024 50.807,2.998 50.796,2.960 50.772,2.961 50.765,2.930 50.755,2.923 50.754,2.855 50.730,2.852 50.713,2.872 50.706,2.863 50.719,2.846 50.714,2.819 50.724,2.789 50.748,2.778 50.787,2.729 50.810,2.715 50.818,2.670 50.811,2.634 50.834,2.623 50.848,2.597 50.866,2.607 50.896,2.605 50.919,2.588 50.935,2.613 50.953,2.625 50.987,2.602 51.002,2.572 51.065,2.560"
}
