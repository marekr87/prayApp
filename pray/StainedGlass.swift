import SwiftUI

// MARK: - A stained-glass window

/// The picture of a card, drawn like a church window: a pointed arch of glass panes joined by lead,
/// a scene in the lower part (sea, mountains, a city…), a golden halo with the main emblem and a
/// round medallion with the second motif. The panes are laid out from the card's id, so every
/// window is a little different – and always the same for the same card.
struct StainedGlassWindow: View {
    let card: Card?
    var locked = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let side = min(size.width, size.height)
            let palette = ScenePalette(scene: locked ? "locked" : card?.picture.scene ?? "sky",
                                       tint: locked ? .gray : card?.tint ?? .purple)
            ZStack {
                Canvas { context, canvasSize in
                    var random = SeededGenerator(seed: Self.seed(card?.id ?? "locked"))
                    drawPanes(in: &context, size: canvasSize, palette: palette, random: &random)
                    if !locked {
                        drawScene(in: &context, size: canvasSize, palette: palette, random: &random)
                    }
                    drawHalo(in: &context, size: canvasSize)
                }
                // The emblems
                Image(systemName: locked ? "questionmark" : card?.picture.main ?? "sparkles")
                    .font(.system(size: side * 0.27, weight: .semibold))
                    .foregroundStyle(.white.opacity(locked ? 0.6 : 1))
                    .shadow(color: .black.opacity(0.45), radius: side * 0.015)
                    .position(x: size.width / 2, y: size.height * 0.40)
                if !locked, let second = card?.picture.second {
                    ZStack {
                        Circle().fill(palette.accent.gradient)
                        Circle().strokeBorder(Self.lead, lineWidth: max(side * 0.02, 1.2))
                        Image(systemName: second)
                            .font(.system(size: side * 0.10, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.4), radius: 1)
                    }
                    .frame(width: side * 0.22, height: side * 0.22)
                    .position(x: size.width / 2, y: size.height * 0.80)
                }
            }
            .clipShape(GothicArch())
            .overlay(GothicArch().stroke(Self.lead, lineWidth: max(side * 0.035, 2)))
            .background(GothicArch().fill(Self.lead))
        }
        .accessibilityHidden(true)
    }

    static let lead = Color(red: 0.16, green: 0.13, blue: 0.11)

    /// FNV-1a of the id – stable from launch to launch, unlike `hashValue`
    static func seed(_ id: String) -> UInt64 {
        id.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }

    // MARK: Glass

    /// Irregular panes: a grid whose corners are nudged a little, each pane a shade of the sky or the ground
    private func drawPanes(in context: inout GraphicsContext, size: CGSize, palette: ScenePalette,
                           random: inout SeededGenerator) {
        let columns = 5, rows = 7
        let cellW = size.width / CGFloat(columns), cellH = size.height / CGFloat(rows)
        var points = [[CGPoint]](repeating: [], count: rows + 1)
        for row in 0...rows {
            for column in 0...columns {
                let edge = row == 0 || row == rows || column == 0 || column == columns
                let jitterX = edge ? 0 : (random.unit() - 0.5) * cellW * 0.6
                let jitterY = edge ? 0 : (random.unit() - 0.5) * cellH * 0.6
                points[row].append(CGPoint(x: CGFloat(column) * cellW + jitterX, y: CGFloat(row) * cellH + jitterY))
            }
        }
        let leadWidth = max(min(size.width, size.height) * 0.012, 0.8)
        for row in 0..<rows {
            for column in 0..<columns {
                var pane = Path()
                pane.move(to: points[row][column])
                pane.addLine(to: points[row][column + 1])
                pane.addLine(to: points[row + 1][column + 1])
                pane.addLine(to: points[row + 1][column])
                pane.closeSubpath()
                let depth = Double(row) / Double(rows - 1)
                var color = palette.sky.mix(with: palette.ground, by: depth)
                // Now and then a pane of the card's own colour, and every pane a slightly different shade
                if random.unit() < 0.18 { color = color.mix(with: palette.accent, by: 0.55) }
                color = color.mix(with: random.unit() < 0.5 ? .white : .black, by: random.unit() * 0.18)
                context.fill(pane, with: .color(color))
                context.stroke(pane, with: .color(Self.lead), lineWidth: leadWidth)
            }
        }
    }

    // MARK: Scenes

    private func drawScene(in context: inout GraphicsContext, size: CGSize, palette: ScenePalette,
                           random: inout SeededGenerator) {
        let w = size.width, h = size.height
        let leadWidth = max(min(w, h) * 0.014, 0.9)
        func pane(_ path: Path, _ color: Color) {
            context.fill(path, with: .color(color))
            context.stroke(path, with: .color(Self.lead), lineWidth: leadWidth)
        }
        switch card?.picture.scene {
        case "sea":
            for band in 0..<3 {
                let top = h * (0.66 + CGFloat(band) * 0.1)
                var wave = Path()
                wave.move(to: CGPoint(x: 0, y: top))
                for step in 0...8 {
                    let x = w * CGFloat(step) / 8
                    wave.addLine(to: CGPoint(x: x, y: top + sin(CGFloat(step) * .pi / 2 + CGFloat(band)) * h * 0.025))
                }
                wave.addLine(to: CGPoint(x: w, y: h))
                wave.addLine(to: CGPoint(x: 0, y: h))
                wave.closeSubpath()
                pane(wave, palette.ground.mix(with: .white, by: 0.25 - Double(band) * 0.1))
            }
        case "mountain":
            let peaks: [(CGFloat, CGFloat, CGFloat)] = [(0.25, 0.52, 0.55), (0.7, 0.46, 0.6), (0.5, 0.6, 0.5)]
            for (index, peak) in peaks.enumerated() {
                var mountain = Path()
                mountain.move(to: CGPoint(x: w * (peak.0 - peak.2 / 1.2), y: h))
                mountain.addLine(to: CGPoint(x: w * peak.0, y: h * peak.1))
                mountain.addLine(to: CGPoint(x: w * (peak.0 + peak.2 / 1.2), y: h))
                mountain.closeSubpath()
                pane(mountain, palette.ground.mix(with: .white, by: 0.12 * Double(index)))
            }
        case "desert":
            pane(Path(ellipseIn: CGRect(x: w * 0.66, y: h * 0.12, width: w * 0.2, height: w * 0.2)), Color(red: 1, green: 0.8, blue: 0.35))
            for dune in 0..<2 {
                var path = Path()
                let top = h * (0.7 + CGFloat(dune) * 0.12)
                path.move(to: CGPoint(x: 0, y: top + h * 0.05))
                path.addQuadCurve(to: CGPoint(x: w, y: top), control: CGPoint(x: w * (dune == 0 ? 0.3 : 0.7), y: top - h * 0.1))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.closeSubpath()
                pane(path, palette.ground.mix(with: .white, by: dune == 0 ? 0.25 : 0.05))
            }
        case "night":
            for _ in 0..<9 {
                let x = w * (0.1 + random.unit() * 0.8), y = h * (0.12 + random.unit() * 0.5)
                let r = min(w, h) * (0.012 + random.unit() * 0.012)
                pane(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), Color(red: 1, green: 0.95, blue: 0.7))
            }
            var hills = Path()
            hills.move(to: CGPoint(x: 0, y: h * 0.86))
            hills.addQuadCurve(to: CGPoint(x: w, y: h * 0.82), control: CGPoint(x: w * 0.5, y: h * 0.74))
            hills.addLine(to: CGPoint(x: w, y: h))
            hills.addLine(to: CGPoint(x: 0, y: h))
            hills.closeSubpath()
            pane(hills, palette.ground)
        case "fire":
            for index in 0..<5 {
                let x = w * (0.1 + CGFloat(index) * 0.2), height = h * (0.22 + random.unit() * 0.14)
                var flame = Path()
                flame.move(to: CGPoint(x: x - w * 0.11, y: h))
                flame.addQuadCurve(to: CGPoint(x: x, y: h - height), control: CGPoint(x: x - w * 0.12, y: h - height * 0.5))
                flame.addQuadCurve(to: CGPoint(x: x + w * 0.11, y: h), control: CGPoint(x: x + w * 0.12, y: h - height * 0.5))
                flame.closeSubpath()
                pane(flame, index.isMultiple(of: 2) ? Color(red: 0.95, green: 0.45, blue: 0.15) : Color(red: 1, green: 0.75, blue: 0.2))
            }
        case "garden":
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: h * 0.78))
            hill.addQuadCurve(to: CGPoint(x: w, y: h * 0.74), control: CGPoint(x: w * 0.45, y: h * 0.64))
            hill.addLine(to: CGPoint(x: w, y: h))
            hill.addLine(to: CGPoint(x: 0, y: h))
            hill.closeSubpath()
            pane(hill, palette.ground)
            for _ in 0..<6 {
                let x = w * (0.08 + random.unit() * 0.84), y = h * (0.8 + random.unit() * 0.14)
                let r = min(w, h) * 0.03
                let colors = [Color(red: 0.9, green: 0.3, blue: 0.4), Color(red: 1, green: 0.85, blue: 0.3), .white]
                pane(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), colors[Int(random.next() % 3)])
            }
        case "city":
            // A skyline: towers with pointed roofs, domes and houses, each with a lit window
            var x: CGFloat = -w * 0.03
            var kind = Int(random.next() % 3)
            while x < w {
                let width = w * (0.16 + random.unit() * 0.08)
                let top = h * (0.64 + random.unit() * 0.12)
                var building = Path()
                building.move(to: CGPoint(x: x, y: h))
                building.addLine(to: CGPoint(x: x, y: top))
                switch kind % 3 {
                case 0: // a tower with a pointed roof
                    building.addLine(to: CGPoint(x: x + width / 2, y: top - h * 0.12))
                    building.addLine(to: CGPoint(x: x + width, y: top))
                case 1: // a dome
                    building.addQuadCurve(to: CGPoint(x: x + width, y: top), control: CGPoint(x: x + width / 2, y: top - h * 0.11))
                default: // a house with a gable
                    building.addLine(to: CGPoint(x: x + width / 2, y: top - h * 0.05))
                    building.addLine(to: CGPoint(x: x + width, y: top))
                }
                building.addLine(to: CGPoint(x: x + width, y: h))
                building.closeSubpath()
                pane(building, palette.ground.mix(with: .white, by: 0.08 + random.unit() * 0.25))
                // An arched window
                let windowW = width * 0.3, windowH = h * 0.06
                var window = Path()
                let wx = x + (width - windowW) / 2, wy = top + h * 0.05
                window.move(to: CGPoint(x: wx, y: wy + windowH))
                window.addLine(to: CGPoint(x: wx, y: wy + windowW / 2))
                window.addQuadCurve(to: CGPoint(x: wx + windowW, y: wy + windowW / 2), control: CGPoint(x: wx + windowW / 2, y: wy - windowW / 3))
                window.addLine(to: CGPoint(x: wx + windowW, y: wy + windowH))
                window.closeSubpath()
                pane(window, Color(red: 1, green: 0.85, blue: 0.45))
                x += width
                kind += 1 + Int(random.next() % 2)
            }
        default:
            // The open sky: rays from the top and two clouds
            for ray in 0..<5 {
                // Downwards from the top of the arch, fanning out
                let angle = CGFloat.pi / 2 + (CGFloat(ray) - 2) * 0.32
                var beam = Path()
                beam.move(to: CGPoint(x: w / 2, y: 0))
                beam.addLine(to: CGPoint(x: w / 2 + cos(angle - 0.06) * h * 1.2, y: sin(angle - 0.06) * h * 1.2))
                beam.addLine(to: CGPoint(x: w / 2 + cos(angle + 0.06) * h * 1.2, y: sin(angle + 0.06) * h * 1.2))
                beam.closeSubpath()
                context.fill(beam, with: .color(.white.opacity(0.12)))
            }
            for cloud in 0..<2 {
                let cx = w * (cloud == 0 ? 0.25 : 0.72), cy = h * (cloud == 0 ? 0.74 : 0.86)
                let rect = CGRect(x: cx - w * 0.2, y: cy - h * 0.05, width: w * 0.4, height: h * 0.1)
                pane(Path(roundedRect: rect, cornerRadius: h * 0.05), .white.opacity(0.85))
            }
        }
    }

    /// The golden halo behind the main emblem
    private func drawHalo(in context: inout GraphicsContext, size: CGSize) {
        let side = min(size.width, size.height)
        let center = CGPoint(x: size.width / 2, y: size.height * 0.40)
        let radius = side * 0.3
        let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        let gold = Color(red: 1, green: 0.85, blue: 0.45)
        context.fill(circle, with: .radialGradient(Gradient(colors: [gold.opacity(locked ? 0.15 : 0.6), gold.opacity(0.08)]),
                                                   center: center, startRadius: 0, endRadius: radius))
        context.stroke(circle, with: .color(gold.opacity(locked ? 0.3 : 0.95)), lineWidth: max(side * 0.025, 1.5))
    }
}

// MARK: - The shape and the colours

/// A church window: straight sides and a pointed arch on top
struct GothicArch: Shape {
    func path(in rect: CGRect) -> Path {
        let shoulder = rect.minY + rect.width * 0.55
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: shoulder))
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY + rect.width * 0.12))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: shoulder), control: CGPoint(x: rect.maxX, y: rect.minY + rect.width * 0.12))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The colours of the sky and the ground for each scene, warmed by the card's own colour
private struct ScenePalette {
    let sky: Color
    let ground: Color
    let accent: Color

    init(scene: String, tint: Color) {
        let (sky, ground): (Color, Color) = switch scene {
        case "sea": (Color(red: 0.55, green: 0.75, blue: 0.9), Color(red: 0.12, green: 0.32, blue: 0.55))
        case "fire": (Color(red: 0.98, green: 0.72, blue: 0.4), Color(red: 0.6, green: 0.1, blue: 0.08))
        case "night": (Color(red: 0.08, green: 0.13, blue: 0.32), Color(red: 0.12, green: 0.18, blue: 0.36))
        case "desert": (Color(red: 0.98, green: 0.82, blue: 0.6), Color(red: 0.72, green: 0.5, blue: 0.25))
        case "mountain": (Color(red: 0.65, green: 0.8, blue: 0.92), Color(red: 0.36, green: 0.42, blue: 0.32))
        case "garden": (Color(red: 0.72, green: 0.86, blue: 0.68), Color(red: 0.2, green: 0.45, blue: 0.15))
        case "city": (Color(red: 0.82, green: 0.88, blue: 0.95), Color(red: 0.55, green: 0.45, blue: 0.36))
        case "locked": (Color(white: 0.62), Color(white: 0.38))
        default: (Color(red: 0.64, green: 0.76, blue: 0.96), Color(red: 0.42, green: 0.6, blue: 0.9))
        }
        self.sky = sky.mix(with: tint, by: 0.35)
        self.ground = ground.mix(with: tint, by: 0.2)
        self.accent = tint
    }
}

extension SeededGenerator {
    /// A number in 0..<1
    mutating func unit() -> CGFloat { CGFloat(next() % 10_000) / 10_000 }
}
