package nativescreens

import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable

/** One of the app's own views, for a record's page. It decides its own height, and it can't scroll up and down, because the page does. */
typealias NativeView = @Composable (values: NativeValues) -> Unit

/**
 * What a [NativeView] shows: the values of the columns that the app's Blood code lists for it, by name. Each function returns null for
 * an empty value, for a column that isn't there and for a value of another type. Two with the same values are equal, so that Compose
 * only draws a view again when its values change.
 */
@Immutable
data class NativeValues(private val all: Map<String, Any?>) {
    fun text(name: String): String? = all[name] as? String

    /** A time is in Unix seconds, and a reference is the other record's id. */
    fun number(name: String): Long? = when (val value = all[name]) {
        is Long -> value
        is Int -> value.toLong()
        else -> null
    }

    fun flag(name: String): Boolean? = all[name] as? Boolean
}
