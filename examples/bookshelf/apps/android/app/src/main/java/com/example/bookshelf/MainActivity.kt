package com.example.bookshelf

import nativescreens.NativeView
import youngblood.android.ScreensActivity

/** The whole app. Its screens are described in Blood. */
class MainActivity : ScreensActivity() {
    /** The app's own Jetpack Compose views, by the names that `views` in apps/shared uses. README.md has an example. */
    override val views = mapOf<String, NativeView>(
        // "stars" to { Stars(it.number("rating") ?: 0) },
    )
}
