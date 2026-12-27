package youngblood.android

import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.Color

// Youngblood's colours, from ACCENT in draw.blood. Every text has a contrast of at least 4.5 to 1 with what is behind it.

internal val LIGHT = lightColorScheme(
    primary = Color(0xffc4231e), onPrimary = Color(0xffffffff), primaryContainer = Color(0xffffdad6),
    onPrimaryContainer = Color(0xff410002), inversePrimary = Color(0xffffb4ab), secondary = Color(0xff6b5553),
    onSecondary = Color(0xffffffff), secondaryContainer = Color(0xfff7dcd9), onSecondaryContainer = Color(0xff2b1514),
    tertiary = Color(0xff6b5553), onTertiary = Color(0xffffffff), tertiaryContainer = Color(0xfff7dcd9),
    onTertiaryContainer = Color(0xff2b1514), background = Color(0xfffffbfb), onBackground = Color(0xff1c1b1c),
    surface = Color(0xfffffbfb), onSurface = Color(0xff1c1b1c), surfaceVariant = Color(0xffece5e5),
    onSurfaceVariant = Color(0xff575052), surfaceTint = Color(0xffc4231e), inverseSurface = Color(0xff323032),
    inverseOnSurface = Color(0xfff5f0f1), error = Color(0xffb3261e), onError = Color(0xffffffff),
    errorContainer = Color(0xffffdad6), onErrorContainer = Color(0xff410002), outline = Color(0xff7c7476),
    outlineVariant = Color(0xffd3cbcc), scrim = Color(0xff000000), surfaceBright = Color(0xfffffbfb),
    surfaceDim = Color(0xffddd8d8), surfaceContainerLowest = Color(0xffffffff), surfaceContainerLow = Color(0xfff9f4f4),
    surfaceContainer = Color(0xfff4eeee), surfaceContainerHigh = Color(0xffefe9e9), surfaceContainerHighest = Color(0xffeae3e3),
)

internal val DARK = darkColorScheme(
    primary = Color(0xffff7a73), onPrimary = Color(0xff3b0403), primaryContainer = Color(0xff8c1d18),
    onPrimaryContainer = Color(0xffffdad6), inversePrimary = Color(0xffc4231e), secondary = Color(0xffe2bebb),
    onSecondary = Color(0xff412927), secondaryContainer = Color(0xff4a2f2d), onSecondaryContainer = Color(0xffffdad6),
    tertiary = Color(0xffe2bebb), onTertiary = Color(0xff412927), tertiaryContainer = Color(0xff4a2f2d),
    onTertiaryContainer = Color(0xffffdad6), background = Color(0xff0d0d0f), onBackground = Color(0xfff2f2f3),
    surface = Color(0xff0d0d0f), onSurface = Color(0xfff2f2f3), surfaceVariant = Color(0xff2a2a2e),
    onSurfaceVariant = Color(0xffb4b4bc), surfaceTint = Color(0xffff7a73), inverseSurface = Color(0xffe5e3e5),
    inverseOnSurface = Color(0xff2f2f33), error = Color(0xffff9e96), onError = Color(0xff4c0a07),
    errorContainer = Color(0xff4a1a1a), onErrorContainer = Color(0xffffdad6), outline = Color(0xff85858d),
    outlineVariant = Color(0xff3a3a40), scrim = Color(0xff000000), surfaceBright = Color(0xff36363b),
    surfaceDim = Color(0xff0d0d0f), surfaceContainerLowest = Color(0xff08080a), surfaceContainerLow = Color(0xff131315),
    surfaceContainer = Color(0xff161618), surfaceContainerHigh = Color(0xff202024), surfaceContainerHighest = Color(0xff2a2a2e),
)
