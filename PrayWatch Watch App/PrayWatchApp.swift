import SwiftUI

@main
struct PrayWatchApp: App {
    @State private var counter = RosaryCounter()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if counter.set == nil {
                    MysteriesChoiceView(counter: counter)
                } else {
                    CounterView(counter: counter)
                }
            }
            .task { WatchSession.shared.start() }
        }
    }
}

// MARK: - Look of each part of the rosary (the same as in the iPhone app)

enum MysteryLook {
    static let order = ["joyfull", "luminous", "sorrowful", "glorious"]

    static func symbol(_ set: String) -> String {
        switch set {
        case "joyfull": "sun.max.fill"
        case "sorrowful": "drop.fill"
        case "glorious": "crown.fill"
        default: "sparkles"
        }
    }

    /// Before the phone has sent the names in the app language
    static func fallbackTitle(_ set: String) -> String {
        switch set {
        case "joyfull": "Joyful Mysteries"
        case "sorrowful": "Sorrowful Mysteries"
        case "glorious": "Glorious Mysteries"
        default: "Luminous Mysteries"
        }
    }

    static func tint(_ set: String) -> Color {
        switch set {
        case "joyfull": Color(red: 0.30, green: 0.62, blue: 0.95)
        case "sorrowful": Color(red: 0.80, green: 0.25, blue: 0.35)
        case "glorious": Color(red: 0.62, green: 0.45, blue: 0.92)
        default: Color(red: 0.95, green: 0.74, blue: 0.30)
        }
    }

    /// The part for today: from the phone, otherwise worked out from the weekday like on the phone
    static func today(_ snapshot: WatchSnapshot?, calendar: Calendar = .current) -> String {
        if let day = snapshot?.days.first(where: { calendar.isDateInToday($0.date) }) { return day.mysterySet }
        switch calendar.component(.weekday, from: .now) {
        case 2, 7: return "joyfull"
        case 3, 6: return "sorrowful"
        case 4, 1: return "glorious"
        default: return "luminous"
        }
    }
}

// MARK: - Choosing the mysteries

struct MysteriesChoiceView: View {
    let counter: RosaryCounter
    private var snapshot: WatchSnapshot? { WatchSession.shared.snapshot }

    var body: some View {
        let today = MysteryLook.today(snapshot)
        List {
            // Today's mysteries first
            ForEach([today] + MysteryLook.order.filter { $0 != today }, id: \.self) { set in
                Button {
                    counter.begin(set)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: MysteryLook.symbol(set))
                            .foregroundStyle(MysteryLook.tint(set))
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            if set == today, let title = snapshot?.dayMysteriesTitle {
                                Text(title)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text(part(set)?.title ?? MysteryLook.fallbackTitle(set))
                                .font(.headline)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
        .navigationTitle(snapshot?.rosaryTitle ?? "Pray")
    }

    private func part(_ set: String) -> WatchSnapshot.MysteryPart? {
        snapshot?.parts.first { $0.id == set }
    }
}

// MARK: - Counting

/// A tap anywhere or a turn of the Digital Crown moves one bead on
struct CounterView: View {
    let counter: RosaryCounter
    @State private var crown = 0.0
    private var snapshot: WatchSnapshot? { WatchSession.shared.snapshot }

    var body: some View {
        let set = counter.set ?? "luminous"
        let tint = MysteryLook.tint(set)
        Group {
            if counter.isFinished {
                finished(tint: tint)
            } else {
                VStack(spacing: 6) {
                    Text(mysteryTitle(set))
                        .font(.footnote.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)

                    ZStack {
                        Circle()
                            .stroke(tint.opacity(0.25), lineWidth: 8)
                        Circle()
                            .trim(from: 0, to: Double(counter.bead) / Double(RosaryCounter.beadsPerDecade))
                            .stroke(tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.snappy, value: counter.bead)
                        VStack(spacing: 0) {
                            Text("\(counter.bead)")
                                .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                                .contentTransition(.numericText())
                            Text("/ \(RosaryCounter.beadsPerDecade)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxHeight: .infinity)

                    // The five decades
                    HStack(spacing: 5) {
                        ForEach(1...RosaryCounter.decades, id: \.self) { decade in
                            Circle()
                                .fill(decade < counter.decade ? tint : (decade == counter.decade ? tint.opacity(0.6) : Color.gray.opacity(0.35)))
                                .frame(width: 7, height: 7)
                        }
                    }
                    .accessibilityHidden(true)
                }
                // The whole screen counts, so one can count without looking
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .onTapGesture { withAnimation(.snappy) { counter.advance() } }
                .focusable()
                .digitalCrownRotation($crown, from: -1_000_000, through: 1_000_000, by: 1, sensitivity: .low,
                                      isContinuous: true, isHapticFeedbackEnabled: false)
                .onChange(of: crown) { old, new in
                    let steps = Int(new.rounded()) - Int(old.rounded())
                    if steps > 0 { withAnimation(.snappy) { counter.advance() } }
                    if steps < 0 { withAnimation(.snappy) { counter.back() } }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(mysteryTitle(set)), \(counter.bead) / \(RosaryCounter.beadsPerDecade)")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { counter.advance() }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    counter.close()
                } label: {
                    Image(systemName: "xmark")
                }
            }
        }
    }

    /// "1. The Annunciation" – from the phone, otherwise just the number of the decade
    private func mysteryTitle(_ set: String) -> String {
        let decade = counter.decade
        guard let mysteries = snapshot?.parts.first(where: { $0.id == set })?.mysteries,
              mysteries.indices.contains(decade - 1) else { return "\(decade) / \(RosaryCounter.decades)" }
        return "\(decade). \(mysteries[decade - 1])"
    }

    private func finished(tint: Color) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(tint)
            Text(snapshot?.finishedTitle ?? "✓")
                .font(.headline)
            Button {
                counter.close()
            } label: {
                Label(snapshot?.startAgain ?? "OK", systemImage: "arrow.counterclockwise")
            }
        }
    }
}
