import SwiftUI

/// Guide: briefly, what is where and how it works (in the app language).
struct GuideView: View {
    @Environment(Localizer.self) private var loc

    /// Sections – keys guide_<key>_t (title) and guide_<key>_b (body)
    static let sections: [(key: String, symbol: String)] = [
        ("home", "house.fill"),
        ("rosary", "circle.hexagongrid.fill"),
        ("additions", RosaryAdditions.symbol),
        ("praying", "hand.draw.fill"),
        ("finish", "checkmark.circle.fill"),
        ("outside", "checkmark.seal.fill"),
        ("chaplet", "drop.fill"),
        ("pompeian", "calendar"),
        ("rose", "camera.macro"),
        ("litany", "star.fill"),
        ("viacrucis", "cross.fill"),
        ("challenges", "flag.checkered"),
        ("history", "clock.arrow.circlepath"),
        ("achievements", "trophy.fill"),
        ("saints", "person.crop.square.on.square.angled.fill"),
        ("year", "chart.bar.xaxis"),
        ("liturgy", "book.closed.fill"),
        ("languages", "globe"),
        ("appearance", "paintpalette.fill"),
        ("intentions", "heart.fill"),
        ("widget", "square.grid.2x2.fill"),
        ("siri", "mic.fill"),
        ("watch", "applewatch"),
        ("sounds", "speaker.wave.2.fill"),
        ("voice", "waveform"),
        ("accessibility", "accessibility"),
        ("lockscreen", "lock.iphone"),
        ("notifications", "bell.fill"),
        ("icloud", "icloud.fill"),
        ("settings", "arrow.counterclockwise.circle.fill"),
        ("privacy", "lock.fill"),
    ]

    private let tint = Color(red: 0.40, green: 0.55, blue: 0.90)

    var body: some View {
        ZStack {
            AuroraBackground(tint: tint)

            ScrollView {
                VStack(spacing: 14) {
                    Text(loc.string("ui_guide"))
                        .font(.system(.largeTitle, weight: .bold))
                        .padding(.bottom, 4)

                    ForEach(Self.sections, id: \.key) { section in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: section.symbol)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .glassEffect(.regular.tint(tint.opacity(0.5)), in: .circle)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 6) {
                                Text(loc.string("guide_\(section.key)_t"))
                                    .font(.system(.headline))
                                Text(loc.string("guide_\(section.key)_b"))
                                    .font(.subheadline)
                                    .foregroundStyle(Color.primary.opacity(0.85))
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassEffect(.regular.tint(tint.opacity(0.12)), in: .rect(cornerRadius: 24))
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .foregroundStyle(.primary)
        .navigationBarTitleDisplayMode(.inline)
    }
}
