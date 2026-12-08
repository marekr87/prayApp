import StoreKit
import SwiftUI
import UserNotifications

@main
struct PrayApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var localizer = Localizer()
    @State private var appState = AppState()
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    init() {
        // Taps on notifications (the Angelus opens its prayer)
        UNUserNotificationCenter.current().delegate = NotificationOpener.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(localizer)
                .environment(appState)
                // Grayscale palette
                .appStyle()
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { _, newValue in newValue.apply() }
        }
        .onChange(of: scenePhase) { _, phase in
            // Refreshes notifications (e.g. removes yesterday's prayer reminder)
            if phase == .active || phase == .background {
                Reminders.rescheduleAll(localizer)
            }
            // Leftover Lock Screen card from a prayer that is no longer open
            if phase == .active { PrayerLiveActivity.endIfNoPrayerOpen() }
            // Windows created later (e.g. after returning to the app) get the chosen appearance too
            if phase == .active { appearance.apply() }
            // A new day (e.g. the streak) – the widget data is written again if anything changed
            if phase == .active || phase == .background {
                TodayWidgetData.update(app: appState, loc: localizer)
            }
            // Prayers from the other devices (iCloud, when turned on)
            if phase == .active { CloudSync.shared.pull() }
            // A new day – the watch gets the mysteries for the coming days
            if phase == .active { WatchBridge.shared.update(loc: localizer) }
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(Localizer.self) private var loc
    @Environment(\.requestReview) private var requestReview
    @AppStorage("haptics") private var haptics = true
    @AppStorage(AccessibilityKeys.textScale) private var textScale = 1.0
    @AppStorage(AccessibilityKeys.boldText) private var boldText = false
    @State private var path: [Route] = []
    // The widget takes the look of the app
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(AppPalette.storageKey) private var palette: AppPalette = .color
    @AppStorage(AppFont.storageKey) private var font: AppFont = .system
    /// Title screen on every app launch
    @State private var showTitle = true
    @State private var titleExitEdge: Edge = .top
    /// The title screen is sliding away – the home background starts moving only afterwards
    @State private var titleLeaving = false

    var body: some View {
        ZStack {
            mainContent
                // The covered home screen background does not need to move, and it stays still
                // while the title screen slides away, so the transition has less to draw
                .environment(\.auroraPaused, showTitle || titleLeaving)
                // The home screen gently “slides in” as the title screen goes away
                .scaleEffect(showTitle ? 0.94 : 1)
                // Dimming with an overlay instead of making the whole screen transparent –
                // opacity on a group with glass effects forces extra rendering every frame
                .overlay {
                    Color(uiColor: .systemBackground)
                        .opacity(showTitle ? 0.6 : 0)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

            if showTitle {
                TitleView { translation in
                    dismissTitle(direction: translation)
                }
                .transition(.move(edge: titleExitEdge).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .statusBarHidden(showTitle)
        .sensoryFeedback(trigger: showTitle) { _, isShowing in
            haptics && !isShowing ? SensoryFeedback.impact(weight: .medium) : nil
        }
        // A tap on a widget opens the prayer it shows
        .onOpenURL { url in open(url) }
        // Siri and Shortcuts ask for screens the same way
        .onChange(of: IntentNavigation.shared.pending, initial: true) { _, routes in
            guard let routes else { return }
            show(routes)
            IntentNavigation.shared.pending = nil
        }
        // The widget shows the history, the novena and the mysteries in the app language
        .task(id: widgetState) { TodayWidgetData.update(app: app, loc: loc) }
        // iCloud: start once, then send every change of the prayer data
        .task { CloudSync.shared.start(app) }
        // Apple Watch: the same prayers as here, and the prayers finished there into the history
        .task {
            WatchBridge.shared.start(app: app)
            try? await Task.sleep(for: .seconds(1))
            WatchBridge.shared.update(loc: loc)
        }
        .onChange(of: loc.language(for: .rosary)) { WatchBridge.shared.update(loc: loc) }
        .onChange(of: loc.language) { WatchBridge.shared.update(loc: loc) }
        .onChange(of: loc.language(for: .chaplet)) { WatchBridge.shared.update(loc: loc) }
        .onChange(of: app.pompeian) { WatchBridge.shared.update(loc: loc) }
        .onChange(of: app.roses) { WatchBridge.shared.update(loc: loc) }
        // The watch shows the prayers in the same size and weight
        .onChange(of: textScale) { WatchBridge.shared.update(loc: loc) }
        .onChange(of: boldText) { WatchBridge.shared.update(loc: loc) }
        .task(id: syncState) { CloudSync.shared.push() }
    }

    /// Everything the widget shows depends on; a change saves new data for it
    private var widgetState: [String] {
        [String(app.log.count), String(app.prayerDays), String(app.pompeian.day), app.pompeian.done.joined(),
         loc.language.rawValue, loc.language(for: .rosary).rawValue,
         appearance.rawValue, palette.rawValue, font.rawValue]
    }

    /// The prayer data that is synced through iCloud
    private var syncState: [String] {
        [String(app.log.count), String(app.log.last?.id.hashValue ?? 0), String(app.intentions.hashValue),
         String(app.pompeian.day), app.pompeian.done.joined(), String(app.roses.count),
         String(app.roses.map(\.id).hashValue), String(app.completedRosaries), String(app.completedChaplets)]
    }

    /// Opens the screens of a link, skipping the title screen
    private func open(_ url: URL) {
        guard let routes = DeepLink.routes(for: url) else { return }
        show(routes)
    }

    private func show(_ routes: [Route]) {
        showTitle = false
        path = routes
    }

    /// The title screen slides away in the direction of the swipe.
    private func dismissTitle(direction: CGSize) {
        if abs(direction.width) > abs(direction.height) {
            titleExitEdge = direction.width > 0 ? .trailing : .leading
        } else {
            titleExitEdge = direction.height > 0 ? .bottom : .top
        }
        titleLeaving = true
        // Direction is set before the view disappears
        DispatchQueue.main.async {
            withAnimation(.spring(duration: 0.6, bounce: 0.15)) { showTitle = false }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            titleLeaving = false
        }
    }

    private var mainContent: some View {
        NavigationStack(path: $path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    destination(for: route)
                }
        }
        .tint(.primary)
        // Summary with sharing after a finished prayer, novena part or novena day
        .sheet(item: Binding(get: { app.completion }, set: { app.completion = $0 })) { completion in
            CompletionView(completion: completion).appStyle()
        }
        .overlay(alignment: .top) {
            if let id = app.newlyUnlocked.first, let achievement = Achievements.byId[id] {
                AchievementToast(achievement: achievement)
                    .id(id)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture {
                        withAnimation(.smooth) { app.dismissFirstUnlocked() }
                        if path.last != .achievements { path.append(.achievements) }
                    }
                    .task(id: id) {
                        try? await Task.sleep(for: .seconds(4))
                        withAnimation(.smooth) { app.dismissFirstUnlocked() }
                    }
            }
        }
        // New cards of the collection are revealed one by one, after the achievements
        .overlay {
            // Not under the "prayer finished" sheet – the turn of the card must be seen
            if app.newlyUnlocked.isEmpty, app.completion == nil, !app.newCards.isEmpty {
                CardRevealView { id in path.append(.card(id)) }
                    .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.5), value: app.newCards)
        // A rating is asked for only when everything after the prayer has been seen
        .onChange(of: app.wantsReview && app.completion == nil && app.newlyUnlocked.isEmpty && app.newCards.isEmpty) { _, ready in
            guard ready else { return }
            app.wantsReview = false
            ReviewPrompt.markAsked()
            requestReview()
        }
        .animation(.spring(duration: 0.5), value: app.newlyUnlocked)
        .sensoryFeedback(trigger: app.newlyUnlocked.count) { old, new in
            haptics && new > old ? SensoryFeedback.success : nil
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .prayers:
            PrayersView()

        case .collection:
            CollectionView()

        case .cards(let category):
            CardsView(category: category)

        case .card(let id):
            if let card = CardCollection.byId[id] { CardDetailView(card: card) }

        case .rosaryMysteries:
            RosaryMysteriesView()

        case .rosary(let set):
            PrayerSessionView(session: Sessions.rosary(set)) { outsideApp in
                app.finishRosary(set, outsideApp: outsideApp)
                path.removeAll()
            }

        case .additionsMysteries:
            RosaryMysteriesView(withAdditions: true)

        case .additions(let set):
            PrayerSessionView(session: Sessions.rosaryWithAdditions(set)) { outsideApp in
                app.finishRosaryWithAdditions(set, outsideApp: outsideApp)
                path.removeAll()
            }

        case .chaplet:
            PrayerSessionView(session: Sessions.chaplet(for: loc.language(for: .chaplet))) { outsideApp in
                app.finishChaplet(outsideApp: outsideApp)
                path.removeAll()
            }

        case .pompeian:
            PompeianView()

        case .pompeianPart(let set):
            PrayerSessionView(session: Sessions.pompeianPart(set)) { outsideApp in
                app.finishPompeianPart(set, outsideApp: outsideApp)
                if !path.isEmpty { path.removeLast() }
            }

        case .rose:
            RoseHubView()

        case .roseJoin:
            RoseJoinView()

        case .roseInvite(let invite):
            RoseJoinView(invite: invite)

        case .roseDetail(let id):
            RoseView(roseId: id)

        case .roseDecade(let id):
            if let rose = app.rose(id) {
                PrayerSessionView(session: Sessions.rose(for: rose)) { outsideApp in
                    app.finishRose(id, outsideApp: outsideApp)
                    // Back to the rose, where the counter has just gone up
                    if !path.isEmpty { path.removeLast() }
                }
            }

        case .roseMembers(let id):
            RoseMembersView(roseId: id)

        case .history:
            HistoryView()

        case .achievements:
            AchievementsView()

        case .intentions:
            IntentionsView()

        case .sharedIntention(let text):
            IntentionsView(incoming: text)

        case .yearSummary:
            YearSummaryView()

        case .monthSummary:
            let previous = YearSummary.previousMonth()
            YearSummaryView(year: previous.year, month: previous.month)

        case .liturgy:
            LiturgyView()

        case .angelus:
            let session = Sessions.angelus(loc: loc)
            PrayerSessionView(session: session) { outsideApp in
                app.finishAngelus(session.id, outsideApp: outsideApp)
                path.removeAll()
            }

        case .wayOfTheCross:
            let session = Sessions.wayOfTheCross(loc: loc)
            PrayerSessionView(session: session) { outsideApp in
                app.finishPrayer(session.id, outsideApp: outsideApp)
                path.removeAll()
            }

        case .examination:
            // Not kept in the history – finishing only closes it
            PrayerSessionView(session: Sessions.examination(loc: loc)) { _ in
                SessionProgress.clear(Examination.sessionId)
                path.removeAll()
            }

        case .litanies:
            LitaniesView()

        case .litany(let id):
            if let litany = Litany(rawValue: id) {
                let session = Sessions.litany(litany, loc: loc)
                PrayerSessionView(session: session) { outsideApp in
                    app.finishPrayer(session.id, outsideApp: outsideApp)
                    path.removeAll()
                }
            }

        case .guide:
            GuideView()
        }
    }
}
