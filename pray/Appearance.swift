import SwiftUI
import UIKit

// MARK: - App appearance

/// Light, dark or following the system setting.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appearance"

    var id: String { rawValue }

    /// Color scheme to force; nil follows the system
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    /// Window style; .unspecified hands the choice back to the system (e.g. dark in the evening)
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// Applies the appearance to every window of the app. Setting it on the windows (instead of
    /// preferredColorScheme on one view) also updates sheets that are already open, such as settings.
    @MainActor
    func apply() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
    }

    var titleKey: String { "ui_appearance_\(rawValue)" }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}

// MARK: - App icon

/// The Home Screen icon, chosen by the user in settings: the purple one (the main icon) or an
/// alternate light, sand or gray one. Apple allows changing the icon only at the user's request,
/// so it does not follow the theme on its own.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case purple, light, sand, gray

    var id: String { rawValue }

    /// Alternate icon set in the asset catalog; nil is the main icon
    var iconName: String? {
        switch self {
        case .purple: nil
        case .light: "AppIconLight"
        case .sand: "AppIconSand"
        case .gray: "AppIconGray"
        }
    }

    /// Small picture of the icon for the choice in settings
    var previewName: String { "IconPreview\(rawValue.capitalized)" }

    var titleKey: String { "ui_icon_\(rawValue)" }

    /// The icon shown now – read from the system, so it is right even if a change failed
    @MainActor
    static var current: AppIconChoice {
        let name = UIApplication.shared.alternateIconName
        return allCases.first { $0.iconName == name } ?? .purple
    }

    /// Sets the icon; iOS confirms the change with an alert. `done` is called afterwards – the
    /// reported error is not reliable (e.g. leaving the app during the alert), so read `current` then.
    @MainActor
    func apply(done: @escaping @MainActor () -> Void = {}) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.alternateIconName != iconName else { return done() }
        app.setAlternateIconName(iconName) { _ in
            Task { @MainActor in done() }
        }
    }
}

// MARK: - Color palette

/// Colors of the app, independent of light/dark: full color, shades of gray or shades of sand
/// (browns and creams). An unknown stored value (e.g. a removed palette) falls back to full color.
enum AppPalette: String, CaseIterable, Identifiable {
    case color, grayscale, sand

    static let storageKey = "palette"

    var id: String { rawValue }

    var titleKey: String { "ui_palette_\(rawValue)" }

    var symbol: String {
        switch self {
        case .color: "paintpalette"
        case .grayscale: "camera.filters"
        case .sand: "cup.and.saucer"
        }
    }

    /// The grayscale and sand palettes remove the original colors from the interface
    var removesColor: Bool { self != .color }

    // The sand palette maps the gray interface onto a brown-to-sand scale (a duotone):
    // black becomes the shadow color, white the highlight, everything between a shade of brown.
    // It takes two steps that work on every layer, including system controls:
    //   1. a "screen" blend with shadow ÷ highlight lifts black to that color,
    //   2. multiplying by the highlight turns white into sand.

    private struct Duotone {
        let shadow: (r: Double, g: Double, b: Double)
        let highlight: (r: Double, g: Double, b: Double)
    }

    private func duotone(for scheme: ColorScheme) -> Duotone? {
        guard self == .sand else { return nil }
        return scheme == .dark
            // Chocolate background, sand-colored text
            ? Duotone(shadow: (0.13, 0.085, 0.05), highlight: (1.0, 0.975, 0.92))
            // Warm sand background, brown text
            : Duotone(shadow: (0.26, 0.16, 0.08), highlight: (1.0, 0.94, 0.82))
    }

    /// In dark sand the gray interface is first brightened a little and then given more contrast:
    /// secondary text gets lighter, while the darkest shades (the background and grouped list rows)
    /// stay apart instead of merging into one
    func brightness(for scheme: ColorScheme) -> Double {
        self == .sand && scheme == .dark ? 0.1 : 0
    }

    func contrast(for scheme: ColorScheme) -> Double {
        self == .sand && scheme == .dark ? 1.3 : 1
    }

    /// The color white turns into
    func highlight(for scheme: ColorScheme) -> Color {
        guard let tone = duotone(for: scheme) else { return .white }
        return Color(red: tone.highlight.r, green: tone.highlight.g, blue: tone.highlight.b)
    }

    /// Screen-blend color that lifts black before the multiply (nil – nothing to lift)
    func shadowLift(for scheme: ColorScheme) -> Color? {
        guard let tone = duotone(for: scheme) else { return nil }
        return Color(red: tone.shadow.r / tone.highlight.r,
                     green: tone.shadow.g / tone.highlight.g,
                     blue: tone.shadow.b / tone.highlight.b)
    }
}

// MARK: - Font

/// Typeface of the whole app – variants of the system font, so every language
/// (including Croatian and Turkish letters) and Dynamic Type keep working.
/// An unknown stored value falls back to the system font.
enum AppFont: String, CaseIterable, Identifiable {
    case system, serif, rounded, condensed, expanded, monospaced

    static let storageKey = "font"

    var id: String { rawValue }

    var titleKey: String { "ui_font_\(rawValue)" }

    /// nil keeps the standard design
    var design: Font.Design? {
        switch self {
        case .serif: .serif
        case .rounded: .rounded
        case .monospaced: .monospaced
        case .system, .condensed, .expanded: nil
        }
    }

    var width: Font.Width? {
        switch self {
        case .condensed: .condensed
        case .expanded: .expanded
        default: nil
        }
    }
}

extension View {
    /// Text inside uses the given font – fonts in the app don't name a design, so this reaches all of them
    func appFont(_ font: AppFont) -> some View {
        fontDesign(font.design).fontWidth(font.width)
    }
}

// MARK: - App style (palette and font)

/// Applies the chosen font and the grayscale or sand palette to a view tree.
/// Sheets are presented separately, so their root views apply it too.
/// Each modifier reads the stored choice itself – a value passed down from the root
/// does not always reach a sheet that is already open, e.g. settings.
struct AppStyle: ViewModifier {
    /// Settings show the app icons in their real colors, so the palette is not laid over them
    var filtersPalette = true
    @AppStorage(AppPalette.storageKey) private var palette: AppPalette = .color
    @AppStorage(AppFont.storageKey) private var font: AppFont = .system
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .appFont(font)
            .toggleStyle(VisibleSwitchStyle())
            .paletteFilter(filtersPalette ? palette : .color, colorScheme: colorScheme)
    }
}

/// A switch whose "on" state can be seen: the app's tint is the text color (white in the dark),
/// which would hide the knob of a switch that is on
struct VisibleSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(.green)
    }
}

extension View {
    /// Modifiers with parameters (not if/else around the content) keep the view identity,
    /// so switching the palette does not reset the screens below
    func paletteFilter(_ palette: AppPalette, colorScheme: ColorScheme) -> some View {
        grayscale(palette.removesColor ? 1 : 0)
            .brightness(palette.brightness(for: colorScheme))
            .contrast(palette.contrast(for: colorScheme))
            .overlay {
                if let lift = palette.shadowLift(for: colorScheme) {
                    lift
                        .blendMode(.screen)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .colorMultiply(palette.highlight(for: colorScheme))
    }
}

extension View {
    func appStyle(filtersPalette: Bool = true) -> some View { modifier(AppStyle(filtersPalette: filtersPalette)) }
}

// MARK: - Adaptive cross colors

extension ColorScheme {
    /// Fill of the Latin cross: white on the dark background, a deep shade of the tint on the light one
    func crossColors(tint: Color) -> [Color] {
        self == .dark
            ? [.white, .white.opacity(0.82)]
            : [tint.mix(with: .black, by: 0.25), tint.mix(with: .black, by: 0.45)]
    }

    /// Soft highlight around the cross (only visible on the dark background)
    var crossHighlight: Color {
        self == .dark ? .white.opacity(0.35) : .clear
    }
}

// MARK: Heartbeat glow

/// Every few seconds lights up a glow behind the view, like a heartbeat:
/// a double pulse ("lub-dub") followed by a rest. The glow is a blurred silhouette
/// of the view: a wide halo in `color` and a tighter, brighter core that makes the view
/// itself seem to light up. It follows the current appearance, and the palette filter
/// at the root turns it gray or sand like everything else.
struct HeartbeatGlow: ViewModifier {
    let color: Color
    let radius: CGFloat
    var isActive = true
    /// A fixed intensity (0…1) instead of the animation – for previews
    var frozenBeat: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.background {
            if let frozenBeat {
                glow(content)
                    .opacity(frozenBeat)
                    .scaleEffect(1 + 0.08 * frozenBeat)
            } else if isActive && !reduceMotion {
                glow(content)
                    .keyframeAnimator(initialValue: 0.0, repeating: true) { glow, beat in
                        glow
                            .opacity(beat)
                            .scaleEffect(1 + 0.08 * beat)
                    } keyframes: { _ in
                        CubicKeyframe(1, duration: 0.14)    // lub
                        CubicKeyframe(0.35, duration: 0.18)
                        CubicKeyframe(0.8, duration: 0.14)  // dub
                        CubicKeyframe(0, duration: 0.7)
                        LinearKeyframe(0, duration: 2.8)    // rest
                    }
                    .transition(.opacity)
            }
        }
    }

    /// The glow is drawn once; the animation only changes its opacity and scale
    /// (padding so the blur is not clipped)
    private func glow(_ content: Content) -> some View {
        // On the dark background the core is almost white; on the light one it is the full tint,
        // brighter than the deep cross, so the cross seems lit from behind rather than shadowed
        let core = colorScheme == .dark ? color.mix(with: .white, by: 0.65) : color.mix(with: .white, by: 0.15)
        return ZStack {
            Rectangle()
                .fill(color)
                .mask(content)
                .blur(radius: radius)
            Rectangle()
                .fill(core)
                .mask(content)
                .blur(radius: radius * 0.35)
        }
        .padding(radius * 3)
        .drawingGroup()
        .padding(-radius * 3)
    }
}

extension View {
    func heartbeatGlow(color: Color, radius: CGFloat, isActive: Bool = true, frozenBeat: Double? = nil) -> some View {
        modifier(HeartbeatGlow(color: color, radius: radius, isActive: isActive, frozenBeat: frozenBeat))
    }
}
