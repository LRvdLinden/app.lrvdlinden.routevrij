package app.lrvdlinden.routevrij

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

fun nuSec() = System.currentTimeMillis() / 1000
fun app(c: Context) = c.applicationContext as RoutevrijApp

object Meldingen {
    fun kanalen(c: Context) = c.getSystemService(NotificationManager::class.java).createNotificationChannels(listOf(
        NotificationChannel("navi", tr("Navigatie"), NotificationManager.IMPORTANCE_LOW), NotificationChannel("vertrek", tr("Herinnering vertrek"), NotificationManager.IMPORTANCE_HIGH)))
    fun mag(c: Context) = NotificationManagerCompat.from(c).areNotificationsEnabled() && (Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(c, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
    fun open(c: Context, uri: Uri): PendingIntent = PendingIntent.getActivity(c, uri.toString().hashCode(), Intent(Intent.ACTION_VIEW, uri, c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    @Suppress("MissingPermission") fun toon(c: Context, kanaal: String, id: Int, titel: String, tekst: String, uri: Uri) {
        if (!mag(c)) return
        NotificationManagerCompat.from(c).notify(id, NotificationCompat.Builder(c, kanaal).setSmallIcon(R.drawable.ic_melding).setColor(0xFF5B2CC9.toInt()).setContentTitle(titel).setContentText(tekst).setStyle(NotificationCompat.BigTextStyle().bigText(tekst))
            .setPriority(NotificationCompat.PRIORITY_HIGH).setContentIntent(open(c, uri)).setAutoCancel(true).build())
    }
}

/** Hooguit vier keer per dag, alleen als de app open is: staat er een nieuwere versie klaar? Er gaat niets over jou of je toestel mee. */
suspend fun kijkVersie(c: Context) { val o = app(c).opslag
    if (nuSec() - o.getal("versie") > 6 * 3600) Net.laatste()?.let { v -> o.zet("versie", nuSec()); o.wijzig { it.copy(nieuweVersie = v.naam.takeIf { v.code > BuildConfig.VERSION_CODE }) } } }
