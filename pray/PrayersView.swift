import SwiftUI

/// All the prayers of the app, behind the "Prayers" tile on the home screen – the same cards as before
struct PrayersView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack {
            AuroraBackground(tint: HomeView.rosaryTint)

            ScrollView {
                GlassEffectContainer(spacing: 18) {
                    VStack(spacing: 18) {
                        HomeView.card(
                            route: .rosaryMysteries,
                            symbol: "circle.hexagongrid.fill",
                            title: loc.title("text_rosary"),
                            subtitle: "\(loc.title("text_day_mysteries")): \(loc.string(MysterySet.forToday().titleKey))",
                            tint: HomeView.rosaryTint
                        )
                        HomeView.card(
                            route: .additionsMysteries,
                            symbol: RosaryAdditions.symbol,
                            title: loc.title("text_rosary_additions"),
                            subtitle: "\(loc.title("text_day_mysteries")): \(loc.string(MysterySet.forToday().titleKey))",
                            tint: RosaryAdditions.tint
                        )
                        HomeView.card(
                            route: .chaplet,
                            symbol: "drop.fill",
                            title: loc.title("text_chaplet"),
                            subtitle: app.completedChaplets > 0
                                ? "\(loc.string("ui_completed")): \(app.completedChaplets)" : nil,
                            tint: SessionInfo.chapletTint
                        )
                        HomeView.card(
                            route: .pompeian,
                            symbol: "calendar",
                            title: loc.title("text_pompeian"),
                            subtitle: pompeianSubtitle,
                            tint: HomeView.pompeianTint
                        )
                        // Only the mystery of the month here – the counter is inside the rose
                        HomeView.card(
                            route: .rose,
                            symbol: Sessions.roseSymbol,
                            title: loc.title("text_rose"),
                            subtitle: roseSubtitle,
                            tint: Sessions.roseTint
                        )
                        // The noon prayer of the season – the Regina Caeli from Easter to Pentecost
                        HomeView.card(
                            route: .angelus,
                            symbol: "bell.fill",
                            title: loc.title(Liturgy.isEasterSeason(.now) ? "text_regina_caeli" : "ui_angelus_reminder"),
                            subtitle: nil,
                            tint: Sessions.angelusTint
                        )
                        HomeView.card(
                            route: .wayOfTheCross,
                            symbol: WayOfTheCross.symbol,
                            title: loc.string(WayOfTheCross.titleKey),
                            subtitle: loc.string("ui_way_of_cross_hint"),
                            tint: WayOfTheCross.tint
                        )
                        HomeView.card(
                            route: .examination,
                            symbol: Examination.symbol,
                            title: loc.string(Examination.titleKey),
                            subtitle: loc.string("ui_examination_hint"),
                            tint: Examination.tint
                        )
                        HomeView.card(
                            route: .litanies,
                            symbol: "list.star",
                            title: loc.string("text_litanies"),
                            subtitle: Litany.allCases.map { loc.title($0.titleKey) }.joined(separator: " · "),
                            tint: Litany.tint
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationTitle(loc.string("ui_prayers"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One rose: its mystery; several: how many there are and how many decades are prayed today
    private var roseSubtitle: String {
        switch app.roses.count {
        case 0:
            return loc.string("ui_rose_join_hint")
        case 1:
            return loc.roseMysteryFullTitle(app.roses[0].mystery())
        default:
            let prayed = app.roses.filter { app.roseSummary($0.id).prayedToday() }.count
            return "\(loc.string("ui_rose_roses")): \(app.roses.count) · \(loc.string("ui_rose_today")): \(prayed) / \(app.roses.count)"
        }
    }

    private var pompeianSubtitle: String {
        let p = app.pompeian
        if p.isFinished { return loc.string("ui_completed") }
        let phase = loc.string(p.isPetition ? "ui_petition" : "ui_thanksgiving")
        return "\(loc.string("ui_day")) \(p.displayDay) / \(PompeianProgress.totalDays) · \(phase)"
    }

}
