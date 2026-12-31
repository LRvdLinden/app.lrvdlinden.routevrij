package app.lrvdlinden.routevrij

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import kotlin.math.sin

/** Eigen tekeningen voor de kaart, van bovenaf en in de huisstijl: jouw icoon, de finishvlag, stops en verkeerslichten. Zelfde vormen als ios/App/Schermen/RitIcoon.swift. */
object RitBeeld {
    private const val INKT = 0xFF1C1533.toInt(); private const val LIMOEN = 0xFFCDF24E.toInt(); private const val PAARS = 0xFF5B2CC9.toInt(); private const val ORANJE = 0xFFFF9A4D.toInt(); private const val WIT = -1
    private fun beeld(b: Int, h: Int, f: (Canvas) -> Unit) = Bitmap.createBitmap(b, h, Bitmap.Config.ARGB_8888).also { f(Canvas(it)) }
    private fun vul(k: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = k }
    private fun lijn(k: Int, dik: Float) = vul(k).apply { style = Paint.Style.STROKE; strokeWidth = dik; strokeJoin = Paint.Join.ROUND; strokeCap = Paint.Cap.ROUND }

    /** Wijst omhoog, of zoveel graden gedraaid; de kaart draait hem naar je rijrichting. */
    fun icoon(soort: String, n: Int, draai: Float = 0f): Bitmap = beeld(n, n) { c -> val w = n.toFloat(); c.rotate(draai, w / 2, w / 2)
        fun vlak(x: Float, y: Float, b: Float, h: Float, r: Float, k: Int) = c.drawRoundRect(RectF(x * w, y * w, (x + b) * w, (y + h) * w), r * w, r * w, vul(k))
        fun vorm(vararg p: Pair<Float, Float>) = Path().apply { moveTo(p[0].first * w, p[0].second * w); p.drop(1).forEach { lineTo(it.first * w, it.second * w) }; close() }
        when (soort) {
            "auto" -> { vlak(.235f, .03f, .53f, .94f, .2f, WIT); listOf(.245f to .2f, .695f to .2f, .245f to .66f, .695f to .66f).forEach { (x, y) -> vlak(x, y, .06f, .15f, .02f, INKT) }      // wielen
                vlak(.285f, .08f, .43f, .84f, .16f, PAARS); vlak(.32f, .105f, .1f, .05f, .025f, LIMOEN); vlak(.58f, .105f, .1f, .05f, .025f, LIMOEN)
                c.drawPath(vorm(.33f to .3f, .67f to .3f, .63f to .42f, .37f to .42f), vul(INKT)); c.drawPath(vorm(.37f to .7f, .63f to .7f, .66f to .79f, .34f to .79f), vul(INKT)); vlak(.36f, .44f, .28f, .24f, .05f, 0x38FFFFFF); vlak(.32f, .865f, .1f, .035f, .015f, ORANJE); vlak(.58f, .865f, .1f, .035f, .015f, ORANJE) }
            "stip" -> { val p = vorm(.5f to .05f, .66f to .27f, .34f to .27f); c.drawPath(p, lijn(WIT, w * .06f)); c.drawPath(p, vul(WIT)); c.drawCircle(w / 2, w / 2, w * .33f, vul(WIT)); c.drawPath(vorm(.5f to .075f, .61f to .235f, .39f to .235f), vul(PAARS)); c.drawCircle(w / 2, w / 2, w * .26f, vul(PAARS)); c.drawCircle(w / 2, w / 2, w * .1f, vul(LIMOEN)) }
            else -> { fun pijl(i: Float) = vorm(.5f to .06f + i, .88f - i to .86f - i * .6f, .5f to .68f - i * .3f, .12f + i to .86f - i * .6f)
                c.drawPath(pijl(.0625f), lijn(WIT, w * .11f)); c.drawPath(pijl(.0625f), vul(WIT)); c.drawPath(pijl(.094f), vul(INKT)); c.drawPath(vorm(.5f to .33f, .62f to .6f, .5f to .545f, .38f to .6f), vul(LIMOEN)) }
        } }

    /** Geblokte finishvlag, inkt en wit, aan een limoen stok. De onderkant van de stok staat op de plek zelf. */
    fun vlag(c: Canvas, w: Float, h: Float, golf: Double = 0.0) {
        val x0 = w * .16f; val breed = w * .76f; val y0 = h * .09f; val hoog = h * .46f; val kol = 6; val rij = 4; val fijn = 6
        fun y(t: Float, d: Float) = y0 + d * hoog + sin(t * 5.2 - golf).toFloat() * h * .045f * (.25f + t)
        fun doek(a: Float, b: Float, o: Float, d: Float) = Path().apply { for (s in 0..fijn) { val t = a + (b - a) * s / fijn; if (s == 0) moveTo(x0 + t * breed, y(t, o)) else lineTo(x0 + t * breed, y(t, o)) }; for (s in fijn downTo 0) { val t = a + (b - a) * s / fijn; lineTo(x0 + t * breed, y(t, d)) }; close() }
        c.drawLine(x0, h * .07f, x0, h * .93f, lijn(INKT, w * .13f)); val heel = doek(0f, 1f, 0f, 1f); c.drawPath(heel, lijn(INKT, w * .075f)); c.drawPath(heel, vul(WIT))
        for (k in 0 until kol) for (q in 0 until rij) if ((k + q) % 2 == 0) c.drawPath(doek(k.toFloat() / kol, (k + 1f) / kol, q.toFloat() / rij, (q + 1f) / rij), vul(INKT))
        c.drawLine(x0, h * .07f, x0, h * .93f, lijn(LIMOEN, w * .07f))
    }
    fun vlag(n: Int): Bitmap = beeld(n, n) { vlag(it, n.toFloat(), n.toFloat()) }
    /** Tussenstop met zijn nummer. */
    fun stop(nr: Int, n: Int): Bitmap = beeld(n, n) { c -> val m = n / 2f; c.drawCircle(m, m, m, vul(WIT)); c.drawCircle(m, m, m * .82f, vul(PAARS)); val t = vul(WIT).apply { textSize = n * .5f; textAlign = Paint.Align.CENTER; isFakeBoldText = true }; c.drawText("$nr", m, m - (t.ascent() + t.descent()) / 2, t) }
    fun licht(h: Int): Bitmap { val b = h * 17 / 36; return beeld(b, h) { c -> val u = h / 36f; c.drawRoundRect(RectF(0f, 0f, b.toFloat(), h.toFloat()), 8 * u, 8 * u, vul(WIT)); c.drawRoundRect(RectF(2 * u, 2 * u, b - 2 * u, h - 2 * u), 6.5f * u, 6.5f * u, vul(INKT))
        listOf(0xFFF24D3D.toInt(), ORANJE, LIMOEN).forEachIndexed { i, k -> c.drawCircle(b / 2f, (8.6f + i * 9.4f) * u, 3.6f * u, vul(k)) } } }
}
