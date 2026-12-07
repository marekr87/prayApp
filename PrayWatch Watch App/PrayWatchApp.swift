import SwiftUI

@main
struct PrayWatchApp: App {
    @State private var progress = PrayerProgress()
    /// The lists opened from the menu (the parts of the rosary, the roses)
    @State private var path: [String] = []

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $path) {
                if let id = progress.prayerId, let prayer = WatchSession.shared.snapshot?.prayer(id) {
                    PrayerView(prayer: prayer, progress: progress)
                } else {
                    HomeView(progress: progress)
                        .navigationDestination(for: String.self) { id in
                            if let section = WatchSession.shared.snapshot?.sections.first(where: { $0.id == id }) {
                                SectionView(section: section, progress: progress)
                            }
                        }
                }
            }
            // A prayer chosen in a list opens in place of the menu – the list closes
            .onChange(of: progress.prayerId) { _, id in if id != nil { path.removeAll() } }
            .task { WatchSession.shared.start() }
        }
    }
}

extension Color {
    init(rgb: [Double]) {
        self.init(red: rgb.first ?? 0.5, green: rgb.dropFirst().first ?? 0.5, blue: rgb.dropFirst(2).first ?? 0.5)
    }
}

// MARK: - The prayers to choose (the same cards as the phone's home screen)

struct HomeView: View {
    let progress: PrayerProgress
    private var snapshot: WatchSnapshot? { WatchSession.shared.snapshot }

    var body: some View {
        if let snapshot {
            List(snapshot.sections) { section in
                if section.prayers.count == 1, let id = section.prayers.first {
                    Button { progress.begin(id) } label: { SectionRow(section: section) }
                } else {
                    NavigationLink(value: section.id) { SectionRow(section: section) }
                }
            }
            .navigationTitle("Pray")
        } else {
            // The prayers come from the phone, in the languages chosen there
            VStack(spacing: 10) {
                Image(systemName: "iphone")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text(Self.openOnPhone)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            }
            .navigationTitle("Pray")
        }
    }

    /// Before the phone has sent anything – in the watch's language
    static var openOnPhone: String {
        let texts = [
            "pl": "Otwórz Pray na iPhonie, aby przesłać modlitwy.",
            "de": "Öffne Pray auf dem iPhone, um die Gebete zu übertragen.",
            "fr": "Ouvre Pray sur l’iPhone pour transférer les prières.",
            "it": "Apri Pray sull’iPhone per trasferire le preghiere.",
            "es": "Abre Pray en el iPhone para enviar las oraciones.",
            "pt": "Abra o Pray no iPhone para enviar as orações.",
            "nl": "Open Pray op je iPhone om de gebeden over te zetten.",
            "sv": "Öppna Pray på iPhone för att föra över bönerna.",
            "hr": "Otvori Pray na iPhoneu da preneseš molitve.",
            "tr": "Duaları aktarmak için iPhone’da Pray’i aç.",
        ]
        let code = Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en"
        return texts[code] ?? "Open Pray on your iPhone to send the prayers."
    }
}

struct SectionRow: View {
    let section: WatchSnapshot.Section

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: section.symbol)
                .foregroundStyle(Color(rgb: section.tint))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(section.title)
                    .font(.headline)
                    .lineLimit(2)
                if let subtitle = section.subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
        }
    }
}

/// The prayers of one card: the parts of the rosary (today's first), the novena parts, the roses
struct SectionView: View {
    let section: WatchSnapshot.Section
    let progress: PrayerProgress
    private var snapshot: WatchSnapshot? { WatchSession.shared.snapshot }

    var body: some View {
        let today = snapshot?.todaySet()
        let prayers = section.prayers.compactMap { snapshot?.prayer($0) }
        // Today's mysteries first, as on the phone (not for the novena – its parts go in order)
        let ordered = section.id == "pompeian" ? prayers
            : prayers.filter { $0.id.hasSuffix(".\(today ?? "-")") } + prayers.filter { !$0.id.hasSuffix(".\(today ?? "-")") }
        List(ordered) { prayer in
            Button { progress.begin(prayer.id) } label: {
                HStack(spacing: 10) {
                    Image(systemName: section.done.contains(prayer.id) ? "checkmark.circle.fill" : prayer.symbol)
                        .foregroundStyle(Color(rgb: prayer.tint))
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        if section.id != "pompeian", section.id != "rose", let today, prayer.id.hasSuffix(".\(today)") {
                            Text(snapshot?.word("dayMysteries", "") ?? "")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Text(section.id == "rose" ? prayer.title : (prayer.subtitle ?? prayer.title))
                            .font(.headline)
                            .lineLimit(2)
                        if section.id == "rose", let subtitle = prayer.subtitle {
                            Text(subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                        }
                    }
                }
            }
        }
        .navigationTitle(section.title)
    }
}

// MARK: - Praying, step by step

/// One step at a time, like the cards on the phone: the decade, the prayer and its text.
/// A tap on the text or the button goes on; the Digital Crown scrolls a long text.
struct PrayerView: View {
    let prayer: WatchSnapshot.Prayer
    let progress: PrayerProgress
    private var snapshot: WatchSnapshot? { WatchSession.shared.snapshot }

    var body: some View {
        let tint = Color(rgb: prayer.tint)
        Group {
            if progress.step >= prayer.steps.count {
                finished(tint: tint)
            } else {
                let step = prayer.steps[progress.step]
                ScrollView {
                    StepContent(step: step, prayer: prayer, text: snapshot?.texts[safe: step.text] ?? "", tint: tint,
                                position: "\(progress.step + 1) / \(prayer.steps.count)",
                                // A small screen: at most half as large again as the system text
                                textScale: min(snapshot?.textScale ?? 1, 1.5), bold: snapshot?.boldText ?? false)
                        .contentShape(.rect)
                        .onTapGesture { withAnimation(.snappy) { progress.advance(in: prayer) } }
                }
                // Each step starts at the top
                .id(progress.step)
                .toolbar {
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button { withAnimation(.snappy) { progress.back() } } label: {
                            Image(systemName: "chevron.left")
                        }
                        .disabled(progress.step == 0)
                        .accessibilityLabel(snapshot?.word("back", "Back") ?? "Back")

                        Spacer()

                        let isLast = progress.step == prayer.steps.count - 1
                        Button { withAnimation(.snappy) { progress.advance(in: prayer) } } label: {
                            Image(systemName: isLast ? "checkmark" : "chevron.right")
                        }
                        .tint(tint)
                        // Double tap with the fingers goes on – praying without touching the screen
                        .handGestureShortcut(.primaryAction)
                        .accessibilityLabel(isLast ? snapshot?.word("finish", "Finish") ?? "Finish"
                                                   : snapshot?.word("next", "Next") ?? "Next")
                    }
                }
            }
        }
        .navigationTitle(prayer.title)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { progress.close() } label: { Image(systemName: "xmark") }
            }
        }
    }

    private func finished(tint: Color) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(tint)
            Text(snapshot?.word("finished", "✓") ?? "✓")
                .font(.headline)
            Button { progress.close() } label: {
                Text(snapshot?.word("done", "OK") ?? "OK")
            }
        }
    }
}

/// What a card on the phone shows, in a smaller size
struct StepContent: View {
    let step: WatchSnapshot.Step
    let prayer: WatchSnapshot.Prayer
    let text: String
    let tint: Color
    /// "12 / 81" – the step within the prayer
    let position: String
    /// The prayer text size and bold, as chosen in the accessibility settings on the phone
    let textScale: Double
    let bold: Bool
    @ScaledMetric(relativeTo: .footnote) private var textSize = 15.0
    @ScaledMetric(relativeTo: .headline) private var titleSize = 17.0

    var body: some View {
        VStack(spacing: 6) {
            Text(position)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)

            if let heading = step.heading {
                Text(heading)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
            } else if let subtitle = prayer.subtitle {
                Text(subtitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
            }

            if let badge = step.badge {
                Text(badge)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(tint.opacity(0.3), in: .capsule)
            }

            Text(step.title)
                .font(.system(size: titleSize * (step.isAnnouncement ? 1.15 : 1) * min(textScale, 1.25), weight: .bold))
                .multilineTextAlignment(.center)

            if let fruit = step.fruit {
                Label(fruit, systemImage: "leaf.fill")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let total = step.beadTotal, !step.isAnnouncement {
                Beads(total: total, filled: step.beadFilled, tint: tint)
            }

            Text(text)
                .font(.system(size: textSize * textScale, weight: bold ? .semibold : .regular))
                .multilineTextAlignment(.center)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        // VoiceOver reads the step as one: where we are, the prayer and its text
        .accessibilityElement(children: .combine)
    }
}

/// The beads of a decade, like the counter on the phone
struct Beads: View {
    let total: Int
    let filled: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...max(total, 1), id: \.self) { bead in
                Circle()
                    .fill(bead <= filled ? tint : Color.gray.opacity(0.35))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(filled) / \(total)")
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
