import SwiftUI

// MARK: - The numbers of one year

/// What a year – or one month – of prayer looked like, worked out from the history and the intentions.
struct YearSummary: Equatable {
    enum TimeOfDay: String, CaseIterable {
        case morning, afternoon, evening, night

        /// Morning 5–12, afternoon 12–18, evening 18–22, night 22–5
        static func of(hour: Int) -> TimeOfDay {
            switch hour {
            case 5..<12: .morning
            case 12..<18: .afternoon
            case 18..<22: .evening
            default: .night
            }
        }

        var titleKey: String { "ui_time_\(rawValue)" }

        var symbol: String {
            switch self {
            case .morning: "sunrise.fill"
            case .afternoon: "sun.max.fill"
            case .evening: "sunset.fill"
            case .night: "moon.stars.fill"
            }
        }
    }

    let year: Int
    /// 1…12 for the summary of one month, nil for the whole year
    var month: Int? = nil
    var prayers = 0
    /// Whole rosaries, also with additions
    var rosaries = 0
    var chaplets = 0
    var pompeianParts = 0
    var roseDecades = 0
    var prayerDays = 0
    var longestStreak = 0
    /// The part of the rosary prayed most often (rosaries and novena parts)
    var topMysteries: MysterySet?
    /// When the user prayed most often (prayers added afterwards without a time are left out)
    var timeOfDay: TimeOfDay?
    /// 1…12 – the month with the most prayers
    var busiestMonth: Int?
    var answeredIntentions = 0

    var isEmpty: Bool { prayers == 0 }

    static func make(year: Int, month: Int? = nil, log: [PrayerLogEntry], intentions: [PrayerIntention],
                     calendar: Calendar = .current) -> YearSummary {
        var summary = YearSummary(year: year, month: month)
        func inPeriod(_ date: Date) -> Bool {
            let parts = calendar.dateComponents([.year, .month], from: date)
            return parts.year == year && (month == nil || parts.month == month)
        }
        let entries = log.filter { inPeriod($0.date) }
        summary.prayers = entries.count

        var sets: [MysterySet: Int] = [:]
        var times: [TimeOfDay: Int] = [:]
        var months: [Int: Int] = [:]
        for entry in entries {
            let id = entry.sessionId
            if SessionInfo.isRosary(id) { summary.rosaries += 1 }
            else if id == "chaplet" { summary.chaplets += 1 }
            else if id.hasPrefix("pompeian.") { summary.pompeianParts += 1 }
            else if SessionInfo.isRose(id) { summary.roseDecades += 1 }

            if let set = SessionInfo.mysterySet(for: id) { sets[set, default: 0] += 1 }
            if entry.timeUnknown != true {
                times[TimeOfDay.of(hour: calendar.component(.hour, from: entry.date)), default: 0] += 1
            }
            months[calendar.component(.month, from: entry.date), default: 0] += 1
        }
        // Ties go to the earlier one, so the result does not change between runs
        summary.topMysteries = sets.max { ($0.value, $1.key.order) < ($1.value, $0.key.order) }?.key
        summary.timeOfDay = times.max { ($0.value, $1.key.order) < ($1.value, $0.key.order) }?.key
        // Within one month there is no busiest month to show
        if month == nil { summary.busiestMonth = months.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key }

        let days = Set(entries.filter { $0.countsAsPrayerDay(calendar: calendar) }.map { calendar.startOfDay(for: $0.date) })
        summary.prayerDays = days.count
        summary.longestStreak = longestRun(days, calendar: calendar)

        summary.answeredIntentions = intentions.filter { intention in
            intention.answered.map(inPeriod) ?? false
        }.count
        return summary
    }

    /// The most days in a row
    static func longestRun(_ days: Set<Date>, calendar: Calendar) -> Int {
        var longest = 0, current = 0
        var previous: Date?
        for day in days.sorted() {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) {
                current += 1
            } else {
                current = 1
            }
            longest = max(longest, current)
            previous = day
        }
        return longest
    }

    /// The years that have prayers, newest first
    static func years(in log: [PrayerLogEntry], calendar: Calendar = .current) -> [Int] {
        Set(log.map { calendar.component(.year, from: $0.date) }).sorted(by: >)
    }

    /// From December to mid-January the home screen invites to look back at the year
    static func isSeason(_ date: Date = .now, calendar: Calendar = .current) -> Bool {
        let month = calendar.component(.month, from: date)
        return month == 12 || (month == 1 && calendar.component(.day, from: date) <= 15)
    }

    /// In the first week of a month the home screen invites to look back at the month before
    static func isMonthSeason(_ date: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.component(.day, from: date) <= 7 && !isSeason(date, calendar: calendar)
    }

    /// The month before (year and month)
    static func previousMonth(_ date: Date = .now, calendar: Calendar = .current) -> (year: Int, month: Int) {
        let before = calendar.date(byAdding: .month, value: -1, to: date) ?? date
        let parts = calendar.dateComponents([.year, .month], from: before)
        return (parts.year ?? 2026, parts.month ?? 1)
    }

    /// The year shown in that season: the ending one in December, the past one in January
    static func seasonYear(_ date: Date = .now, calendar: Calendar = .current) -> Int {
        let year = calendar.component(.year, from: date)
        return calendar.component(.month, from: date) == 1 ? year - 1 : year
    }
}

private extension MysterySet {
    var order: Int { MysterySet.allCases.firstIndex(of: self) ?? 0 }
}

private extension YearSummary.TimeOfDay {
    var order: Int { YearSummary.TimeOfDay.allCases.firstIndex(of: self) ?? 0 }
}

// MARK: - The screen

struct YearSummaryView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @State private var year: Int
    /// nil – the whole year
    @State private var month: Int?
    @State private var shareImage: Image?

    private let tint = Color(red: 0.55, green: 0.42, blue: 0.92)

    init(year: Int = YearSummary.seasonYear(), month: Int? = nil) {
        _year = State(initialValue: year)
        _month = State(initialValue: month)
    }

    private var summary: YearSummary {
        YearSummary.make(year: year, month: month, log: app.log, intentions: app.intentions)
    }

    /// "Summary of the year 2026" or "November 2026"
    private var periodTitle: String {
        month.map { "\(monthName($0)) \(year)" } ?? "\(loc.string("ui_year_summary_title")) \(year)"
    }

    /// The year as a whole, or one of its months
    private var periodPicker: some View {
        Picker(loc.string("ui_month"), selection: $month) {
            Text(loc.string("ui_year")).tag(Int?.none)
            ForEach(1...12, id: \.self) { Text(monthName($0)).tag(Int?.some($0)) }
        }
        .pickerStyle(.menu)
    }

    private var years: [Int] {
        var all = YearSummary.years(in: app.log)
        if !all.contains(year) { all.append(year) }
        return all.sorted(by: >)
    }

    var body: some View {
        let summary = summary
        ZStack {
            AuroraBackground(tint: tint)

            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 4) {
                        Text(month.map(monthName) ?? loc.string("ui_year_summary_title"))
                            .font(.system(.title2, weight: .bold))
                        if years.count > 1 {
                            Picker(loc.string("ui_year"), selection: $year) {
                                ForEach(years, id: \.self) { Text(String($0)).tag($0) }
                            }
                            .pickerStyle(.menu)
                        } else {
                            Text(String(year))
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        periodPicker
                    }
                    .padding(.top, 8)

                    if summary.isEmpty {
                        Text(loc.string("ui_year_empty"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(30)
                    } else {
                        tiles(summary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string("ui_year_summary"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let shareImage, !summary.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareImage, message: Text(shareText(summary)),
                              preview: SharePreview(loc.string("ui_year_summary"), image: shareImage)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(loc.string("ui_share"))
                }
            }
        }
        .task(id: "\(year).\(month ?? 0).\(loc.language.rawValue).\(app.log.count)") { renderShareImage(summary) }
    }

    private func tiles(_ summary: YearSummary) -> some View {
        VStack(spacing: 12) {
            // The big number
            VStack(spacing: 2) {
                Text("\(summary.prayers)")
                    .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                Text(loc.string("ui_year_prayers"))
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .glassEffect(.regular.tint(tint.opacity(0.2)), in: .rect(cornerRadius: 28))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                if summary.rosaries > 0 {
                    tile("\(summary.rosaries)", loc.string("ui_year_rosaries"), "circle.hexagongrid.fill")
                }
                if summary.chaplets > 0 {
                    tile("\(summary.chaplets)", loc.string("ui_year_chaplets"), "drop.fill")
                }
                if summary.pompeianParts > 0 {
                    tile("\(summary.pompeianParts)", loc.string("ui_year_pompeian"), "calendar")
                }
                if summary.roseDecades > 0 {
                    tile("\(summary.roseDecades)", loc.string("ui_year_rose"), Sessions.roseSymbol)
                }
                tile("\(summary.prayerDays)", loc.string("ui_prayer_days"), "calendar.badge.checkmark")
                tile("\(summary.longestStreak)", loc.string("ui_year_longest_streak"), "flame.fill")
                if summary.answeredIntentions > 0 {
                    tile("\(summary.answeredIntentions)", loc.string("ui_year_answered"), "checkmark.seal.fill")
                }
            }

            if let set = summary.topMysteries {
                wideTile(loc.string(set.titleKey), loc.string("ui_year_top_mysteries"), set.symbol, set.tint)
            }
            if let time = summary.timeOfDay {
                wideTile(loc.string(time.titleKey), loc.string("ui_year_time_of_day"), time.symbol, tint)
            }
            if let month = summary.busiestMonth {
                wideTile(monthName(month), loc.string("ui_year_busiest_month"), "chart.bar.fill", tint)
            }
        }
    }

    private func tile(_ value: String, _ label: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
            Text(value)
                .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    private func wideTile(_ value: String, _ label: String, _ symbol: String, _ color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.headline)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    /// The month in the app language (Latin – the number)
    private func monthName(_ month: Int) -> String {
        guard loc.language != .latin,
              let date = Calendar.current.date(from: DateComponents(year: year, month: month, day: 1)) else { return "\(month)" }
        return date.formatted(.dateTime.month(.wide).locale(Locale(identifier: loc.language.code))).capitalizedFirst
    }

    private func shareText(_ summary: YearSummary) -> String {
        // "Label: number" – no plural forms to get wrong in any language
        "\(periodTitle) – \(loc.string("ui_year_prayers")): \(summary.prayers), "
            + "\(loc.string("ui_prayer_days")): \(summary.prayerDays)"
    }

    private func renderShareImage(_ summary: YearSummary) {
        guard !summary.isEmpty else { shareImage = nil; return }
        var parts = ["\(summary.prayers) · \(loc.string("ui_year_prayers"))"]
        if summary.rosaries > 0 { parts.append("\(summary.rosaries) · \(loc.string("ui_year_rosaries"))") }
        parts.append("\(summary.prayerDays) · \(loc.string("ui_prayer_days"))")
        let card = ShareCard(symbol: "sparkles", tint: tint, title: periodTitle,
                             subtitle: parts.joined(separator: "\n"), caption: "Pray")
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage { shareImage = Image(uiImage: uiImage) }
    }
}
