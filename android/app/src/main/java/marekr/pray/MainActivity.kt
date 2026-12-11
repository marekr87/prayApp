package marekr.pray

import android.Manifest
import android.content.Context
import android.content.Intent
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch
import marekr.pray.widget.TodayWidget
import kotlinx.coroutines.flow.first
import android.content.pm.PackageManager
import android.graphics.Color as AndroidColor
import android.os.Build
import android.os.Bundle
import android.net.Uri
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import marekr.pray.ui.TitleScreen
import marekr.pray.ui.CollectionScreen
import marekr.pray.ui.CardsScreen
import marekr.pray.ui.CardDetailScreen
import marekr.pray.ui.CardReveal
import marekr.pray.ui.LocalLocalizer
import androidx.compose.runtime.CompositionLocalProvider
import androidx.core.content.ContextCompat
import marekr.pray.ui.GuideScreen
import marekr.pray.ui.LocalDarkTheme
import marekr.pray.ui.ReminderControls
import marekr.pray.ui.SettingsScreen
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.runtime.remember
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import marekr.pray.ui.AchievementToast
import marekr.pray.ui.AchievementsScreen
import marekr.pray.ui.CompletionSheet
import marekr.pray.ui.HistoryScreen
import marekr.pray.ui.HomeScreen
import marekr.pray.ui.LiturgyScreen
import marekr.pray.ui.IntentionsScreen
import marekr.pray.ui.YearSummaryScreen
import marekr.pray.ui.PrayersScreen
import androidx.compose.ui.platform.LocalContext
import marekr.pray.ui.MysteriesScreen
import marekr.pray.ui.PompeianScreen
import marekr.pray.ui.PrayTheme
import marekr.pray.ui.PrayerScreen
import marekr.pray.ui.RoseActions
import marekr.pray.ui.RoseHubScreen
import marekr.pray.ui.RoseJoinScreen
import marekr.pray.ui.RoseMembersScreen
import marekr.pray.ui.RoseScreen

class MainActivity : ComponentActivity() {
    private lateinit var loc: Localizer
    private lateinit var settings: Settings
    /** A screen to open from a tapped notification (e.g. the Angelus) */
    private val pendingRoute = mutableStateOf<String?>(null)

    /** Where the answer to the notification permission question goes */
    private var onPermission: ((Boolean) -> Unit)? = null
    private val permissionRequest = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        onPermission?.invoke(granted)
        onPermission = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences("pray", Context.MODE_PRIVATE)
        loc = Localizer(applicationContext, prefs)
        val app = AppHolder.state(applicationContext)
        val additions = RosaryAdditions(applicationContext, prefs)
        settings = Settings(prefs)
        app.rememberCollectedSaints()
        // A leftover Lock Screen card from a prayer that is no longer open (the prayer screen shows it again)
        PrayerLockScreen.end(applicationContext)
        // A screen not opened yet stays to open also when the activity is recreated
        pendingRoute.value = if (savedInstanceState == null) routeOf(intent)
            else savedInstanceState.getString(Reminders.EXTRA_ROUTE)
        val reminders = ReminderControls(
            requestPermission = ::requestNotifications,
            reschedule = { Reminders.rescheduleAll(applicationContext) },
        )
        setContent {
            PrayTheme(settings) {
                // Status bar icons follow the chosen appearance, not only the system one
                val dark = LocalDarkTheme.current
                LaunchedEffect(dark) {
                    enableEdgeToEdge(
                        statusBarStyle = SystemBarStyle.auto(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT) { dark },
                        navigationBarStyle = SystemBarStyle.auto(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT) { dark },
                    )
                }
                CompositionLocalProvider(LocalLocalizer provides loc) {
                    PrayNavigation(loc, app, additions, settings, reminders, pendingRoute.value) { pendingRoute.value = null }
                }
            }
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(Reminders.EXTRA_ROUTE, pendingRoute.value)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        routeOf(intent)?.let { pendingRoute.value = it }
    }

    /** The screens to open: from a notification, or from a pray:// link (an invitation, a shared intention) */
    private fun routeOf(intent: Intent): String? {
        intent.getStringExtra(Reminders.EXTRA_ROUTE)?.let { return it }
        val uri = intent.data ?: return null
        val cards = CardCollection.byId(applicationContext)
        return DeepLink.routes(uri) { cards[it]?.category }?.takeIf { it.isNotEmpty() }?.joinToString(Routes.SEPARATOR)
    }

    override fun onResume() {
        super.onResume()
        // The system language may have changed while the app was in the background
        loc.refreshSystemLanguage()
        // Refreshes the reminders (e.g. removes yesterday's unfinished prayer, sets the next rose change)
        Reminders.rescheduleAll(applicationContext)
    }

    override fun onStop() {
        super.onStop()
        // The icon chosen in settings. Switched only once the app is in the background:
        // disabling the icon the app was opened with closes the app.
        LauncherIcon.apply(applicationContext, settings.appIcon)
        // The widget shows the latest prayers, novena day and language
        lifecycleScope.launch { TodayWidget.refresh(applicationContext) }
        // The shortcuts on the app icon, in the current language and with today's mysteries
        Shortcuts.update(applicationContext, loc)
        // The watch gets the prayers in the languages chosen here
        WearBridge.update(applicationContext, loc, AppHolder.state(applicationContext))
    }

    /** Asks for the notification permission (Android 13+); earlier versions allow notifications by default */
    private fun requestNotifications(onResult: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            onResult(Reminders.notificationsAllowed(this))
            return
        }
        onPermission = onResult
        permissionRequest.launch(Manifest.permission.POST_NOTIFICATIONS)
    }
}

/** Screen routes – the same places as Route on iOS */
object Routes {
    const val HOME = "home"
    const val MYSTERIES = "mysteries"
    const val ROSARY = "rosary/{set}"
    const val ADDITIONS_MYSTERIES = "additions"
    const val ADDITIONS = "additions/{set}"
    const val CHAPLET = "chaplet"
    const val POMPEIAN = "pompeian"
    const val POMPEIAN_PART = "pompeian/{set}"
    const val HISTORY = "history"
    const val ROSE = "rose"
    const val ROSE_JOIN = "rose/join"
    const val ROSE_DETAIL = "rose/detail/{id}"
    const val ROSE_DECADE = "rose/decade/{id}"
    const val ROSE_MEMBERS = "rose/members/{id}"
    const val ACHIEVEMENTS = "achievements"
    const val SETTINGS = "settings"
    const val GUIDE = "guide"
    const val ANGELUS = "angelus"
    const val LITURGY = "liturgy"
    const val INTENTIONS = "intentions"
    const val PRAYERS = "prayers"
    const val YEAR_SUMMARY = "year"
    const val MONTH_SUMMARY = "month"
    const val COLLECTION = "collection"
    const val CARDS = "cards/{category}"
    const val CARD = "card/{id}"

    const val SHARED_INTENTION = "intentions/add/{text}"
    const val ROSE_INVITE = "rose/invite/{link}"
    /** Between the routes of one link that opens several screens */
    const val SEPARATOR = "|"

    fun cards(category: CardCategory) = "cards/${category.rawValue}"
    fun card(id: String) = "card/${Uri.encode(id)}"
    /** The collection, the album and the card – Back leads through them */
    fun cardWithAlbum(card: Card) = listOf(COLLECTION, cards(card.category), card(card.id)).joinToString(SEPARATOR)
    fun sharedIntention(text: String) = "intentions/add/${Uri.encode(text)}"
    fun roseInvite(link: String) = "rose/invite/${Uri.encode(link)}"
    const val WAY_OF_CROSS = "viacrucis"
    const val LITANY = "litany/{id}"

    fun litany(litany: Litany) = "litany/${litany.rawValue}"

    fun rosary(set: MysterySet) = "rosary/${set.rawValue}"
    fun additions(set: MysterySet) = "additions/${set.rawValue}"
    fun pompeianPart(set: MysterySet) = "pompeian/${set.rawValue}"
    fun roseDetail(id: String) = "rose/detail/$id"
    fun roseDecade(id: String) = "rose/decade/$id"
    fun roseMembers(id: String) = "rose/members/$id"
}

@Composable
private fun PrayNavigation(
    loc: Localizer,
    app: AppState,
    additions: RosaryAdditions,
    settings: Settings,
    reminders: ReminderControls,
    pendingRoute: String?,
    onRouteOpened: () -> Unit,
) {
    val nav = rememberNavController()
    val setArgument = listOf(navArgument("set") { type = NavType.StringType })

    // The rose reminders follow the roses (joining, leaving, a new mystery or change day)
    LaunchedEffect(app.roses) { reminders.reschedule() }
    // The watch follows the prayers, the novena day and the language
    val context = LocalContext.current
    LaunchedEffect(app.log, app.roses, app.pompeian, loc.language) { WearBridge.update(context.applicationContext, loc, app) }

    /** The title screen on every launch (not again after rotating the phone) */
    var showTitle by rememberSaveable { mutableStateOf(true) }

    // A notification opens its screen straight away, over the home screen and without the title screen
    LaunchedEffect(pendingRoute) {
        val route = pendingRoute ?: return@LaunchedEffect
        showTitle = false
        // On a cold start the home screen is put on the stack first, so Back leads there
        nav.currentBackStackEntryFlow.first()
        nav.popBackStack(Routes.HOME, inclusive = false)
        // A link can open several screens at once (e.g. the collection, the album and the card)
        route.split(Routes.SEPARATOR).forEach { nav.navigate(it) }
        onRouteOpened()
    }

    Box(Modifier.fillMaxSize()) {
        NavHost(navController = nav, startDestination = Routes.HOME) {
            composable(Routes.SETTINGS) {
            SettingsScreen(loc, settings, reminders, onGuide = { nav.navigate(Routes.GUIDE) }, onBack = { nav.popBackStack() })
        }
        composable(Routes.GUIDE) { GuideScreen(loc, onBack = { nav.popBackStack() }) }
        composable(Routes.HISTORY) { HistoryScreen(loc, app, onYearSummary = { nav.navigate(Routes.YEAR_SUMMARY) }, onBack = { nav.popBackStack() }) }
            composable(Routes.ACHIEVEMENTS) { AchievementsScreen(loc, app, onBack = { nav.popBackStack() }) }
        val roseActions = RoseActions(
            openRose = { nav.navigate(Routes.roseDetail(it)) },
            pray = { nav.navigate(Routes.roseDecade(it)) },
            openMembers = { nav.navigate(Routes.roseMembers(it)) },
            join = { nav.navigate(Routes.ROSE_JOIN) },
            back = { nav.popBackStack() },
        )
        val idArgument = listOf(navArgument("id") { type = NavType.StringType })
        composable(Routes.ROSE) { RoseHubScreen(loc, app, app.progress, settings, reminders, roseActions) }
        composable(Routes.ROSE_JOIN) { RoseJoinScreen(loc, app, addsAnother = true, onBack = { nav.popBackStack() }) }
        composable(Routes.ROSE_DETAIL, idArgument) { entry ->
            RoseScreen(loc, app, app.progress, settings, reminders, entry.arguments?.getString("id").orEmpty(), roseActions)
        }
        composable(Routes.ROSE_MEMBERS, idArgument) { entry ->
            RoseMembersScreen(loc, app, entry.arguments?.getString("id").orEmpty(), onBack = { nav.popBackStack() })
        }
        composable(Routes.ROSE_DECADE, idArgument) { entry ->
            val id = entry.arguments?.getString("id").orEmpty()
            val rose = app.rose(id)
            if (rose != null) {
                val session = remember(id) { Sessions.rose(rose) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishRose(id, outsideApp)
                    // Back to the rose, where the counter has just gone up
                    nav.popBackStack()
                }
            }
        }
            composable(Routes.HOME) {
                HomeScreen(loc, app, onOpen = { nav.navigate(it) })
            }
            composable(Routes.MYSTERIES) {
                MysteriesScreen(loc, app.progress, onBack = { nav.popBackStack() }) { nav.navigate(Routes.rosary(it)) }
            }
            composable(Routes.ADDITIONS_MYSTERIES) {
                MysteriesScreen(loc, app.progress, additions, onBack = { nav.popBackStack() }) {
                    nav.navigate(Routes.additions(it))
                }
            }
            composable(Routes.ADDITIONS, setArgument) { entry ->
                val set = MysterySet.fromRaw(entry.arguments?.getString("set").orEmpty()) ?: MysterySet.forDay()
                val session = remember(set) { Sessions.rosaryWithAdditions(set, additions.mode, additions.form) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishRosaryWithAdditions(set, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.ROSARY, setArgument) { entry ->
                val set = MysterySet.fromRaw(entry.arguments?.getString("set").orEmpty()) ?: MysterySet.forDay()
                val session = remember(set) { Sessions.rosary(set) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishRosary(set, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.CHAPLET) {
                val language = loc.language(LanguageDomain.CHAPLET)
                val session = remember(language) { Sessions.chaplet(language, loc) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishChaplet(outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.ANGELUS) {
                val context = LocalContext.current
                val language = loc.language(LanguageDomain.ROSARY)
                val session = remember(language) { Sessions.angelus(context, loc) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishAngelus(session.id, outsideApp)
                    nav.popBackStack()
                }
            }
            composable(Routes.PRAYERS) {
                PrayersScreen(loc, app, onBack = { nav.popBackStack() }) { nav.navigate(it) }
            }
            composable(Routes.YEAR_SUMMARY) {
                YearSummaryScreen(loc, app, onBack = { nav.popBackStack() })
            }
            composable(Routes.COLLECTION) {
                CollectionScreen(loc, app, onBack = { nav.popBackStack() }) { nav.navigate(Routes.cards(it)) }
            }
            composable(Routes.CARDS, listOf(navArgument("category") { type = NavType.StringType })) { entry ->
                val category = CardCategory.fromRaw(entry.arguments?.getString("category").orEmpty()) ?: CardCategory.SAINTS
                CardsScreen(loc, app, category, onBack = { nav.popBackStack() }) { nav.navigate(Routes.card(it)) }
            }
            composable(Routes.CARD, listOf(navArgument("id") { type = NavType.StringType })) { entry ->
                val id = entry.arguments?.getString("id").orEmpty()
                app.cards.firstOrNull { it.id == id }?.let { CardDetailScreen(loc, app, it, onBack = { nav.popBackStack() }) }
            }
            composable(Routes.MONTH_SUMMARY) {
                YearSummaryScreen(loc, app, onBack = { nav.popBackStack() }, startsWithPreviousMonth = true)
            }
            composable(Routes.WAY_OF_CROSS) {
                val context = LocalContext.current
                val language = loc.language(LanguageDomain.ROSARY)
                val session = remember(language) { Sessions.wayOfTheCross(context, loc) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishPrayer(session.id, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.LITANY, listOf(navArgument("id") { type = NavType.StringType })) { entry ->
                val litany = Litany.fromRaw(entry.arguments?.getString("id").orEmpty()) ?: Litany.LORETO
                val context = LocalContext.current
                val language = loc.language(LanguageDomain.ROSARY)
                val session = remember(litany, language) { Sessions.litany(context, litany, loc) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishPrayer(session.id, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.INTENTIONS) {
                IntentionsScreen(loc, app, onBack = { nav.popBackStack() })
            }
            // An intention someone asked to pray for (from a link) – offered to be added
            composable(Routes.SHARED_INTENTION, listOf(navArgument("text") { type = NavType.StringType })) { entry ->
                IntentionsScreen(loc, app, onBack = { nav.popBackStack() }, incoming = entry.arguments?.getString("text"))
            }
            // Joining a rose from an invitation link
            composable(Routes.ROSE_INVITE, listOf(navArgument("link") { type = NavType.StringType })) { entry ->
                val invite = entry.arguments?.getString("link")?.let { RoseInvite.from(Uri.parse(it)) }
                RoseJoinScreen(loc, app, addsAnother = true, onBack = { nav.popBackStack() }, invite = invite)
            }
            composable(Routes.LITURGY) {
                LiturgyScreen(loc, onBack = { nav.popBackStack() }) { nav.navigate(it) }
            }
            composable(Routes.POMPEIAN) {
                PompeianScreen(loc, app, onBack = { nav.popBackStack() }) { nav.navigate(Routes.pompeianPart(it)) }
            }
            composable(Routes.POMPEIAN_PART, setArgument) { entry ->
                val set = MysterySet.fromRaw(entry.arguments?.getString("set").orEmpty()) ?: MysterySet.JOYFULL
                val session = remember(set) { Sessions.pompeianPart(set) }
                PrayerScreen(session, loc, app, additions, settings, onLeave = reminders.reschedule, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishPompeianPart(set, outsideApp)
                    nav.popBackStack()
                }
            }
        }

        // Summary with sharing after a finished prayer, novena part or novena day
        app.completion?.let { CompletionSheet(it, loc, app, onDismiss = { app.completion = null }) }

        // A rating is asked for only when everything after the prayer has been seen
        val activity = LocalContext.current as? android.app.Activity
        val reviewReady = app.wantsReview && app.completion == null && app.newlyUnlocked.isEmpty() && app.newCards.isEmpty()
        LaunchedEffect(reviewReady) {
            if (!reviewReady || activity == null) return@LaunchedEffect
            app.wantsReview = false
            ReviewPrompt.ask(activity, activity.getSharedPreferences("pray", Context.MODE_PRIVATE))
        }

        AchievementToast(app, loc) {
            if (nav.currentDestination?.route != Routes.ACHIEVEMENTS) nav.navigate(Routes.ACHIEVEMENTS)
        }

        // New cards of the collection are revealed one by one, after the achievements and the summary
        if (app.newlyUnlocked.isEmpty() && app.completion == null && app.newCards.isNotEmpty()) {
            CardReveal(loc, app, settings.haptics) { nav.navigate(Routes.card(it)) }
        }

        AnimatedVisibility(showTitle, enter = EnterTransition.None, exit = fadeOut(tween(300))) {
            TitleScreen(loc) { showTitle = false }
        }
    }
}
