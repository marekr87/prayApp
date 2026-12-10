package marekr.pray

import android.net.Uri

// MARK: - Inviting to a rose

/**
 * An invitation to a rose of the Living Rosary, sent as a link (the same links as on iOS). It carries
 * the settings of the rose and – from the list of members – the mystery of the invited person. The
 * message has the store links as well, so someone without the app can install it first.
 */
data class RoseInvite(
    val name: String,
    val changeDay: RoseChangeDay,
    val intention: String,
    val includesIntroduction: Boolean,
    /** The mystery of the invited person in the current period, when the zelator knows it */
    val mystery: RoseMystery? = null,
) {
    constructor(rose: RoseMembership, mystery: RoseMystery? = null) :
        this(rose.name, rose.change, rose.intention, rose.includesIntroduction, mystery)

    /** pray://rose/join?change=…&name=…&intention=…&intro=1&mystery=… */
    val url: String
        get() = Uri.Builder().scheme(DeepLink.SCHEME).authority("rose").path("/join").apply {
            appendQueryParameter("change", changeDay.rawValue)
            if (name.isNotEmpty()) appendQueryParameter("name", name)
            if (intention.isNotEmpty()) appendQueryParameter("intention", intention)
            if (includesIntroduction) appendQueryParameter("intro", "1")
            mystery?.let { appendQueryParameter("mystery", it.id) }
        }.build().toString()

    companion object {
        fun from(uri: Uri): RoseInvite? {
            if (uri.scheme != DeepLink.SCHEME || uri.host != "rose" || uri.path != "/join") return null
            return RoseInvite(
                name = uri.getQueryParameter("name").orEmpty(),
                changeDay = RoseChangeDay.fromRaw(uri.getQueryParameter("change")) ?: RoseChangeDay.FIRST_SUNDAY,
                intention = uri.getQueryParameter("intention").orEmpty(),
                includesIntroduction = uri.getQueryParameter("intro") == "1",
                mystery = uri.getQueryParameter("mystery")?.let { id -> RoseMystery.all.firstOrNull { it.id == id } },
            )
        }
    }
}

/** The message with the invitation: who invites to what, the store links and the link to join */
fun Localizer.roseInviteText(invite: RoseInvite): String = buildList {
    add(string("ui_rose_invite_message"))
    if (invite.name.isNotEmpty()) add("${title("text_rose")}: ${invite.name}")
    invite.mystery?.let { add("${string("ui_rose_my_mystery")}: ${roseMysteryFullTitle(it)}") }
    add("")
    add("1. ${string("ui_rose_invite_install")}: ${DeepLink.PLAY_STORE} · ${DeepLink.APP_STORE}")
    add("2. ${string("ui_rose_invite_open")}: ${invite.url}")
}.joinToString("\n")

// MARK: - Asking others to pray

/** An intention sent to family or friends: a link that adds it to their list in the app */
object SharedIntention {
    /** pray://intention/add?text=… */
    fun url(text: String): String =
        Uri.Builder().scheme(DeepLink.SCHEME).authority("intention").path("/add").appendQueryParameter("text", text).build().toString()

    fun text(uri: Uri): String? {
        if (uri.scheme != DeepLink.SCHEME || uri.host != "intention" || uri.path != "/add") return null
        return uri.getQueryParameter("text")?.trim()?.takeIf { it.isNotEmpty() }
    }
}

/** "Please pray for my intention: …", with the link that adds it to the list and the store links */
fun Localizer.intentionShareText(text: String): String = listOf(
    "${string("ui_intention_share_message")}: „$text”",
    "",
    "${string("ui_intention_share_add")}: ${SharedIntention.url(text)}",
    "${string("ui_rose_invite_install")}: ${DeepLink.PLAY_STORE} · ${DeepLink.APP_STORE}",
).joinToString("\n")

// MARK: - Links into the app

/** pray://… links – from notifications, invitations and the widget (the same as on iOS) */
object DeepLink {
    const val SCHEME = "pray"
    const val PLAY_STORE = "https://play.google.com/store/apps/details?id=marekr.pray"
    const val APP_STORE = "https://apps.apple.com/app/id6840269650"

    /** The screens to open for a link, one after another (Back leads through them); null when the link is not ours */
    fun routes(uri: Uri, cardExists: (String) -> CardCategory?): List<String>? {
        if (uri.scheme != SCHEME) return null
        return when (uri.host) {
            "rosary" -> MysterySet.fromRaw(uri.lastPathSegment.orEmpty())?.let { listOf(Routes.MYSTERIES, Routes.rosary(it)) }
                ?: listOf(Routes.MYSTERIES)
            "pompeian" -> listOf(Routes.POMPEIAN)
            "history" -> listOf(Routes.HISTORY)
            "angelus" -> listOf(Routes.ANGELUS)
            "collection" -> listOf(Routes.COLLECTION)
            "intention" -> SharedIntention.text(uri)?.let { listOf(Routes.sharedIntention(it)) } ?: listOf(Routes.INTENTIONS)
            "rose" -> if (RoseInvite.from(uri) != null) listOf(Routes.roseInvite(uri.toString())) else listOf(Routes.ROSE)
            "card" -> {
                val id = uri.lastPathSegment.orEmpty()
                cardExists(id)?.let { listOf(Routes.COLLECTION, Routes.cards(it), Routes.card(id)) } ?: listOf(Routes.COLLECTION)
            }
            else -> emptyList()
        }
    }
}
