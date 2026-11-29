package marekr.pray

import android.content.Context
import android.os.Bundle
import androidx.activity.ComponentActivity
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
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val prefs = getSharedPreferences("pray", Context.MODE_PRIVATE)
        val loc = Localizer(applicationContext, prefs)
        val app = AppState(prefs)
        val additions = RosaryAdditions(applicationContext, prefs)
        setContent {
            PrayTheme {
                PrayNavigation(loc, app, additions)
            }
        }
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

    fun rosary(set: MysterySet) = "rosary/${set.rawValue}"
    fun additions(set: MysterySet) = "additions/${set.rawValue}"
    fun pompeianPart(set: MysterySet) = "pompeian/${set.rawValue}"
    fun roseDetail(id: String) = "rose/detail/$id"
    fun roseDecade(id: String) = "rose/decade/$id"
    fun roseMembers(id: String) = "rose/members/$id"
}

@Composable
private fun PrayNavigation(loc: Localizer, app: AppState, additions: RosaryAdditions) {
    val nav = rememberNavController()
    val setArgument = listOf(navArgument("set") { type = NavType.StringType })

    Box(Modifier.fillMaxSize()) {
        NavHost(navController = nav, startDestination = Routes.HOME) {
            composable(Routes.HISTORY) { HistoryScreen(loc, app, onBack = { nav.popBackStack() }) }
            composable(Routes.ACHIEVEMENTS) { AchievementsScreen(loc, app, onBack = { nav.popBackStack() }) }
        val roseActions = RoseActions(
            openRose = { nav.navigate(Routes.roseDetail(it)) },
            pray = { nav.navigate(Routes.roseDecade(it)) },
            openMembers = { nav.navigate(Routes.roseMembers(it)) },
            join = { nav.navigate(Routes.ROSE_JOIN) },
            back = { nav.popBackStack() },
        )
        val idArgument = listOf(navArgument("id") { type = NavType.StringType })
        composable(Routes.ROSE) { RoseHubScreen(loc, app, app.progress, roseActions) }
        composable(Routes.ROSE_JOIN) { RoseJoinScreen(loc, app, addsAnother = true, onBack = { nav.popBackStack() }) }
        composable(Routes.ROSE_DETAIL, idArgument) { entry ->
            RoseScreen(loc, app, app.progress, entry.arguments?.getString("id").orEmpty(), roseActions)
        }
        composable(Routes.ROSE_MEMBERS, idArgument) { entry ->
            RoseMembersScreen(loc, app, entry.arguments?.getString("id").orEmpty(), onBack = { nav.popBackStack() })
        }
        composable(Routes.ROSE_DECADE, idArgument) { entry ->
            val id = entry.arguments?.getString("id").orEmpty()
            val rose = app.rose(id)
            if (rose != null) {
                val session = remember(id) { Sessions.rose(rose) }
                PrayerScreen(session, loc, app.progress, additions, onBack = { nav.popBackStack() }) { outsideApp ->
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
                PrayerScreen(session, loc, app.progress, additions, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishRosaryWithAdditions(set, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.ROSARY, setArgument) { entry ->
                val set = MysterySet.fromRaw(entry.arguments?.getString("set").orEmpty()) ?: MysterySet.forDay()
                val session = remember(set) { Sessions.rosary(set) }
                PrayerScreen(session, loc, app.progress, additions, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishRosary(set, outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.CHAPLET) {
                val language = loc.language(LanguageDomain.CHAPLET)
                val session = remember(language) { Sessions.chaplet(language, loc) }
                PrayerScreen(session, loc, app.progress, additions, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishChaplet(outsideApp)
                    nav.popBackStack(Routes.HOME, inclusive = false)
                }
            }
            composable(Routes.POMPEIAN) {
                PompeianScreen(loc, app, onBack = { nav.popBackStack() }) { nav.navigate(Routes.pompeianPart(it)) }
            }
            composable(Routes.POMPEIAN_PART, setArgument) { entry ->
                val set = MysterySet.fromRaw(entry.arguments?.getString("set").orEmpty()) ?: MysterySet.JOYFULL
                val session = remember(set) { Sessions.pompeianPart(set) }
                PrayerScreen(session, loc, app.progress, additions, onBack = { nav.popBackStack() }) { outsideApp ->
                    app.finishPompeianPart(set, outsideApp)
                    nav.popBackStack()
                }
            }
        }

        // Summary with sharing after a finished prayer, novena part or novena day
        app.completion?.let { CompletionSheet(it, loc, app, onDismiss = { app.completion = null }) }

        AchievementToast(app, loc) {
            if (nav.currentDestination?.route != Routes.ACHIEVEMENTS) nav.navigate(Routes.ACHIEVEMENTS)
        }
    }
}
