import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Discreet prayer progress on the Lock Screen and in the Dynamic Island.
struct PrayerLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerActivityAttributes.self) { context in
            PrayerLockScreenView(context: context)
                .activityBackgroundTint(context.attributes.tint.opacity(0.22))
        } dynamicIsland: { context in
            let tint = context.attributes.tint
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.attributes.symbol)
                        .foregroundStyle(tint)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.index + 1)/\(context.state.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    StepTitle(state: context.state)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    PrayerButtons(context: context, showsTextToggle: false)
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(tint)
            } compactTrailing: {
                Text(context.state.beadLabel ?? "\(context.state.index + 1)/\(context.state.count)")
                    .font(.caption2.monospacedDigit())
            } minimal: {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(tint)
            }
            .keylineTint(tint)
        }
    }
}

// MARK: - Lock Screen

struct PrayerLockScreenView: View {
    let context: ActivityViewContext<PrayerActivityAttributes>

    var body: some View {
        if let text = context.state.stepText {
            withText(text)
        } else {
            namesOnly
        }
    }

    /// Default, discreet layout: prayer, step and section names only
    private var namesOnly: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(context.attributes.tint)
                Text(context.attributes.prayerTitle)
                    .lineLimit(1)
                Spacer(minLength: 4)
                counter
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

            StepTitle(state: context.state)

            Text(context.state.section)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            PrayerButtons(context: context)
        }
        .padding(14)
    }

    /// With the prayer text: the step name and small buttons share the top row,
    /// so the text gets all the remaining height
    private func withText(_ text: String) -> some View {
        let state = context.state
        let tint = context.attributes.tint

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button(intent: PreviousPrayerStepIntent()) {
                    Image(systemName: "chevron.left")
                        .frame(width: 22, height: 18)
                }
                .buttonStyle(.bordered)
                .tint(tint)
                .disabled(state.index == 0 && state.textPart == 0)
                .accessibilityLabel(context.attributes.backLabel)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(state.stepTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(state.beadLabel ?? "\(state.index + 1)/\(state.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 2)

                Button(intent: TogglePrayerTextIntent()) {
                    Image(systemName: "eye.slash")
                        .frame(width: 22, height: 18)
                }
                .buttonStyle(.bordered)
                .tint(tint)
                .accessibilityLabel(context.attributes.hideTextLabel)

                // On the last step "next" still goes through the remaining text parts
                if !state.isLast || state.textPart < state.textPartCount - 1 {
                    Button(intent: NextPrayerStepIntent()) {
                        Image(systemName: "chevron.right")
                            .frame(width: 22, height: 18)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
                    .accessibilityLabel(context.attributes.nextLabel)
                } else {
                    Image(systemName: "checkmark")
                        .foregroundStyle(tint)
                        .frame(width: 34, height: 18)
                        .accessibilityLabel(context.attributes.finishHint)
                }
            }
            .font(.subheadline.weight(.semibold))

            // The system sizes the Lock Screen before the text wraps, so the text gets an explicit
            // height; long prayers (e.g. the Creed) shrink to a smaller font to fit in it
            Text(text)
                .font(.system(size: 13))
                .minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .frame(height: Self.textHeight(for: text), alignment: .top)

            if state.textPartCount > 1 {
                TextPartDots(part: state.textPart, count: state.textPartCount, tint: tint)
            }
        }
        .padding(12)
    }

    /// Height for the prayer text: as many 13 pt lines as the text needs on the narrowest
    /// screen (about 50 characters a line). Long prayers come in parts of at most
    /// about 240 characters, so with the part dots the view stays within the 160 pt the system allows.
    static func textHeight(for text: String) -> CGFloat {
        let lines = (Double(text.count) / 50).rounded(.up)
        return CGFloat(min(max(lines, 1) * 16 + 2, 84))
    }

    private var counter: some View {
        Text("\(context.state.index + 1) / \(context.state.count)")
            .monospacedDigit()
    }
}

/// Which part of a long prayer is shown, e.g. ● ○ ○
struct TextPartDots: View {
    let part: Int
    let count: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == part ? tint : Color.secondary.opacity(0.35))
                    .frame(width: index == part ? 14 : 5, height: 5)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("\(part + 1)/\(count)")
    }
}

/// Step name with the bead counter, e.g. "Hail Mary 4/10"
struct StepTitle: View {
    let state: PrayerActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(state.stepTitle)
                .font(.headline)
                .lineLimit(1)
            if let beads = state.beadLabel {
                Text(beads)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Back and next buttons with the beads in between
struct PrayerButtons: View {
    let context: ActivityViewContext<PrayerActivityAttributes>
    /// The text button is only on the Lock Screen (the Dynamic Island has no room for the text)
    var showsTextToggle = true

    var body: some View {
        let state = context.state
        let tint = context.attributes.tint

        HStack(spacing: 10) {
            Button(intent: PreviousPrayerStepIntent()) {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 30)
            }
            .buttonStyle(.bordered)
            .tint(tint)
            .disabled(state.index == 0)
            .accessibilityLabel(context.attributes.backLabel)

            Spacer(minLength: 0)

            if let total = state.beadTotal {
                HStack(spacing: 4) {
                    ForEach(1...total, id: \.self) { bead in
                        Circle()
                            .fill(bead <= state.beadFilled ? tint : Color.secondary.opacity(0.35))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
            } else if state.isLast {
                Text(context.attributes.finishHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            if showsTextToggle {
                Button(intent: TogglePrayerTextIntent()) {
                    Image(systemName: state.showsText ? "eye.slash" : "text.alignleft")
                        .font(.body.weight(.semibold))
                        .frame(width: 36, height: 30)
                }
                .buttonStyle(.bordered)
                .tint(tint)
                .accessibilityLabel(state.showsText ? context.attributes.hideTextLabel
                                                    : context.attributes.showTextLabel)
            }

            if !state.isLast {
                Button(intent: NextPrayerStepIntent()) {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 30)
                }
                .buttonStyle(.borderedProminent)
                .tint(tint)
                .accessibilityLabel(context.attributes.nextLabel)
            } else {
                // Finishing (saving to history) happens in the app
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 30)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension PrayerActivityAttributes {
    var tint: Color { Color(red: tintRed, green: tintGreen, blue: tintBlue) }
}

// MARK: - Preview

extension PrayerActivityAttributes {
    static let preview = PrayerActivityAttributes(
        sessionId: "rosary.joyfull", prayerTitle: "Różaniec · Tajemnice Radosne", symbol: "sun.max.fill",
        tintRed: 0.30, tintGreen: 0.62, tintBlue: 0.95,
        backLabel: "Wstecz", nextLabel: "Dalej", finishHint: "Otwórz aplikację, aby zakończyć",
        showTextLabel: "Pokaż tekst", hideTextLabel: "Ukryj tekst"
    )
}

#Preview("Lock Screen", as: .content, using: PrayerActivityAttributes.preview) {
    PrayerLiveActivityWidget()
} contentStates: {
    PrayerActivityAttributes.ContentState(stepTitle: "Zdrowaś Maryjo", section: "3. Narodzenie Pana Jezusa",
                                          beadLabel: "4/10", beadTotal: 10, beadFilled: 4,
                                          index: 39, count: 80, isLast: false)
    PrayerActivityAttributes.ContentState(stepTitle: "Znak Krzyża", section: "Zakończenie",
                                          beadLabel: nil, beadTotal: nil, beadFilled: 0,
                                          index: 79, count: 80, isLast: true)
}

#Preview("Lock Screen – text", as: .content, using: PrayerActivityAttributes.preview) {
    PrayerLiveActivityWidget()
} contentStates: {
    PrayerActivityAttributes.ContentState(stepTitle: "Zdrowaś Maryjo", section: "3. Narodzenie Pana Jezusa",
                                          beadLabel: "4/10", beadTotal: 10, beadFilled: 4,
                                          index: 39, count: 80, isLast: false, showsText: true,
                                          stepText: "Zdrowaś Maryjo, łaski pełna, Pan z Tobą, błogosławionaś Ty między niewiastami i błogosławiony owoc żywota Twojego, Jezus. Święta Maryjo, Matko Boża, módl się za nami grzesznymi teraz i w godzinę śmierci naszej. Amen.")
    PrayerActivityAttributes.ContentState(stepTitle: "Wierzę w Boga", section: "Początek",
                                          beadLabel: nil, beadTotal: nil, beadFilled: 0,
                                          index: 1, count: 80, isLast: false, showsText: true,
                                          stepText: "Wierzę w Boga, Ojca wszechmogącego, Stworzyciela nieba i ziemi. I w Jezusa Chrystusa, Syna Jego jedynego, Pana naszego, który się począł z Ducha Świętego, narodził się z Maryi Panny, umęczon pod Ponckim Piłatem, ukrzyżowan, umarł i pogrzebion.",
                                          textPart: 0, textPartCount: 3)
}
