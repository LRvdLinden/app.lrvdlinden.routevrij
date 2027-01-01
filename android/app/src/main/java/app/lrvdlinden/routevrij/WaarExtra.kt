package app.lrvdlinden.routevrij

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** De belofte van Routevrij, ook hier: dit scherm vraagt niets aan een server. */
@Suppress("UNUSED_PARAMETER")
@Composable fun WaarExtra(staat: Staat, plek: Punt) = Row(Modifier.fillMaxWidth().background(K.vrijVlak, RoundedCornerShape(20.dp)).padding(16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
    Icon(Icons.Outlined.Lock, null, tint = K.vrijTekst); Text(tr("Dit werkt zonder internet. Je plek blijft op je telefoon tot je hem zelf deelt."), color = K.vrijTekst, fontSize = 15.sp, lineHeight = 21.sp) }
