package com.roopesh.bunchaway.ui

import androidx.annotation.DrawableRes
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.sp
import com.roopesh.bunchaway.R

val Lagoon = Color(0xFF006C89)
val Ink = Color(0xFF0D2438)
val Muted = Color(0xFF4C6376)
val Mist = Color(0xFFF0F4F8)
val Fill = Color(0xFFEDF2F6)
val NotYet = Color(0xFFD9E2E9)
val Danger = Color(0xFFA3182F)
val Sunny = Color(0xFFF5B301)

/** One color per friend. You are always yellow. */
val FriendColors = listOf(
    Color(0xFFF2745C), Color(0xFF2DB8A8), Color(0xFFB094E0), Color(0xFF6CB8EE), Color(0xFF9CCB5A),
    Color(0xFFF08FB8), Color(0xFFD9A066), Color(0xFF7F9CF5), Color(0xFF5CC9D6), Color(0xFFE58AE0),
)

enum class Cover(val key: String, val label: String, @DrawableRes val image: Int, @DrawableRes val soft: Int) {
    Beach("beach", "Beach", R.drawable.cover_beach, R.drawable.cover_beach_soft),
    City("city", "City", R.drawable.cover_city, R.drawable.cover_city_soft),
    Mountains("mountains", "Mountains", R.drawable.cover_mountains, R.drawable.cover_mountains_soft),
    Island("island", "Island", R.drawable.cover_island, R.drawable.cover_island_soft),
    Snow("snow", "Snow", R.drawable.cover_snow, R.drawable.cover_snow_soft),
    Camping("camping", "Camping", R.drawable.cover_camping, R.drawable.cover_camping_soft),
    RoadTrip("road_trip", "Road trip", R.drawable.cover_road_trip, R.drawable.cover_road_trip_soft),
    Lake("lake", "Lake", R.drawable.cover_lake, R.drawable.cover_lake_soft),
    Desert("desert", "Desert", R.drawable.cover_desert, R.drawable.cover_desert_soft),
    Countryside("countryside", "Countryside", R.drawable.cover_countryside, R.drawable.cover_countryside_soft);

    companion object {
        fun of(key: String): Cover = entries.firstOrNull { it.key == key } ?: Countryside
    }
}

@Composable
fun BunchawayTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = Lagoon,
            onPrimary = Color.White,
            primaryContainer = Color(0xFFCDE8F0),
            onPrimaryContainer = Ink,
            secondaryContainer = Color(0xFFDCEBF1),
            onSecondaryContainer = Ink,
            background = Mist,
            onBackground = Ink,
            surface = Color.White,
            onSurface = Ink,
            onSurfaceVariant = Muted,
            surfaceVariant = Fill,
            surfaceContainerLow = Color.White,
            surfaceContainer = Color.White,
            surfaceContainerHigh = Color.White,
            surfaceContainerHighest = Fill,
            error = Danger,
        ),
        // Material spaces letters out by default, which looks loose next to the tight headings
        typography = Typography().run {
            copy(bodyLarge = bodyLarge.copy(letterSpacing = 0.sp), bodyMedium = bodyMedium.copy(letterSpacing = 0.sp), bodySmall = bodySmall.copy(letterSpacing = 0.sp))
        },
        content = content,
    )
}
