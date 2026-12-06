import SwiftUI

/// The liturgical day: the season with its color, today's celebration, prayers the app suggests
/// for today and the coming solemnities and feasts. Names only – no new prayer texts.
struct LiturgyView: View {
    @Environment(Localizer.self) private var loc

    private let today = Date.now

    private var season: Liturgy.Season { Liturgy.season(on: today) }
    private var seasonColor: Color {
        let c = season.color
        return Color(red: c.red, green: c.green, blue: c.blue)
    }

    var body: some View {
        ZStack {
            AuroraBackground(tint: seasonColor)

            ScrollView {
                VStack(spacing: 16) {
                    todayCard
                    suggestions
                    upcoming
                    Text(loc.string("ui_liturgy_hint"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string("ui_liturgy"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var todayCard: some View {
        VStack(spacing: 8) {
            Text(loc.format(today, Date.FormatStyle().weekday(.wide).day().month(.wide)).capitalizedFirst)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Circle().fill(seasonColor).frame(width: 12, height: 12)
                Text(loc.string(season.titleKey))
                    .font(.headline)
            }
            ForEach(Liturgy.feasts(on: today, language: loc.language), id: \.self) { feast in
                Text(loc.string(feast.titleKey))
                    .font(.system(.title3, weight: .bold))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .glassEffect(.regular.tint(seasonColor.opacity(0.18)), in: .rect(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }

    // MARK: Prayers for today (only those the app has)

    private struct Suggestion: Identifiable {
        let id: String
        let text: String
        let symbol: String
        let route: Route?
    }

    private var todaysSuggestions: [Suggestion] {
        let calendar = Calendar.current
        var list: [Suggestion] = []
        if Liturgy.isDivineMercyNovena(today) {
            list.append(Suggestion(id: "mercy", text: loc.string("lit_tip_mercy_novena"), symbol: "drop.fill", route: .chaplet))
        }
        if calendar.component(.weekday, from: today) == 6 {
            list.append(Suggestion(id: "friday", text: loc.string("lit_tip_friday"), symbol: "clock.fill", route: .chaplet))
        }
        let month = calendar.component(.month, from: today)
        let set = MysterySet.forToday(today)
        if month == 10 {
            list.append(Suggestion(id: "october", text: loc.string("lit_tip_october"), symbol: "circle.hexagongrid.fill",
                                   route: .rosary(set)))
        } else if month == 5 {
            list.append(Suggestion(id: "may", text: loc.string("lit_tip_may"), symbol: "circle.hexagongrid.fill",
                                   route: .rosary(set)))
        }
        // Always: the rosary with the mysteries of the day, and the noon prayer of the season
        list.append(Suggestion(id: "rosary", text: "\(loc.title("text_day_mysteries")): \(loc.string(set.titleKey))",
                               symbol: set.symbol, route: .rosary(set)))
        list.append(Suggestion(id: "noon", text: loc.string(Liturgy.isEasterSeason(today) ? "lit_tip_regina" : "lit_tip_angelus"),
                               symbol: "bell.fill", route: .angelus))
        return list
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.string("ui_liturgy_suggested"))
                .font(.headline)
                .padding(.leading, 4)
            ForEach(todaysSuggestions) { suggestion in
                if let route = suggestion.route {
                    NavigationLink(value: route) { suggestionRow(suggestion, link: true) }
                        .buttonStyle(.plain)
                } else {
                    suggestionRow(suggestion, link: false)
                }
            }
        }
    }

    private func suggestionRow(_ suggestion: Suggestion, link: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: suggestion.symbol)
                .frame(width: 28)
                .foregroundStyle(seasonColor)
            Text(suggestion.text)
                .font(.subheadline)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if link {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .contentShape(.rect)
        .glassEffect(link ? .regular.interactive() : .regular, in: .rect(cornerRadius: 20))
    }

    // MARK: Coming feasts

    private var upcoming: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(loc.string("ui_liturgy_upcoming"))
                .font(.headline)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                let next = Liturgy.upcoming(from: Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today, count: 8, language: loc.language)
                ForEach(Array(next.enumerated()), id: \.offset) { index, item in
                    if index > 0 { Divider().padding(.leading, 16) }
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(loc.format(item.date, Date.FormatStyle().day().month(.abbreviated)))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(loc.string(item.feast.titleKey))
                            .font(.subheadline)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
        }
    }
}
