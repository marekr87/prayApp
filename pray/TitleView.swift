import SwiftUI

/// The “Pray” title screen – swiping in any direction reveals the home screen.
struct TitleView: View {
    @Environment(Localizer.self) private var loc
    @Environment(\.colorScheme) private var colorScheme

    /// Called after the swipe; the parameter is the swipe direction
    var onContinue: (CGSize) -> Void

    @State private var drag: CGSize = .zero
    @State private var appeared = false
    @State private var pulse = false

    private let tint = Color(red: 0.45, green: 0.38, blue: 0.92)

    /// 0…1 – how far the finger has moved
    private var progress: CGFloat {
        min(hypot(drag.width, drag.height) / 220, 1)
    }

    var body: some View {
        ZStack {
            AuroraBackground(tint: tint)
                // While swiping and sliding away the background stays still – less work every frame
                .environment(\.auroraPaused, drag != .zero)

            VStack(spacing: 0) {
                Spacer()

                // Latin cross: the vertical beam is longer, the horizontal one shorter
                LatinCross()
                    .fill(LinearGradient(colors: colorScheme.crossColors(tint: tint),
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 80, height: 140)
                    .shadow(color: tint.opacity(0.9), radius: 22)
                    .shadow(color: colorScheme.crossHighlight, radius: 6)
                    // Cross with its glow drawn once into a single layer (padding so the shadow is not clipped);
                    // moving and scaling only transforms the finished image
                    .padding(50)
                    .drawingGroup()
                    .padding(-50)
                    // Paused while swiping, so the title slides away smoothly
                    // A wider glow than in the menu: the big cross already has a strong steady glow,
                    // so the beat needs more reach to stand out
                    .heartbeatGlow(color: tint, radius: 42, isActive: drag == .zero)
                    .scaleEffect(appeared ? 1 : 0.7)
                    .opacity(appeared ? 1 : 0)
                    .accessibilityHidden(true)

                Text("Pray")
                    // A plain, sans-serif system typeface
                    .font(.system(size: 56, weight: .medium))
                    .tracking(4)
                    // Letter spacing also adds space after the last letter –
                    // the same spacing on the left keeps the text exactly centered
                    .padding(.leading, 4)
                    // Same color and glow as the cross in the current appearance
                    .foregroundStyle(LinearGradient(colors: colorScheme.crossColors(tint: tint),
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: tint.opacity(0.9), radius: 22)
                    .shadow(color: colorScheme.crossHighlight, radius: 6)
                    // Drawn once into a single layer, like the cross (padding so the glow is not clipped)
                    .padding(50)
                    .drawingGroup()
                    .padding(-50)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 36)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .accessibilityAddTraits(.isHeader)

                Spacer()

                hint
                    .padding(.bottom, 48)
            }
            // The content follows the finger, shrinks slightly and fades
            // (no blur – on the phone it is the most expensive effect per frame)
            .offset(x: drag.width * 0.35, y: drag.height * 0.35)
            .scaleEffect(1 - progress * 0.08)
            .opacity(1 - progress * 0.6)
        }
        .foregroundStyle(.primary)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { drag = $0.translation }
                .onEnded { value in
                    let distance = hypot(value.translation.width, value.translation.height)
                    let predicted = hypot(value.predictedEndTranslation.width, value.predictedEndTranslation.height)
                    if distance > 90 || predicted > 260 {
                        onContinue(value.translation)
                    } else {
                        withAnimation(.spring(duration: 0.4)) { drag = .zero }
                    }
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: Text(loc.string("ui_swipe_hint"))) { onContinue(.zero) }
        .accessibilityIdentifier("title")
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onAppear {
            withAnimation(.spring(duration: 1.0, bounce: 0.3).delay(0.1)) { appeared = true }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true).delay(1.0)) { pulse = true }
        }
    }

    private var hint: some View {
        HStack(spacing: 10) {
            Image(systemName: "chevron.left")
                .offset(x: pulse ? -4 : 0)
            Text(loc.string("ui_swipe_hint"))
                .font(.subheadline.weight(.medium))
            Image(systemName: "chevron.right")
                .offset(x: pulse ? 4 : 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .opacity(appeared ? 1 : 0)
    }
}

// MARK: - Cross

/// Latin cross: the horizontal beam at about 30% of the height, shorter than the vertical one.
struct LatinCross: Shape {
    /// Beam thickness relative to the cross width
    var thickness: CGFloat = 0.2

    func path(in rect: CGRect) -> Path {
        let t = rect.width * thickness
        let corner = CGSize(width: t * 0.2, height: t * 0.2)
        let crossbarY = rect.minY + rect.height * 0.3

        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.midX - t / 2, y: rect.minY, width: t, height: rect.height),
            cornerSize: corner
        )
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: crossbarY - t / 2, width: rect.width, height: t),
            cornerSize: corner
        )
        return path
    }
}
