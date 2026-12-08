import SwiftUI

struct HomeView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.colorScheme) private var colorScheme
    /// Set at the root while the title screen covers the menu
    @Environment(\.auroraPaused) private var titleCovers
    @State private var showSettings = false
    /// While the list scrolls, the moving background pauses –
    /// the glass cards then have a still background to blur, which keeps scrolling smooth
    @State private var isScrolling = false

    private let calendar = Calendar.current
    static let rosaryTint = Color(red: 0.42, green: 0.45, blue: 0.95)
    static let pompeianTint = Color(red: 0.88, green: 0.45, blue: 0.64)

    var body: some View {
        ZStack {
            AuroraBackground(tint: Color(red: 0.36, green: 0.42, blue: 0.92))
                .environment(\.auroraPaused, titleCovers || isScrolling)

            ScrollView {
                VStack(spacing: 22) {
                    header

                    GlassEffectContainer(spacing: 18) {
                        VStack(spacing: 18) {
                            // All prayers behind one tile – the home screen stays short
                            Self.card(
                                route: .prayers,
                                symbol: "hands.and.sparkles.fill",
                                title: loc.string("ui_prayers"),
                                subtitle: loc.string("ui_prayers_hint"),
                                tint: Self.rosaryTint,
                                tintedGlass: false
                            )
                            // The litanies in a tile of their own
                            Self.card(
                                route: .litanies,
                                symbol: "list.star",
                                title: loc.string("text_litanies"),
                                subtitle: Litany.allCases.map { loc.title($0.titleKey) }.joined(separator: " · "),
                                tint: Litany.tint,
                                tintedGlass: false
                            )

                            weekStrip
                            // The challenge of the season: Advent, Lent, May, October
                            if let challenge = Challenges.current() {
                                ChallengeRow(challenge: challenge)
                            }
                            liturgyRow
                            if YearSummary.isSeason(), !app.log.isEmpty {
                                yearSummaryRow
                            } else if YearSummary.isMonthSeason(), !app.log.isEmpty {
                                monthSummaryRow
                            }
                            intentionsRow
                            collectionRow
                            achievementsRow
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .onScrollPhaseChange { _, phase in
                if isScrolling != phase.isScrolling { isScrolling = phase.isScrolling }
            }
            .accessibilityIdentifier("home.scroll")
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { languageMenu }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.guide) {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel(loc.string("ui_guide"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(loc.title("text_settings"))
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView().appStyle() }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 10) {
            // The same cross as on the title screen, at a smaller scale
            LatinCross()
                .fill(LinearGradient(colors: colorScheme.crossColors(tint: Self.rosaryTint),
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 46, height: 80)
                .shadow(color: Self.rosaryTint.opacity(0.9), radius: 14)
                .shadow(color: colorScheme.crossHighlight, radius: 4)
                // Cross with its glow drawn once into a single layer (padding so the shadow is not clipped)
                .padding(32)
                .drawingGroup()
                .padding(-32)
                .padding(.vertical, 2)
                .accessibilityHidden(true)

            // The app name as on the title screen, at the same smaller scale as the cross
            Text("Pray")
                .font(.system(size: 34, weight: .medium))
                .tracking(2.5)
                // Letter spacing also adds space after the last letter – balance it on the left
                .padding(.leading, 2.5)
                .foregroundStyle(LinearGradient(colors: colorScheme.crossColors(tint: Self.rosaryTint),
                                                startPoint: .top, endPoint: .bottom))
                .shadow(color: Self.rosaryTint.opacity(0.9), radius: 14)
                .shadow(color: colorScheme.crossHighlight, radius: 4)
                .padding(32)
                .drawingGroup()
                .padding(-32)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, 8)
    }

    private var languageMenu: some View {
        Menu {
            // One choice changes the language of the app and all prayers; separate languages – in settings
            // The system language first, in its own section titled "System" (like the system theme)
            Section(loc.string("ui_appearance_system")) {
                languageButton(Localizer.defaultLanguage)
            }
            Section {
                ForEach(AppLanguage.ordered.dropFirst()) { language in
                    languageButton(language)
                }
            }
        } label: {
            Label(loc.language.nativeName, systemImage: "globe")
        }
        .accessibilityLabel(loc.title("text_language"))
    }

    private func languageButton(_ language: AppLanguage) -> some View {
        Button {
            loc.selectAll(language)
        } label: {
            if language == loc.language && loc.usesSingleLanguage {
                Label(language.nativeName, systemImage: "checkmark")
            } else {
                Text(language.nativeName)
            }
        }
    }

    // MARK: Prayer cards

    /// `tintedGlass`: the card glass in the prayer color (the prayer cards) or neutral like the rows below it
    static func card(route: Route, symbol: String, title: String, subtitle: String?, tint: Color,
                     tintedGlass: Bool = true) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.title)
                    .frame(width: 58, height: 58)
                    .glassEffect(.regular.tint(tint.opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(.title3, weight: .bold))
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(Color.primary.opacity(0.75))
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(tint.opacity(tintedGlass ? 0.25 : 0)).interactive(), in: .rect(cornerRadius: 30))
        // For UI tests, independent of the app language
        .accessibilityIdentifier("home.\(String(describing: route))")
    }

    // MARK: Achievements

    /// The liturgical day: the season (with its color) and today's celebration
    private var liturgyRow: some View {
        let today = Date.now
        let season = Liturgy.season(on: today)
        let color = Color(red: season.color.red, green: season.color.green, blue: season.color.blue)
        let feast = Liturgy.feasts(on: today, language: loc.language).first
        return NavigationLink(value: Route.liturgy) {
            HStack(spacing: 14) {
                Image(systemName: "book.closed.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .glassEffect(.regular.tint(color.opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(feast.map { loc.string($0.titleKey) } ?? loc.string(season.titleKey))
                        .font(.system(.headline))
                        .lineLimit(2)
                    Text(feast == nil ? loc.string("ui_liturgy") : loc.string(season.titleKey))
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }

    /// From December to mid-January: an invitation to look back at the year
    private var yearSummaryRow: some View {
        summaryRow(route: .yearSummary,
                   title: "\(loc.string("ui_year_summary_title")) \(String(YearSummary.seasonYear()))",
                   hint: loc.string("ui_year_summary_home_hint"))
    }

    /// In the first week of a month: the month before
    private var monthSummaryRow: some View {
        let previous = YearSummary.previousMonth()
        let date = Calendar.current.date(from: DateComponents(year: previous.year, month: previous.month, day: 1)) ?? .now
        let name = loc.language == .latin ? "\(previous.month)"
            : date.formatted(.dateTime.month(.wide).locale(Locale(identifier: loc.language.code))).capitalizedFirst
        return summaryRow(route: .monthSummary, title: "\(name) \(String(previous.year))",
                          hint: loc.string("ui_month_summary_home_hint"))
    }

    private func summaryRow(route: Route, title: String, hint: String) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .glassEffect(.regular.tint(Color(red: 0.55, green: 0.42, blue: 0.92).opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.headline))
                    Text(hint)
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }

    /// The user's intentions: how many are being prayed for
    private var intentionsRow: some View {
        let active = app.intentions.filter { $0.answered == nil }.count
        return NavigationLink(value: Route.intentions) {
            HStack(spacing: 14) {
                Image(systemName: "heart.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .glassEffect(.regular.tint(Color(red: 0.90, green: 0.42, blue: 0.52).opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(loc.string("ui_intentions"))
                        .font(.system(.headline))
                    Text(active > 0 ? "\(loc.string("ui_intentions_active")): \(active)" : loc.string("ui_intentions_home_hint"))
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }

    /// The collection of cards: how many are collected, with the three newest
    private var collectionRow: some View {
        let recent = app.cardUnlocks.sorted { $0.value > $1.value }.prefix(3).compactMap { CardCollection.byId[$0.key] }
        return NavigationLink(value: Route.collection) {
            HStack(spacing: 14) {
                Image(systemName: "person.crop.square.on.square.angled.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .glassEffect(.regular.tint(Color(red: 0.85, green: 0.65, blue: 0.25).opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(loc.string("ui_collection"))
                        .font(.system(.headline))
                    Text("\(loc.string("ui_unlocked")): \(app.cardUnlocks.count) / \(CardCollection.all.count)")
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                }

                Spacer(minLength: 0)

                HStack(spacing: -10) {
                    ForEach(recent) { card in
                        CardArt(card: card)
                            .frame(width: 26, height: 32)
                            .clipShape(.rect(cornerRadius: 6))
                    }
                }
                .accessibilityHidden(true)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }

    private var achievementsRow: some View {
        let statuses = app.achievements.values
        let unlocked = statuses.filter(\.isUnlocked).count
        // The three most recently unlocked badges
        let recent = statuses.filter(\.isUnlocked)
            .sorted { ($0.unlockedAt ?? .distantPast) > ($1.unlockedAt ?? .distantPast) }
            .prefix(3)

        return NavigationLink(value: Route.achievements) {
            HStack(spacing: 14) {
                Image(systemName: "trophy.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
                    .glassEffect(.regular.tint(Color(red: 0.95, green: 0.74, blue: 0.30).opacity(0.55)), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(loc.string("ui_achievements"))
                        .font(.system(.headline))
                    Text("\(loc.string("ui_unlocked")): \(unlocked) / \(Achievements.all.count)")
                        .font(.footnote)
                        .foregroundStyle(Color.primary.opacity(0.75))
                }

                Spacer(minLength: 0)

                HStack(spacing: -10) {
                    ForEach(Array(recent), id: \.achievement.id) { status in
                        AchievementBadge(achievement: status.achievement, unlocked: true, size: 32)
                    }
                }
                .accessibilityHidden(true)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }

    // MARK: Last 7 days → history

    private var lastSevenDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    private var weekStrip: some View {
        let streak = app.streak
        let prayerDays = app.prayerDays

        return NavigationLink(value: Route.history) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(loc.string("ui_history"), systemImage: "calendar")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if prayerDays > 0 {
                        // Prayer day counter; filled icon once today already counts
                        Label("\(prayerDays)", systemImage: app.isTodayPrayerDay ? "checkmark.seal.fill" : "checkmark.seal")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .accessibilityLabel("\(loc.string("ui_prayer_days")): \(prayerDays)")
                    }
                    if streak > 0 {
                        // A shield while yesterday was missed but protected – today keeps the streak going
                        let protected = !app.isTodayPrayerDay && app.isStreakProtected
                        Label("\(streak)", systemImage: protected ? "shield.lefthalf.filled" : "flame.fill")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .accessibilityLabel("\(loc.string("ui_streak")): \(streak)"
                                                + (protected ? ". \(loc.string("ui_streak_protected"))" : ""))
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.primary.opacity(0.6))
                }

                HStack(spacing: 0) {
                    ForEach(lastSevenDays, id: \.self) { day in
                        let entries = app.entries(on: day)
                        VStack(spacing: 6) {
                            ZStack {
                                if let first = entries.first {
                                    Circle().fill(SessionInfo.tint(for: first.sessionId).opacity(0.85))
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                } else {
                                    Circle().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1)
                                }
                            }
                            .frame(width: 30, height: 30)

                            Text("\(calendar.component(.day, from: day))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Color.primary.opacity(calendar.isDateInToday(day) ? 1 : 0.65))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 30))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 30))
    }
}
