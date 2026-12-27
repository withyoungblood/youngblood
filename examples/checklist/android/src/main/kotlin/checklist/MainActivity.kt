// The whole Android side. `Screens` is from native_screens, and shows what the Blood code describes with Jetpack Compose.
package checklist

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.lifecycle.ViewModel
import nativescreens.Model
import nativescreens.Screens
import org.json.JSONObject

/** The functions in exports.blood. bridge.c connects them. */
internal object Blood {
    @JvmStatic external fun open(): Long
    @JvmStatic external fun close(app: Long)
    @JvmStatic external fun use(app: Long, key: ByteArray, value: ByteArray)
    @JvmStatic external fun read(app: Long): ByteArray
}

class MainActivity : ComponentActivity() {
    private val checklist: Checklist by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent { Screens(checklist.model) }
    }
}

/** What stays while Android makes the activity again, such as when the phone turns. */
class Checklist : ViewModel() {
    init { System.loadLibrary("checklist") }
    private val app = Blood.open()
    /** The key of what Android's Back presses, or null if it leaves the app. */
    private var back: String? = null
    val model = Model(use = ::use, back = { back?.let { use(it, "") } })

    init { show() }

    private fun use(key: String, value: String) {
        Blood.use(app, key.toByteArray(), value.toByteArray())
        show()
    }

    private fun show() {
        val json = Blood.read(app).decodeToString()
        val shown = JSONObject(json)
        val sheet = shown.optJSONObject("sheet")
        back = if (sheet != null) sheet.getJSONObject("close").getString("key") else if (shown.getJSONArray("stack").length() > 1) "back" else null
        model.show(json, canGoBack = back != null)
    }

    override fun onCleared() = Blood.close(app)
}
