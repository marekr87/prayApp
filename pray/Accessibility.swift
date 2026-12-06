import SwiftUI
import UIKit

// MARK: - Settings

/// Accessibility settings of the app – on top of the system ones (Larger Text, VoiceOver,
/// Reduce Motion, Increase Contrast), which the app follows by itself.
enum AccessibilityKeys {
    /// The size of the prayer texts, relative to the system text size (1 = as the system)
    static let textScale = "a11y.textScale"
    /// A plain, high-contrast background without the moving colors and the glass
    static let readingMode = "a11y.readingMode"
    /// Bold prayer texts
    static let boldText = "a11y.boldText"
    /// A tap on the prayer text goes to the next step
    static let tapToAdvance = "a11y.tapToAdvance"
    /// The speed of reading aloud, relative to the calm default
    static let speechRate = "a11y.speechRate"
    /// Reading aloud starts as soon as a prayer opens
    static let autoRead = "a11y.autoRead"
    /// The home screen with the prayers only – no statistics or achievements
    static let simpleHome = "a11y.simpleHome"

    static let all = [textScale, readingMode, boldText, tapToAdvance, speechRate, autoRead, simpleHome]

    static let textScaleRange: ClosedRange<Double> = 0.85...2.5
    static let speechRateRange: ClosedRange<Double> = 0.5...1.5
}

// MARK: - Prayer text

/// The font of a prayer text: the system text style (so Larger Text works) times the size chosen
/// in the app, and bold when chosen. The app font design still applies.
struct PrayerFont: ViewModifier {
    let style: UIFont.TextStyle
    var weight: Font.Weight = .regular
    @AppStorage(AccessibilityKeys.textScale) private var scale = 1.0
    @AppStorage(AccessibilityKeys.boldText) private var bold = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.legibilityWeight) private var legibilityWeight

    func body(content: Content) -> some View {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let size = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize * scale
        let isBold = bold || legibilityWeight == .bold
        content.font(.system(size: size, weight: isBold ? Self.bolder(weight) : weight))
    }

    /// Regular becomes semibold, semibold becomes bold …
    static func bolder(_ weight: Font.Weight) -> Font.Weight {
        switch weight {
        case .regular, .light, .thin, .ultraLight: .semibold
        case .medium, .semibold: .bold
        default: .heavy
        }
    }
}

extension View {
    func prayerFont(_ style: UIFont.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(PrayerFont(style: style, weight: weight))
    }
}

// MARK: - Reading mode

/// Behind a prayer: the moving colors, or in the reading mode a plain background
struct PrayerBackground: View {
    let tint: Color
    @AppStorage(AccessibilityKeys.readingMode) private var readingMode = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        // Increase Contrast in the system settings works like the reading mode
        if readingMode || contrast == .increased {
            Color(.systemBackground).ignoresSafeArea()
        } else {
            AuroraBackground(tint: tint)
        }
    }
}

/// A card of a prayer: glass, or in the reading mode a plain card with a clear edge
struct PrayerCardBackground: ViewModifier {
    let cornerRadius: CGFloat
    @AppStorage(AccessibilityKeys.readingMode) private var readingMode = false
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if readingMode || contrast == .increased {
            content
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.primary.opacity(0.25), lineWidth: 1))
        } else {
            content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
