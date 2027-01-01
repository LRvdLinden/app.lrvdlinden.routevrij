package app.lrvdlinden.routevrij

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

data class Stand(val weergave: String = "system", val welkomKlaar: Boolean = false, val nieuweVersie: String? = null, /** De uitleg bij het satellietbeeld is gelezen. */ val fotoGezien: Boolean = false)

/** Instellingen van de app zelf, op het toestel. Plekken en ritten staan in NaviOpslag. */
class Opslag(ctx: Context) {
    private val p: SharedPreferences = ctx.getSharedPreferences("routevrij", Context.MODE_PRIVATE)
    private val _stand = MutableStateFlow(Stand(p.getString("weergave", null) ?: "system", p.getBoolean("welkom", false), p.getString("nieuw", null), p.getBoolean("foto", false)))
    val stand: StateFlow<Stand> = _stand
    @Synchronized fun wijzig(f: (Stand) -> Stand) { val n = f(_stand.value); p.edit().putString("weergave", n.weergave).putBoolean("welkom", n.welkomKlaar).putString("nieuw", n.nieuweVersie).putBoolean("foto", n.fotoGezien).apply(); _stand.value = n }
    fun getal(k: String, std: Long = 0) = p.getLong("g.$k", std)
    fun zet(k: String, v: Long) = p.edit().putLong("g.$k", v).apply()
}
