import SwiftUI

// MARK: - Counting with a rosary in hand

/// Counting mode: for praying with a real rosary or in church. A dark screen without the texts –
/// a tap anywhere is the next bead, a swipe to the right goes back. A light tap on every step and a
/// strong one at each new decade let you count without looking (the haptics of the prayer screen).
struct BeadCounterView: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let session: PrayerSession
    @Binding var index: Int
    /// Moves on, and finishes the prayer after the last step
    let advance: () -> Void

    private var step: PrayerStep { session.steps[index] }
    private func content(_ key: String) -> String { loc.string(key, for: session.domain) }

    /// "3. The Crowning with Thorns" or "3 / 5", like the heading of the prayer screen
    private var decadeTitle: String? {
        guard let decade = step.decade else { return nil }
        if let set = session.mysterySet { return "\(decade). \(content(set.mysteryKey(decade)))" }
        return "\(decade) / 5"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()
                if let decadeTitle {
                    Text(decadeTitle)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.55))
                }
                Text(content(step.titleKey))
                    .font(.system(.title, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.8))
                    .contentTransition(.opacity)
                if let total = step.beadTotal {
                    Text("\(step.beadFilled) / \(total)")
                        .font(.system(size: 64, weight: .light, design: .rounded).monospacedDigit())
                        .foregroundStyle(session.tint.opacity(0.9))
                        .contentTransition(.numericText())
                    BeadTracker(count: total, filled: step.beadFilled, tint: session.tint, showsCount: false)
                        .opacity(0.8)
                }
                Spacer()
                Text(loc.string(step.beadTotal == nil ? "ui_counter_hint_steps" : "ui_counter_hint"))
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.4))
                Text("\(index + 1) / \(session.steps.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.35))
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 12)
            .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: index)
        }
        .contentShape(.rect)
        .onTapGesture { advance() }
        .gesture(
            DragGesture(minimumDistance: 40).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                if drag.translation.width > 0 { back() } else { advance() }
            }
        )
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .padding(16)
            .accessibilityLabel(loc.string("ui_done"))
        }
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // VoiceOver: the whole screen is one element; actions for both directions
        .accessibilityElement(children: .combine)
        .accessibilityAction(.magicTap) { advance() }
        .accessibilityAction(named: loc.string("ui_next")) { advance() }
        .accessibilityAction(named: loc.string("ui_back")) { back() }
    }

    private func back() {
        if index > 0 { index -= 1 }
    }
}
