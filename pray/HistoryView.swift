import SwiftUI

/// Calendar of finished prayers.
struct HistoryView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @AppStorage(AppPalette.storageKey) private var palette: AppPalette = .color

    @State private var month: Date = HistoryView.startOfMonth(.now)
    @State private var selected: Date = Calendar.current.startOfDay(for: .now)
    /// Prayer chosen to be added to the selected day (waiting for confirmation)
    @State private var pendingAdd: String?
    /// Entry waiting for confirmation of removal
    @State private var pendingRemoval: PrayerLogEntry?

    private let tint = Color(red: 0.42, green: 0.45, blue: 0.95)
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private static let latinMonths = ["Ianuarius", "Februarius", "Martius", "Aprilis", "Maius", "Iunius",
                                      "Iulius", "Augustus", "September", "October", "November", "December"]

    var body: some View {
        ZStack {
            AuroraBackground(tint: tint)

            ScrollView {
                VStack(spacing: 18) {
                    Text(loc.string("ui_history"))
                        .font(.system(.largeTitle, weight: .bold))

                    statsCard
                    calendarCard
                    dayCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // The whole year in numbers
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.yearSummary) {
                    Image(systemName: "chart.bar.xaxis")
                }
                .accessibilityLabel(loc.string("ui_year_summary"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: statsText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(loc.string("ui_share"))
            }
        }
    }

    /// Text for sharing: streak, number of prayers, achievements
    private var statsText: String {
        let unlocked = app.achievements.values.filter(\.isUnlocked).count
        return [
            "🙏 Pray",
            "🔥 \(loc.string("ui_streak")): \(app.streak)",
            "📅 \(loc.string("ui_prayer_days")): \(app.prayerDays)",
            "✅ \(loc.string("ui_completed")): \(app.log.count)",
            "🏅 \(loc.string("ui_achievements")): \(unlocked) / \(Achievements.all.count)"
        ].joined(separator: "\n")
    }

    // MARK: Data

    private var calendar: Calendar { .current }

    private static func startOfMonth(_ date: Date) -> Date {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: date)) ?? date
    }

    /// Entries from the current month grouped by day
    private var entriesByDay: [Date: [PrayerLogEntry]] {
        Dictionary(grouping: app.log.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }) {
            calendar.startOfDay(for: $0.date)
        }
    }

    /// Days of the month with empty cells at the start (week starts on Monday)
    private var cells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: month) // 1 = Sunday
        let leading = (weekday + 5) % 7
        let days = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: leading) + days
    }

    private var monthTitle: String {
        if loc.language == .latin {
            let index = calendar.component(.month, from: month) - 1
            return "\(Self.latinMonths[index]) \(calendar.component(.year, from: month))"
        }
        return loc.format(month, Date.FormatStyle().month(.wide).year()).capitalizedFirst
    }

    private var weekdaySymbols: [String] {
        loc.list("days_of_the_week").map { name in
            let word = name.split(separator: " ").last.map(String.init) ?? name
            return String(word.prefix(2)).capitalizedFirst
        }
    }

    // MARK: Counters

    private var statsCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 0) {
                statItem(value: app.prayerDays, label: loc.string("ui_prayer_days"),
                         symbol: app.isTodayPrayerDay ? "checkmark.seal.fill" : "checkmark.seal")
                statItem(value: app.streak, label: loc.string("ui_streak"), symbol: "flame.fill")
            }

            Text(loc.string("ui_prayer_days_hint"))
                .font(.caption)
                .foregroundStyle(Color.primary.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular.tint(tint.opacity(0.2)), in: .rect(cornerRadius: 30))
    }

    private func statItem(value: Int, label: String, symbol: String) -> some View {
        VStack(spacing: 4) {
            Label("\(value)", systemImage: symbol)
                .font(.system(.title2, weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.primary.opacity(0.75))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: Calendar

    private var calendarCard: some View {
        let grouped = entriesByDay
        let monthCount = grouped.values.reduce(0) { $0 + $1.count }

        return VStack(spacing: 14) {
            HStack {
                Button { changeMonth(by: -1) } label: {
                    Image(systemName: "chevron.left").frame(width: 22, height: 22)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)

                Spacer()

                VStack(spacing: 2) {
                    Text(monthTitle)
                        .font(.system(.title3, weight: .semibold))
                        .contentTransition(.numericText())
                    Text("\(loc.string("ui_completed")): \(monthCount)")
                        .font(.caption)
                        .foregroundStyle(Color.primary.opacity(0.7))
                }

                Spacer()

                Button { changeMonth(by: 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 22, height: 22)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
            }

            LazyVGrid(columns: columns, spacing: 6) {
                // (the calendar grid has a limited text size so that 7 columns always fit)
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.primary.opacity(0.6))
                }

                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day, entries: grouped[calendar.startOfDay(for: day)] ?? [])
                    } else {
                        Color.clear.frame(minHeight: 46)
                    }
                }
            }
        }
        .padding(18)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .glassEffect(.regular.tint(tint.opacity(0.2)), in: .rect(cornerRadius: 30))
    }

    private func dayCell(_ day: Date, entries: [PrayerLogEntry]) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let isToday = calendar.isDateInToday(day)

        return Button {
            withAnimation(.smooth) { selected = calendar.startOfDay(for: day) }
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.callout.weight(isToday ? .bold : .regular).monospacedDigit())

                HStack(spacing: 2) {
                    ForEach(entries.prefix(3)) { entry in
                        // Without color the prayer tints turn into shades close to the background –
                        // the text color keeps the dots visible
                        Circle()
                            .fill(palette.removesColor ? Color.primary : SessionInfo.tint(for: entry.sessionId))
                            .frame(width: palette.removesColor ? 7 : 6, height: palette.removesColor ? 7 : 6)
                    }
                }
                .frame(height: 7)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 46)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.primary.opacity(isSelected ? 0.22 : (entries.isEmpty ? 0 : 0.07)))
            }
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.6), lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func changeMonth(by value: Int) {
        guard let newMonth = calendar.date(byAdding: .month, value: value, to: month) else { return }
        withAnimation(.smooth) { month = newMonth }
    }

    // MARK: Selected day

    private var dayCard: some View {
        let entries = app.entries(on: selected)

        return VStack(alignment: .leading, spacing: 12) {
            Text(loc.format(selected, Date.FormatStyle().weekday(.wide).day().month(.wide)).capitalizedFirst)
                .font(.system(.headline))

            if entries.isEmpty {
                Text(loc.string("ui_no_prayers"))
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.7))
            } else {
                ForEach(entries) { entry in
                    entryRow(entry)
                }
            }

            if app.canAddPrayer(on: selected) {
                addPrayerMenu
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .animation(.smooth, value: selected)
        .confirmationDialog(loc.string("ui_mark_prayed_title"),
                            isPresented: Binding(get: { pendingAdd != nil }, set: { if !$0 { pendingAdd = nil } }),
                            titleVisibility: .visible) {
            Button(loc.string("ui_mark_prayed_confirm")) {
                if let id = pendingAdd {
                    withAnimation(.smooth) { app.addPrayerAfterwards(id, on: selected) }
                }
                pendingAdd = nil
            }
        } message: {
            Text(loc.string("ui_mark_prayed_message"))
        }
        .confirmationDialog(loc.string("ui_delete_entry_title"),
                            isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                            titleVisibility: .visible) {
            Button(loc.string("ui_delete_entry"), role: .destructive) {
                if let entry = pendingRemoval {
                    withAnimation(.smooth) { app.remove(entry) }
                }
                pendingRemoval = nil
            }
        } message: {
            Text(loc.string("ui_delete_entry_message"))
        }
    }

    /// Adds a prayer prayed outside the app to the selected day – the rosary or the chaplet
    /// (the Pompeian novena keeps its own day count)
    private var addPrayerMenu: some View {
        Menu {
            Section(loc.title("text_rosary")) {
                ForEach(MysterySet.allCases) { set in
                    Button {
                        pendingAdd = "rosary.\(set.rawValue)"
                    } label: {
                        Label(loc.string(set.titleKey), systemImage: set.symbol)
                    }
                }
            }
            Section(loc.title("text_rosary_additions")) {
                ForEach(MysterySet.allCases) { set in
                    Button {
                        pendingAdd = "\(RosaryAdditions.idPrefix)\(set.rawValue)"
                    } label: {
                        Label(loc.string(set.titleKey), systemImage: set.symbol)
                    }
                }
            }
            Button {
                pendingAdd = "chaplet"
            } label: {
                Label(loc.title("text_chaplet"), systemImage: SessionInfo.symbol(for: "chaplet"))
            }
            // Each rose separately – the decade is added to the right rose with that day's mystery
            ForEach(app.roses) { rose in
                Button {
                    pendingAdd = rose.sessionId
                } label: {
                    Label(app.roses.count > 1 ? loc.roseName(rose, in: app.roses) : loc.title("text_rose"),
                          systemImage: Sessions.roseSymbol)
                }
            }
        } label: {
            Label(loc.string("ui_add_prayer"), systemImage: "plus.circle")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    @ViewBuilder
    private func entryRow(_ entry: PrayerLogEntry) -> some View {
        let row = entryContent(entry)
        if app.canRemove(entry) {
            // Only entries marked outside the app can be removed (touch and hold)
            row.contextMenu {
                Button(role: .destructive) {
                    pendingRemoval = entry
                } label: {
                    Label(loc.string("ui_delete_entry"), systemImage: "trash")
                }
            }
        } else {
            row
        }
    }

    /// The prayer name; for a rose also the name of the rose, e.g. "Living Rosary · Rose of St. Joseph"
    private func title(of entry: PrayerLogEntry) -> String {
        guard let roseId = SessionInfo.roseId(for: entry.sessionId), let rose = app.rose(roseId),
              !rose.name.isEmpty || app.roses.count > 1 else { return loc.sessionTitle(entry.sessionId) }
        // An unnamed rose is already called "Living Rosary 2"
        if rose.name.isEmpty { return loc.roseName(rose, in: app.roses) }
        return "\(loc.title("text_rose")) · \(rose.name)"
    }

    private func entryContent(_ entry: PrayerLogEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: SessionInfo.symbol(for: entry.sessionId))
                .font(.body)
                .frame(width: 38, height: 38)
                .glassEffect(.regular.tint(SessionInfo.tint(for: entry.sessionId).opacity(0.55)), in: .circle)

            VStack(alignment: .leading, spacing: 2) {
                Text(title(of: entry))
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.leading)
                if let id = entry.roseMystery, let mystery = RoseMystery(id: id) {
                    Text(loc.roseMysteryFullTitle(mystery))
                        .font(.caption)
                        .foregroundStyle(Color.primary.opacity(0.7))
                }
                if let intention = entry.intention {
                    Label(intention, systemImage: "heart.fill")
                        .font(.caption)
                        .foregroundStyle(Color.primary.opacity(0.7))
                        .lineLimit(2)
                }
                if entry.outsideApp == true {
                    Label(loc.string("ui_outside_app"), systemImage: "checkmark.seal")
                        .font(.caption)
                        .foregroundStyle(Color.primary.opacity(0.7))
                }
            }

            Spacer(minLength: 0)

            if entry.timeUnknown != true {
                Text(entry.date.formatted(date: .omitted, time: .shortened))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.primary.opacity(0.7))
            }
        }
        .contentShape(.rect)
    }
}
