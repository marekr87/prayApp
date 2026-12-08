import SwiftUI

// MARK: - Revealing new cards

/// When a prayer brings new cards, they are revealed one after another: the back of the card,
/// a turn in 3D, a flash of the golden halo with sparks, then the card's name. With Reduce Motion
/// the card simply fades in.
struct CardRevealView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("haptics") private var haptics = true
    /// Opens the revealed card
    let open: (String) -> Void

    @State private var angle: Double = 0
    @State private var revealed = false
    @State private var burst = false

    var body: some View {
        if let id = app.newCards.first, let card = CardCollection.byId[id] {
            ZStack {
                Rectangle()
                    .fill(.black.opacity(0.55))
                    .background(.ultraThinMaterial)
                    .ignoresSafeArea()
                    .onTapGesture { next() }

                VStack(spacing: 22) {
                    Text("\(loc.string("ui_card_new")) · \(loc.string(card.category.titleKey))")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.9))

                    ZStack {
                        // Sparks flying out when the card turns
                        ForEach(0..<14, id: \.self) { index in
                            let direction = Double(index) / 14 * 2 * .pi
                            Image(systemName: index.isMultiple(of: 3) ? "sparkle" : "star.fill")
                                .font(.system(size: index.isMultiple(of: 2) ? 14 : 9))
                                .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.45))
                                .offset(x: burst ? cos(direction) * 170 : 0, y: burst ? sin(direction) * 210 : 0)
                                .opacity(burst ? 0 : (revealed ? 1 : 0))
                                .scaleEffect(burst ? 0.4 : 1.2)
                        }
                        .accessibilityHidden(true)
                        // The golden glow behind the card
                        Circle()
                            .fill(RadialGradient(colors: [Color(red: 1, green: 0.85, blue: 0.45).opacity(0.8), .clear],
                                                 center: .center, startRadius: 0, endRadius: 190))
                            .frame(width: 380, height: 380)
                            .scaleEffect(revealed ? 1 : 0.3)
                            .opacity(revealed ? 1 : 0)
                            .accessibilityHidden(true)

                        FlippingCard(card: card, angle: angle)
                            .frame(width: 220, height: 285)
                            .shadow(color: card.tint.opacity(0.6), radius: revealed ? 30 : 8)
                            .accessibilityHidden(true)
                    }
                    .frame(height: 320)

                    VStack(spacing: 6) {
                        Text(card.name(in: loc.language))
                            .font(.system(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        let subtitle = card.category == .saints ? card.years : card.line(in: loc.language)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .opacity(revealed ? 1 : 0)
                    .offset(y: revealed ? 0 : 12)

                    HStack(spacing: 12) {
                        Button(loc.string("ui_card_open")) {
                            open(id)
                            next()
                        }
                        .buttonStyle(.glassProminent)
                        Button(app.newCards.count > 1 ? "\(loc.string("ui_next")) (\(app.newCards.count - 1))" : loc.string("ui_done")) {
                            next()
                        }
                        .buttonStyle(.glass)
                    }
                    .opacity(revealed ? 1 : 0)
                }
                .padding()
            }
            .id(id)
            .transition(.opacity)
            .task(id: id) { await reveal() }
            .sensoryFeedback(trigger: revealed) { _, new in haptics && new ? .success : nil }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }

    private func reveal() async {
        angle = 0
        revealed = false
        burst = false
        try? await Task.sleep(for: .milliseconds(450))
        if reduceMotion {
            angle = 180
            withAnimation(.easeInOut(duration: 0.4)) { revealed = true }
            return
        }
        withAnimation(.spring(duration: 0.9, bounce: 0.25)) { angle = 180 }
        try? await Task.sleep(for: .milliseconds(380))
        withAnimation(.easeOut(duration: 0.35)) { revealed = true }
        withAnimation(.easeOut(duration: 1.1).delay(0.05)) { burst = true }
    }

    private func next() {
        withAnimation(.smooth) { app.dismissFirstCard() }
    }
}

/// The card turning over: the back until it stands edgewise, then the front.
/// Animatable, so the side is chosen on every frame of the turn, not only at its end.
private struct FlippingCard: View, Animatable {
    let card: Card
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        ZStack {
            if angle < 90 {
                StainedGlassWindow(card: nil, locked: true)
            } else {
                // Turned once more, so it reads the right way round
                StainedGlassWindow(card: card)
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}
