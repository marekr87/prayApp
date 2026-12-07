import SwiftUI

extension EnvironmentValues {
    /// Pauses the background motion, e.g. when it is covered or during a screen transition
    @Entry var auroraPaused = false
}

/// A slowly moving mesh gradient background — shows off the Liquid Glass effect well.
/// Dark: the tint mixed towards black; light: the same tint mixed towards white.
struct AuroraBackground: View {
    let tint: Color
    @Environment(\.auroraPaused) private var paused
    @Environment(\.colorScheme) private var colorScheme
    /// With Reduce Motion the colors stay still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused || reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let dx = Float(0.10 * sin(t * 0.35))
            let dy = Float(0.10 * cos(t * 0.28))

            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    SIMD2(0, 0), SIMD2(0.5 + dx, 0), SIMD2(1, 0),
                    SIMD2(0, 0.5 - dy), SIMD2(0.5 + dy, 0.5 + dx), SIMD2(1, 0.5 + dy),
                    SIMD2(0, 1), SIMD2(0.5 - dx, 1), SIMD2(1, 1),
                ],
                colors: colors
            )
        }
        .animation(.easeInOut(duration: 1.2), value: tint)
        .animation(.easeInOut(duration: 0.6), value: colorScheme)
        .ignoresSafeArea()
    }

    private var colors: [Color] {
        if colorScheme == .dark {
            let deep = tint.mix(with: .black, by: 0.85)
            return [
                deep, tint.mix(with: .black, by: 0.55), deep,
                tint.mix(with: .black, by: 0.40), tint.mix(with: .white, by: 0.05), tint.mix(with: .black, by: 0.50),
                deep, tint.mix(with: .black, by: 0.60), deep,
            ]
        }
        // Light palette: soft pastel shades of the same tint, so dark text stays readable
        let pale = tint.mix(with: .white, by: 0.92)
        return [
            pale, tint.mix(with: .white, by: 0.72), pale,
            tint.mix(with: .white, by: 0.62), tint.mix(with: .white, by: 0.45), tint.mix(with: .white, by: 0.68),
            pale, tint.mix(with: .white, by: 0.75), pale,
        ]
    }
}
