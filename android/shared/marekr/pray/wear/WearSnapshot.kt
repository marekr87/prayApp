package marekr.pray.wear

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.zip.GZIPInputStream
import java.util.zip.GZIPOutputStream

// MARK: - Data for the watch

/**
 * Everything the Wear OS watch shows: the same prayers as the phone, step by step, with their texts
 * already in the languages chosen on the phone. The watch only draws them (as WatchSnapshot on iOS).
 * Shared by the phone app and the watch app (android/shared).
 */
@Serializable
data class WearSnapshot(
    /** Which part of the rosary is for each of the coming days, from today (epoch day → MysterySet rawValue) */
    val days: Map<Long, String>,
    val sections: List<Section>,
    val prayers: List<Prayer>,
    val texts: List<String>,
    /** A few words of the interface in the app language */
    val words: Map<String, String>,
    /** The accessibility settings of the phone: the size of the prayer text (1 = as the system) and bold */
    val textScale: Float = 1f,
    val boldText: Boolean = false,
    /** For the complication: the latest run of prayer days (epoch days) and the protected missed day after it */
    val streakLastDay: Long? = null,
    val streakLength: Int? = null,
    val streakGraceDay: Long? = null,
    /** For the complication: MysterySet rawValue → its name */
    val mysteryNames: Map<String, String> = emptyMap(),
) {
    /** One step of a prayer – the same as a card on the phone */
    @Serializable
    data class Step(
        val title: String,
        /** Index into `texts` (the texts repeat – the Hail Mary – so each is sent once) */
        val text: Int,
        /** "3. The Proclamation of the Kingdom" – the decade the step belongs to */
        val heading: String? = null,
        /** A small label above the title: "Optional", "2 / 5" on a mystery */
        val badge: String? = null,
        /** "Fruit: Humility" on the announcement of a mystery */
        val fruit: String? = null,
        val beadTotal: Int? = null,
        val beadFilled: Int = 0,
        val isAnnouncement: Boolean = false,
    )

    /** One prayer that can be prayed, e.g. the Glorious Mysteries or the chaplet */
    @Serializable
    data class Prayer(
        /** The id of the prayer on the phone (rosary.glorious, chaplet, rose.<id> …) */
        val id: String,
        val title: String,
        /** e.g. "Glorious Mysteries" */
        val subtitle: String? = null,
        /** rosary, additions, chaplet, pompeian, rose, angelus, or a MysterySet rawValue */
        val icon: String,
        /** ARGB */
        val tint: Int,
        val steps: List<Step>,
    )

    /** A row of the menu – the same as a card on the phone's home screen */
    @Serializable
    data class Section(
        val id: String,
        val title: String,
        val subtitle: String? = null,
        val icon: String,
        val tint: Int,
        /** The prayers to choose from; with one it opens at once */
        val prayers: List<String>,
        /** Prayers already done (the parts of today's novena day) */
        val done: List<String> = emptyList(),
    )

    fun prayer(id: String): Prayer? = prayers.firstOrNull { it.id == id }

    fun word(key: String, fallback: String): String = words[key] ?: fallback

    /** The current streak on a day (as PrayerLog.streak on the phone) */
    fun streak(today: Long): Int {
        val last = streakLastDay ?: return 0
        val length = streakLength ?: return 0
        return if (last == today || last == today - 1 || streakGraceDay == today - 1) length else 0
    }

    companion object {
        /** The data path of the prayers and of the prayers finished on the watch */
        const val PRAYERS_PATH = "/prayers"
        const val FINISHED_PREFIX = "/finished/"
        const val PRAYERS_ASSET = "prayers"

        private val json = Json { ignoreUnknownKeys = true; encodeDefaults = false }

        /** Compressed – the texts repeat a lot */
        fun encode(snapshot: WearSnapshot): ByteArray = ByteArrayOutputStream().also { out ->
            GZIPOutputStream(out).use { it.write(json.encodeToString(serializer(), snapshot).encodeToByteArray()) }
        }.toByteArray()

        fun decode(bytes: ByteArray): WearSnapshot? = runCatching {
            json.decodeFromString(serializer(), GZIPInputStream(ByteArrayInputStream(bytes)).readBytes().decodeToString())
        }.getOrNull()
    }
}

/** A prayer finished on the watch: its id, when it was started and finished (epoch milliseconds) */
@Serializable
data class FinishedPrayer(val id: String, val started: Long? = null, val finished: Long) {
    fun encode(): ByteArray = Json.encodeToString(serializer(), this).encodeToByteArray()

    companion object {
        fun decode(bytes: ByteArray): FinishedPrayer? =
            runCatching { Json.decodeFromString(serializer(), bytes.decodeToString()) }.getOrNull()
    }
}
