import SwiftUI

// MARK: - Summary texts (outside the view so they can be tested)

extension Localizer {
    /// Title: “Prayer completed”, “Novena day 12 completed”…
    func completionTitle(_ completion: PrayerCompletion) -> String {
        switch completion.kind {
        case .rosary, .additions, .chaplet, .angelus:
            return string("ui_prayer_finished")
        case .pompeianPart:
            return string("ui_novena_part_finished")
        case .pompeianDay(let day):
            if day >= PompeianProgress.totalDays { return string("ui_novena_finished") }
            return string("ui_novena_day_finished").replacingOccurrences(of: "%d", with: "\(day)")
        case .rose:
            return string("ui_rose_finished")
        }
    }

    /// Subtitle: the prayer name, for the novena also the day and part,
    /// for the rose the mystery and the days prayed in this month
    func completionSubtitle(_ completion: PrayerCompletion, rose: RoseMembership? = nil,
                            log: [PrayerLogEntry] = []) -> String {
        switch completion.kind {
        case .rosary, .additions, .chaplet, .angelus:
            return sessionTitle(completion.sessionId)
        case .pompeianPart(let set, let day, let partsDone):
            let parts = string("ui_parts_today").replacingOccurrences(of: "%d", with: "\(partsDone)")
            return "\(title("text_pompeian")) · \(string(set.titleKey))\n"
                + "\(string("ui_day")) \(day) / \(PompeianProgress.totalDays) · \(parts)"
        case .pompeianDay(let day):
            let phase = string(day <= PompeianProgress.petitionDays ? "ui_petition" : "ui_thanksgiving")
            return "\(title("text_pompeian")) · \(string("ui_day")) \(day) / \(PompeianProgress.totalDays) · \(phase)"
        case .rose(let mystery, let roseId):
            var lines = [rose.map { $0.name.isEmpty ? title("text_rose") : "\(title("text_rose")) · \($0.name)" }
                ?? title("text_rose")]
            lines.append(roseMysteryFullTitle(mystery))
            if let rose {
                let start = rose.periodStart(at: completion.date)
                let end = rose.nextChange(after: completion.date)
                let done = RoseStats.daysPrayed(log, roseId: roseId, from: start, to: end)
                let total = RoseStats.periodLength(from: start, to: end)
                lines.append("\(string("ui_rose_this_month")): \(done) / \(total)")
            }
            return lines.joined(separator: "\n")
        }
    }
}

// MARK: - Summary after a finished prayer

struct CompletionView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    let completion: PrayerCompletion

    @State private var shareImage: Image?

    private var tint: Color {
        // A whole novena day uses the novena color from the home screen, everything else the prayer color
        if case .pompeianDay = completion.kind { return Color(red: 0.88, green: 0.45, blue: 0.64) }
        return SessionInfo.tint(for: completion.sessionId)
    }

    private var symbol: String {
        if case .pompeianDay = completion.kind { return "checkmark.seal.fill" }
        return SessionInfo.symbol(for: completion.sessionId)
    }

    private var title: String { loc.completionTitle(completion) }
    /// The rose of the finished decade (nil for other prayers)
    private var rose: RoseMembership? {
        if case .rose(_, let roseId) = completion.kind { return app.rose(roseId) }
        return nil
    }

    private var subtitle: String { loc.completionSubtitle(completion, rose: rose, log: app.log) }
    private var dateText: String { loc.format(completion.date, Date.FormatStyle().day().month(.wide).year()) }

    private var stats: String {
        "\(loc.string("ui_prayer_days")): \(app.prayerDays) · \(loc.string("ui_streak")): \(app.streak)"
    }

    private var shareText: String {
        var text = "🙏 \(title)\n\(subtitle)"
        // The rose prays in a common intention – members sharing their decade mention it
        if let intention = rose?.intention, !intention.isEmpty {
            text += "\n\(loc.string("ui_rose_intention")): \(intention)"
        }
        return text + "\n\(dateText) · Pray"
    }

    var body: some View {
        ZStack {
            AuroraBackground(tint: tint)

            VStack(spacing: 16) {
                Spacer(minLength: 0)

                Image(systemName: symbol)
                    .font(.system(size: 46, weight: .semibold))
                    .frame(width: 104, height: 104)
                    .glassEffect(.regular.tint(tint.opacity(0.6)), in: .circle)
                    .symbolEffect(.bounce, value: completion.id)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.title.weight(.bold))
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(Color.primary.opacity(0.85))
                    .multilineTextAlignment(.center)

                Text(stats)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)

                Spacer(minLength: 0)

                GlassEffectContainer(spacing: 14) {
                    HStack(spacing: 14) {
                        Button { dismiss() } label: {
                            Text(loc.string("ui_done"))
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .controlSize(.extraLarge)

                        if let shareImage {
                            ShareLink(
                                item: shareImage,
                                subject: Text(title),
                                message: Text(shareText),
                                preview: SharePreview(title, image: shareImage)
                            ) {
                                Label(loc.string("ui_share"), systemImage: "square.and.arrow.up")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 30)
                            }
                            .buttonStyle(.glassProminent)
                            .buttonBorderShape(.capsule)
                            .controlSize(.extraLarge)
                            .tint(tint)
                        }
                    }
                }
            }
            .padding(24)
        }
        .foregroundStyle(.primary)
        .presentationDetents([.medium, .large])
        .task(id: loc.language) { renderShareImage() }
    }

    /// Image for sharing – the same card as for achievements
    private func renderShareImage() {
        let card = ShareCard(symbol: symbol, tint: tint, title: title, subtitle: subtitle, caption: dateText)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            shareImage = Image(uiImage: uiImage)
        }
    }
}
