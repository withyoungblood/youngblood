package youngblood.android

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.lifecycle.ViewModel
import nativescreens.Model
import nativescreens.NativeView
import nativescreens.Screens

/**
 * The whole app. The Blood code says what is on the screen, and Screens.kt shows that. The app's manifest names this class,
 * and gives the address of its server as `youngblood.server`. An app with views of its own makes a class from it, and names that:
 *
 *     class MainActivity : ScreensActivity() {
 *         override val views = mapOf<String, NativeView>("stars" to { Stars(it.number("rating") ?: 0) })
 *     }
 */
open class ScreensActivity : ComponentActivity() {
    /** The app's own views, by the names that its Blood code has for them. */
    open val views: Map<String, NativeView> get() = emptyMap()

    private val running: Running by viewModels()

    private val zoneChanges = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = running.app.checkZone()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // `running` starts the Blood code, which needs all of this.
        Vault.open(this)
        Web.server = server()
        System.loadLibrary("app") // does nothing the second time
        val model = running.model
        val views = views // stay out of the model, which lives longer than this activity
        setContent { Screens(model, views, LIGHT, DARK) }
    }

    override fun onStart() {
        super.onStart()
        registerReceiver(zoneChanges, IntentFilter(Intent.ACTION_TIMEZONE_CHANGED))
        running.app.setOnScreen(true)
    }

    override fun onStop() {
        running.app.setOnScreen(false)
        unregisterReceiver(zoneChanges)
        super.onStop()
    }

    /** Fails rather than guess, because a guess could send a password to the wrong server. */
    private fun server(): String {
        val address = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA).metaData?.getString("youngblood.server")
        check(!address.isNullOrEmpty()) { "AndroidManifest.xml has no youngblood.server" }
        return address
    }
}

/** What stays while Android makes the activity again, such as after a change of the phone's colors. Android calls the constructor. */
class Running : ViewModel() {
    val model: Model = Model(use = { key, value -> app.use(key, value) }, back = { app.back() })
    val app: App = App(model::show)

    override fun onCleared() = app.close()
}
