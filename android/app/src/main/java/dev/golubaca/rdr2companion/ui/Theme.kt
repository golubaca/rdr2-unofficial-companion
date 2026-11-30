package dev.golubaca.rdr2companion.ui

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.golubaca.rdr2companion.data.MapTint

object Rd {
    val Ink = Color(0xFF14100C)
    val InkDeep = Color(0xFF0D0B08)
    val Leather = Color(0xFF1E1812)
    val LeatherRaised = Color(0xFF2A2219)
    val Parchment = Color(0xFFEADFCF)
    val ParchmentDim = Color(0xFFB9AB94)
    val Dim = Color(0xFF9C8D78)
    val Line = Color(0xFF3A3128)
    val Gold = Color(0xFFD4A446)
    val Brass = Color(0xFFB98A3C)
    val Red = Color(0xFFC0392B)
    val Green = Color(0xFF7FA650)
    val Blue = Color(0xFF5B8FB9)
    val Copper = Color(0xFFBA8A5E)
    val Sage = Color(0xFF8FA080)
    val Rust = Color(0xFFB06A5A)
    val Purple = Color(0xFF9A7BAE)

    val CardShape = RoundedCornerShape(18.dp)
    val SmallShape = RoundedCornerShape(12.dp)
}

fun MapTint.color(): Color = when (this) {
    MapTint.GOLD -> Rd.Gold
    MapTint.COPPER -> Rd.Copper
    MapTint.SAGE -> Rd.Sage
    MapTint.RUST -> Rd.Rust
    MapTint.GREEN -> Rd.Green
    MapTint.BLUE -> Rd.Blue
    MapTint.RED -> Rd.Red
    MapTint.PARCHMENT -> Rd.ParchmentDim
    MapTint.PURPLE -> Rd.Purple
}

private val colors = darkColorScheme(
    primary = Rd.Gold,
    onPrimary = Rd.Ink,
    secondary = Rd.Brass,
    onSecondary = Rd.Ink,
    tertiary = Rd.Copper,
    background = Rd.InkDeep,
    onBackground = Rd.Parchment,
    surface = Rd.Ink,
    onSurface = Rd.Parchment,
    surfaceVariant = Rd.Leather,
    onSurfaceVariant = Rd.ParchmentDim,
    outline = Rd.Line,
    error = Rd.Red,
)

private val typography = Typography(
    displayLarge = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 44.sp, lineHeight = 50.sp),
    displayMedium = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 34.sp, lineHeight = 40.sp),
    displaySmall = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 28.sp, lineHeight = 34.sp),
    headlineMedium = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 24.sp, lineHeight = 30.sp),
    titleLarge = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 20.sp, lineHeight = 26.sp),
    titleMedium = TextStyle(fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold, fontSize = 17.sp, lineHeight = 22.sp),
    bodyLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontSize = 15.sp, lineHeight = 21.sp),
    bodyMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontSize = 13.sp, lineHeight = 19.sp),
    bodySmall = TextStyle(fontFamily = FontFamily.SansSerif, fontSize = 11.sp, lineHeight = 16.sp),
    labelLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Bold, fontSize = 12.sp, letterSpacing = 0.4.sp),
    labelMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Bold, fontSize = 10.sp, letterSpacing = 1.2.sp),
    labelSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 9.sp, letterSpacing = 0.8.sp),
)

@Composable
fun RDR2Theme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = colors,
        typography = typography,
        content = content,
    )
}
