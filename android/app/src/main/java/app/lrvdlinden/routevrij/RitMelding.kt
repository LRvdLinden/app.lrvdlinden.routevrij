package app.lrvdlinden.routevrij

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.inset
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import kotlinx.coroutines.*
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

fun klokTijd(ms: Long): String = DateTimeFormatter.ofPattern("H:mm").format(Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()))

/** Houdt de navigatie aan als het scherm uitgaat en toont de rit als melding: op Android 16 als live melding met voortgang, daaronder met afslagpijl. */
class RitService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main); private var laatst: Any? = null; private var pijl: Pair<NaviStap, Bitmap>? = null
    override fun onBind(i: Intent?) = null
    override fun onStartCommand(i: Intent?, vlaggen: Int, id: Int): Int {
        val rit = (application as RoutevrijApp).staat.rit
        if (i?.action == "pauze") rit.pauzeer() else if (i?.action == "hervat") rit.hervat()
        if (i?.action == "stop" || !rit.bezig) { runCatching { ServiceCompat.startForeground(this, 3, melding(rit), soort) }; rit.stop(); stopSelf(); return START_NOT_STICKY }
        runCatching { ServiceCompat.startForeground(this, 3, melding(rit), soort) }.onFailure { stopSelf(); return START_NOT_STICKY }
        scope.coroutineContext.cancelChildren()
        scope.launch { while (isActive) { delay(2000); val nu = kern(rit); if (nu != laatst) { laatst = nu; getSystemService(NotificationManager::class.java).notify(3, melding(rit)) } } }
        return START_NOT_STICKY
    }
    private val soort = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION else 0
    /** Waar de tekst van afhangt; zonder verandering geen nieuwe melding. */
    private fun kern(r: Rit): Any = listOf(r.fase, r.gepauzeerd, kop(r), onder(r), r.v?.let { (it.op / 200).toInt() })
    private fun kop(r: Rit): String { val g = r.v; return when { r.gepauzeerd -> tr("Gepauzeerd"); r.fase == Fase.MEERIJDEN -> r.mee?.let { m -> m.flits?.let { (x, d) -> tr("%1 over %2", NaviTekst.flits(x.soort), NaviTekst.afstand(d)) } ?: m.straks?.let { (x, d) -> tr("%1, over %2", NaviTekst.melding(x), NaviTekst.afstand(d)) } } ?: tr("Meerijden")
        g != null -> "${NaviTekst.afstand(g.totStap)}: ${g.huidig.kop}"; else -> tr("Routevrij navigeert") } }
    private fun onder(r: Rit): String = when { r.gepauzeerd -> tr("Je rit naar %1", r.doel?.naam.orEmpty()); r.fase == Fase.MEERIJDEN -> r.mee?.regel.orEmpty(); r.v != null -> tr("Aankomst %1, nog %2", klokTijd(r.aankomst), NaviTekst.afstand(r.v!!.restMeters)); else -> r.doel?.naam.orEmpty() }
    private fun dienst(a: String, n: Int) = PendingIntent.getService(this, n, Intent(this, RitService::class.java).setAction(a), PendingIntent.FLAG_IMMUTABLE)
    private fun knoppen(r: Rit) = listOfNotNull(tr("Stop") to dienst("stop", 6), if (r.fase == Fase.RIJDEN) (if (r.gepauzeerd) tr("Hervatten") to dienst("hervat", 7) else tr("Pauze") to dienst("pauze", 8)) else null, if (!r.gepauzeerd) tr("Melden") to Meldingen.open(this, Uri.parse("routevrij://melden")) else null)
    private val open get() = PendingIntent.getActivity(this, 5, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
    private fun pijlBeeld(r: Rit): Bitmap? { val s = r.v?.huidig ?: return null; if (r.gepauzeerd) return null; pijl?.takeIf { it.first === s }?.let { return it.second }
        return tekenBeeld(144, 144) { drawRoundRect(Color(0xFF44209A), cornerRadius = CornerRadius(34f)); inset(24f) { DrawScopeStap(s, this, Color.White, Limoen) } }.also { pijl = s to it } }

    internal fun melding(r: Rit): Notification = if (Build.VERSION.SDK_INT >= 36 && r.v != null && r.fase == Fase.RIJDEN) live(r, r.v!!) else
        NotificationCompat.Builder(this, "navi").setSmallIcon(R.drawable.ic_melding).setColor(0xFF5B2CC9.toInt()).setContentTitle(kop(r)).setContentText(onder(r)).setSubText(r.v?.huidig?.sub?.ifEmpty { null }).setLargeIcon(pijlBeeld(r))
            .setCategory(NotificationCompat.CATEGORY_NAVIGATION).setVisibility(NotificationCompat.VISIBILITY_PUBLIC).setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false).setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE).setContentIntent(open)
            .apply { r.v?.let { g -> if (r.fase == Fase.RIJDEN) setProgress(1000, (g.op / maxOf(1.0, g.spoor.lengte) * 1000).toInt(), false) }; knoppen(r).forEach { (t, p) -> addAction(0, t, p) } }.build()

    /** Android 16: de rit als balk, met files in kleur en een punt per stop. Android zet hem ook in de statusbalk, met de afstand tot de afslag. */
    @RequiresApi(36) private fun live(r: Rit, g: Voortgang): Notification {
        val l = maxOf(1, g.spoor.lengte.toInt()); val stukken = ArrayList<Notification.ProgressStyle.Segment>(); var tot = 0
        fun stuk(eind: Int, kleur: Int) { if (eind > tot) { stukken += Notification.ProgressStyle.Segment(eind - tot).setColor(kleur); tot = eind } }
        g.route.verkeer.filter { it.soort == "file" && it.lengte > 0 }.sortedBy { it.op }.take(6).forEach { x -> stuk(x.op.coerceIn(0, l), 0xFF5B2CC9.toInt()); stuk((x.op + x.lengte).coerceIn(0, l), 0xFFFF9A4D.toInt()) }; stuk(l, 0xFF5B2CC9.toInt())
        val punten = g.route.stappen.indices.filter { g.route.stappen[it].soort == "stop" }.map { g.spoor.stapOp[it].toInt() }.filter { it in 1 until l }.map { Notification.ProgressStyle.Point(it).setColor(0xFFCDF24E.toInt()) }
        val st = Notification.ProgressStyle().setStyledByProgress(true).setProgress(g.op.toInt().coerceIn(0, l)).setProgressSegments(stukken).setProgressPoints(punten)
            .setProgressTrackerIcon(Icon.createWithBitmap(RitBeeld.icoon(r.navi.keuzes.icoon, 96, 90f))).setProgressEndIcon(Icon.createWithBitmap(RitBeeld.vlag(96)))
        return Notification.Builder(this, "navi").setSmallIcon(R.drawable.ic_melding).setColor(0xFF5B2CC9.toInt()).setContentTitle(kop(r)).setContentText(onder(r)).setLargeIcon(pijlBeeld(r)).setStyle(st)
            .setShortCriticalText(if (r.gepauzeerd) tr("Pauze") else NaviTekst.afstand(g.totStap)).setCategory(Notification.CATEGORY_NAVIGATION).setVisibility(Notification.VISIBILITY_PUBLIC).setOngoing(true).setOnlyAlertOnce(true).setShowWhen(false)
            .setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE).setContentIntent(open)
            .addExtras(android.os.Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
            .apply { knoppen(r).forEach { (t, p) -> addAction(Notification.Action.Builder(null as Icon?, t, p).build()) } }.build()
    }
    override fun onDestroy() { scope.cancel(); super.onDestroy() }
}

/** Herinnering tien minuten voor een gepland vertrek. Niet op de seconde: een exacte wekker vraagt een extra toestemming. */
class Herinnering : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) { val s = app(c).staat.navi; val g = s.gepland ?: return
        if (i.action == Intent.ACTION_BOOT_COMPLETED || i.action == Intent.ACTION_MY_PACKAGE_REPLACED) { if (g.vertrek > System.currentTimeMillis()) wekker(c, g) else s.plan(null); return }
        if (i.action != ACTIE || System.currentTimeMillis() > g.er) return
        val min = Math.round((g.vertrek - System.currentTimeMillis()) / 60_000.0).toInt()
        Meldingen.toon(c, "vertrek", 4, if (min > 1) tr("Vertrek over %1 minuten", min) else tr("Tijd om te vertrekken"), tr("Vertrek om %1 om er om %2 te zijn: %3.", klokTijd(g.vertrek), klokTijd(g.er), g.doel.naam), Uri.parse("routevrij://gepland"))
    }
    companion object {
        private const val ACTIE = "app.lrvdlinden.routevrij.VERTREK"
        private fun pi(c: Context) = PendingIntent.getBroadcast(c, 9, Intent(c, Herinnering::class.java).setAction(ACTIE), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        private fun wekker(c: Context, g: Gepland) = c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, maxOf(System.currentTimeMillis() + 1000, g.vertrek - Vertrek.VOORAF), pi(c))
        fun zet(c: Context, g: Gepland) { app(c).staat.navi.plan(g); wekker(c, g) }
        fun wis(c: Context) { app(c).staat.navi.plan(null); c.getSystemService(AlarmManager::class.java).cancel(pi(c)) }
    }
}

/** Tegels in de snelle instellingen: openen de app met dezelfde links als de snelkoppelingen. */
abstract class Tegel(private val link: String) : TileService() {
    abstract fun onder(): String?
    override fun onStartListening() { val t = qsTile ?: return; t.state = Tile.STATE_INACTIVE; if (Build.VERSION.SDK_INT >= 29) t.subtitle = onder(); t.updateTile() }
    @Suppress("DEPRECATION") @android.annotation.SuppressLint("StartActivityAndCollapseDeprecated")
    override fun onClick() { val i = Intent(Intent.ACTION_VIEW, Uri.parse(link), this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val f = { if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(PendingIntent.getActivity(this, link.hashCode(), i, PendingIntent.FLAG_IMMUTABLE)) else startActivityAndCollapse(i) }
        if (isLocked) unlockAndRun { f() } else f() }
}
class TegelHuis : Tegel("routevrij://naar/huis") { override fun onder() = if (app(this).staat.navi.thuis == null) tr("Nog niet ingesteld") else null }
class TegelMeerijden : Tegel("routevrij://meerijden") { override fun onder(): String? = null }

internal fun tekenBeeld(w: Int, h: Int, f: androidx.compose.ui.graphics.drawscope.DrawScope.() -> Unit): Bitmap { val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    androidx.compose.ui.graphics.drawscope.CanvasDrawScope().draw(androidx.compose.ui.unit.Density(1f), androidx.compose.ui.unit.LayoutDirection.Ltr, androidx.compose.ui.graphics.Canvas(android.graphics.Canvas(b)), androidx.compose.ui.geometry.Size(w.toFloat(), h.toFloat()), f); return b }
