import SwiftUI

@main
struct PrayApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var localizer = Localizer()
    @State private var appState = AppState()
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(localizer)
                .environment(appState)
                // Grayscale palette
                .appStyle()
                .onAppear { appearance.apply() }
                .onChange(of: appearance) { _, newValue in
                    newValue.apply()
                    newValue.applyIcon()
                }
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
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(Localizer.self) private var loc
    @AppStorage("haptics") private var haptics = true
    @State private var path: [Route] = []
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
        .animation(.spring(duration: 0.5), value: app.newlyUnlocked)
        .sensoryFeedback(trigger: app.newlyUnlocked.count) { old, new in
            haptics && new > old ? SensoryFeedback.success : nil
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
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

        case .guide:
            GuideView()
        }
    }
}
