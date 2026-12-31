package app.lrvdlinden.routevrij

import androidx.test.core.app.ActivityScenario
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class) @Config(sdk = [26, 34], application = RoutevrijApp::class)
class StartTest {
    @Test fun appStart() { ActivityScenario.launch(MainActivity::class.java).use { s -> s.onActivity { assertFalse(it.isFinishing) } } }
    /** Geen Google-diensten, geen statistieken: dat staat op het privacyscherm. */
    @Test fun toestemmingen() { val a = RuntimeEnvironment.getApplication(); val l = a.packageManager.getPackageInfo(a.packageName, android.content.pm.PackageManager.GET_PERMISSIONS).requestedPermissions.orEmpty().toList(); assertTrue(l.none { "AD_ID" in it || "CAMERA" in it || "BACKGROUND_LOCATION" in it }) }
}
