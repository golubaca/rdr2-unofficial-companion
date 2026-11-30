package dev.golubaca.rdr2companion.data

import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

enum class StatFormat {
    COUNT,
    PERCENT,
    METERS,
    MILES,
    CENTS,
    DURATION,
    RAW;

    fun format(value: Double): String = when (this) {
        COUNT -> Fmt.integer(value)
        PERCENT -> "${value.roundToInt()}%"
        METERS -> "${value.roundToInt()} m"
        MILES -> Fmt.miles(value)
        CENTS -> Fmt.cash(value)
        DURATION -> Fmt.playTime(value)
        RAW -> if (value == value.roundToInt().toDouble()) value.roundToInt().toString()
        else String.format(Locale.US, "%.1f", value)
    }
}

data class StatSpec(
    val group: String,
    val label: String,
    val base: String,
    val permutation: String,
    val format: StatFormat,
) {
    val key: String get() = if (permutation.isEmpty()) base else "$base|$permutation"
    val watchPair: List<String> get() = listOf(base, permutation)
}

data class ChallengeInfo(
    val key: String,
    val name: String,
    val symbol: String,
)

data class CompendiumKind(
    val title: String,
    val verb: String,
    val verbs: Map<String, String>,
)

object Catalogue {
    val stats: List<StatSpec> = listOf(
        StatSpec("Combat", "Kills", "KILLS", "", StatFormat.COUNT),
        StatSpec("Combat", "Headshots", "HEADSHOTS", "", StatFormat.COUNT),
        StatSpec("Combat", "Accuracy", "WEAPON_ACCURACY", "", StatFormat.PERCENT),
        StatSpec("Combat", "Furthest kill", "FURTHEST_KILL", "", StatFormat.METERS),
        StatSpec("Combat", "Executions", "EXECUTIONS", "", StatFormat.COUNT),
        StatSpec("Combat", "Disarms", "DISARMS", "", StatFormat.COUNT),
        StatSpec("Travel", "Walking", "DIST", "WALKING", StatFormat.MILES),
        StatSpec("Travel", "Running", "DIST", "RUNNING", StatFormat.MILES),
        StatSpec("Travel", "Sprinting", "DIST", "SPRINTING", StatFormat.MILES),
        StatSpec("Travel", "Horseback", "DIST", "MOUNT", StatFormat.MILES),
        StatSpec("Travel", "Wagon", "DIST", "WAGON", StatFormat.MILES),
        StatSpec("Travel", "Coach", "DIST", "COACH", StatFormat.MILES),
        StatSpec("Travel", "Train", "DIST_TYPE", "TRAIN", StatFormat.MILES),
        StatSpec("Travel", "Swimming", "DIST", "SWIMMING", StatFormat.MILES),
        StatSpec("Money & honor", "Honor", "HONOR_CURRENT", "", StatFormat.RAW),
        StatSpec("Money & honor", "Earned", "LIFETIME_MONEY_EARNED", "", StatFormat.CENTS),
        StatSpec("Money & honor", "Spent", "LIFETIME_MONEY_SPENT", "", StatFormat.CENTS),
        StatSpec("Money & honor", "Highest bounty", "HIGHEST_BOUNTY", "", StatFormat.CENTS),
        StatSpec("Misc", "Missions progressed", "MISSIONS_PROGRESSED", "", StatFormat.COUNT),
        StatSpec("Misc", "Fish caught", "FISH_CAUGHT", "", StatFormat.COUNT),
        StatSpec("Misc", "Legendary fish", "LEGENDARY_FISH_CAUGHT", "", StatFormat.COUNT),
        StatSpec("Misc", "Horses broken", "HORSES_BROKEN", "", StatFormat.COUNT),
        StatSpec("Misc", "Deaths", "DEATHS", "", StatFormat.COUNT),
        StatSpec("Misc", "Baths taken", "BATHS_TAKEN", "", StatFormat.COUNT),
        StatSpec("Misc", "Dead Eye uses", "SPECIAL_ABILITY_ACTIVE_NUM", "", StatFormat.COUNT),
        StatSpec("Misc", "Play time", "TOTAL_PLAYING_TIME", "", StatFormat.DURATION),
    )

    val challenges: List<ChallengeInfo> = listOf(
        ChallengeInfo("bandit", "Bandit", "theatermasks"),
        ChallengeInfo("explorer", "Explorer", "map"),
        ChallengeInfo("gambler", "Gambler", "casino"),
        ChallengeInfo("herbalist", "Herbalist", "eco"),
        ChallengeInfo("horseman", "Horseman", "pets"),
        ChallengeInfo("masterHunter", "Master Hunter", "pets"),
        ChallengeInfo("sharpshooter", "Sharpshooter", "gps_fixed"),
        ChallengeInfo("survivalist", "Survivalist", "camping"),
        ChallengeInfo("weaponsExpert", "Weapons Expert", "build"),
    )

    val compendiumKinds: Map<String, CompendiumKind> = mapOf(
        "animals" to CompendiumKind(
            title = "Animals",
            verb = "hunted",
            verbs = mapOf("KILLED" to "killed", "SKINNED" to "skinned", "TRACKED" to "tracked"),
        ),
        "fish" to CompendiumKind("Fish", "caught", mapOf("CAUGHT" to "caught")),
        "herbs" to CompendiumKind("Plants", "picked", mapOf("PICK" to "picked")),
    )
}

object Fmt {
    fun group(value: Long): String {
        val negative = value < 0
        val digits = abs(value).toString()
        val builder = StringBuilder()
        for ((index, char) in digits.withIndex()) {
            if (index > 0 && (digits.length - index) % 3 == 0) builder.append(',')
            builder.append(char)
        }
        return if (negative) "-$builder" else builder.toString()
    }

    fun integer(value: Double): String = group(value.roundToInt().toLong())
    fun integer(value: Int): String = group(value.toLong())

    fun cash(cents: Double?, decimals: Boolean = true): String {
        if (cents == null || !cents.isFinite()) return "—"
        val absolute = abs(cents).roundToInt()
        val dollars = absolute / 100
        val remainder = absolute % 100
        val sign = if (cents < 0) "-" else ""
        return if (decimals) "$sign$${group(dollars.toLong())}.${remainder.toString().padStart(2, '0')}"
        else "$sign$${group(dollars.toLong())}"
    }

    fun distance(meters: Double): String {
        if (!meters.isFinite()) return "—"
        return when {
            meters < 1000 -> "${meters.roundToInt()} m"
            meters < 10_000 -> String.format(Locale.US, "%.1f km", meters / 1000)
            else -> "${(meters / 1000).roundToInt()} km"
        }
    }

    fun coordinate(value: Double): String = String.format(Locale.US, "%.0f", value)
    fun position(point: WorldPoint): String = "${coordinate(point.x)}, ${coordinate(point.y)}"
    fun clock(hour: Int, minute: Int): String = String.format(Locale.US, "%02d:%02d", hour, minute)

    fun gameDate(clock: GameClock): String =
        "${clock.day} ${monthName(clock.month)} ${clock.year.toString().padStart(4, '0')}"

    fun monthName(month: Int): String = listOf(
        "", "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ).getOrNull(month) ?: "—"

    fun bearing(degrees: Double): String {
        val directions = listOf("N", "NE", "E", "SE", "S", "SW", "W", "NW")
        val normalized = ((degrees % 360) + 360) % 360
        return directions[((normalized / 45).roundToInt()) % 8]
    }

    fun percent(value: Double, max: Double): Double {
        if (max <= 0) return 0.0
        return (value / max).coerceIn(0.0, 1.0)
    }

    fun playTime(milliseconds: Double): String {
        val totalMinutes = (milliseconds / 60_000).toInt()
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        return if (hours == 0) "${minutes}m" else "${hours}h ${minutes}m"
    }

    fun miles(meters: Double): String = String.format(Locale.US, "%.1f mi", meters / 1609.34)
    fun sign(value: Double): String = if (value > 0) "+${value.roundToInt()}" else value.roundToInt().toString()
    fun honor(value: Double): String = if (value >= 0) "+${value.roundToInt()}" else value.roundToInt().toString()

    fun weather(raw: String): String = when (raw.uppercase()) {
        "SUNNY", "HIGHPRESSURE" -> "Clear"
        "CLOUDS" -> "Cloudy"
        "OVERCAST" -> "Overcast"
        "OVERCASTDARK" -> "Dark overcast"
        "MISTY" -> "Misty"
        "FOG" -> "Fog"
        "DRIZZLE" -> "Drizzle"
        "SHOWER" -> "Showers"
        "RAIN" -> "Rain"
        "THUNDER" -> "Thunder"
        "THUNDERSTORM" -> "Thunderstorm"
        "HAIL" -> "Hail"
        "SLEET" -> "Sleet"
        "SNOWLIGHT" -> "Light snow"
        "SNOW" -> "Snow"
        "SNOWCLEARING" -> "Snow clearing"
        "BLIZZARD", "GROUNDBLIZZARD" -> "Blizzard"
        "WHITEOUT" -> "Whiteout"
        "SANDSTORM" -> "Sandstorm"
        "HURRICANE" -> "Hurricane"
        "" -> "Unknown"
        else -> if (raw.startsWith("0x")) "Unknown weather" else raw.lowercase().replaceFirstChar { it.uppercase() }
    }
}
