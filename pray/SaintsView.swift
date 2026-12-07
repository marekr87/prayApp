import SwiftUI

// MARK: - The picture of a saint

/// A card drawn like a stained-glass window: the saint's color, rays of light, a golden halo
/// and the attribute of the saint in the middle (keys of Peter, lily of Joseph…)
struct SaintArt: View {
    let saint: Saint?
    var locked = false

    /// The attributes used in saints.json and their symbols
    static func symbol(_ key: String) -> String {
        switch key {
        case "book": "book.closed.fill"
        case "boat": "sailboat.fill"
        case "flame": "flame.fill"
        case "arrow": "arrow.up.right"
        case "bird": "bird.fill"
        case "lamb", "heart": "heart.fill"
        case "quill": "pencil.and.scribble"
        case "sword", "shield": "shield.lefthalf.filled"
        case "scroll": "scroll.fill"
        case "children": "figure.2.and.child.holdinghands"
        case "light": "lightbulb.fill"
        case "key": "key.fill"
        case "cross": "cross.fill"
        case "crown": "crown.fill"
        case "star": "star.fill"
        case "fish": "fish.fill"
        case "globe": "globe.europe.africa.fill"
        case "music": "music.note"
        case "hands": "hands.and.sparkles.fill"
        case "church": "building.columns.fill"
        case "eye": "eye.fill"
        case "sun": "sun.max.fill"
        case "drop": "drop.fill"
        case "bell": "bell.fill"
        case "basket": "basket.fill"
        case "mountain": "mountain.2.fill"
        case "tree": "tree.fill"
        case "flower", "lily", "rose": "camera.macro"
        case "medical": "cross.case.fill"
        case "rays": "rays"
        case "paw": "pawprint.fill"
        case "rosary": "circle.hexagongrid.fill"
        case "wings": "bird.fill"
        default: "sparkles"
        }
    }

    var body: some View {
        let tint = locked ? Color.gray : (saint?.tint ?? .purple)
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(colors: [tint.mix(with: .white, by: 0.25), tint.mix(with: .black, by: 0.45)],
                               startPoint: .top, endPoint: .bottom)
                // Rays of light from behind the halo, like a stained-glass window
                ForEach(0..<12, id: \.self) { ray in
                    Rectangle()
                        .fill(Color.white.opacity(ray.isMultiple(of: 2) ? 0.10 : 0.05))
                        .frame(width: side * 0.06, height: side * 1.4)
                        .rotationEffect(.degrees(Double(ray) * 15))
                }
                // The halo
                Circle()
                    .fill(RadialGradient(colors: [Color(red: 1, green: 0.88, blue: 0.5).opacity(locked ? 0.15 : 0.55), .clear],
                                         center: .center, startRadius: 0, endRadius: side * 0.42))
                Circle()
                    .strokeBorder(Color(red: 1, green: 0.85, blue: 0.45).opacity(locked ? 0.25 : 0.9), lineWidth: max(side * 0.025, 1.5))
                    .frame(width: side * 0.62, height: side * 0.62)
                Image(systemName: locked ? "questionmark" : Self.symbol(saint?.symbol ?? ""))
                    .font(.system(size: side * 0.28, weight: .semibold))
                    .foregroundStyle(.white.opacity(locked ? 0.6 : 1))
                    .shadow(color: .black.opacity(0.25), radius: side * 0.03)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The album

/// All the saints: the collected ones in color, the others as question marks
struct SaintsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        let collected = app.saintUnlocks.count
        ZStack {
            AuroraBackground(tint: Color(red: 0.85, green: 0.65, blue: 0.25))
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text("\(loc.string("ui_unlocked")): \(collected) / \(Saints.all.count)")
                            .font(.headline)
                        ProgressView(value: Double(collected), total: Double(max(Saints.all.count, 1)))
                            .tint(Color(red: 0.95, green: 0.74, blue: 0.30))
                        Text(loc.string("ui_saints_hint"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(16)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(Saints.all) { saint in
                            if app.saintUnlocks[saint.id] != nil {
                                NavigationLink(value: Route.saint(saint.id)) { tile(saint, locked: false) }
                                    .buttonStyle(.plain)
                            } else {
                                tile(saint, locked: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string("ui_saints"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tile(_ saint: Saint, locked: Bool) -> some View {
        VStack(spacing: 6) {
            SaintArt(saint: saint, locked: locked)
                .aspectRatio(0.8, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
            Text(locked ? feastText(saint) : saint.name(in: loc.language))
                .font(.caption2.weight(locked ? .regular : .semibold))
                .foregroundStyle(locked ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(locked ? "\(loc.string("ui_saint_locked")) – \(feastText(saint))" : saint.name(in: loc.language))
    }

    /// A locked card shows only the day of the memorial
    private func feastText(_ saint: Saint) -> String {
        guard let date = saint.feastDate(in: 2001) else { return saint.feast }
        return loc.format(date, Date.FormatStyle().day().month(.wide))
    }
}

// MARK: - One saint

struct SaintDetailView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    let saint: Saint
    @State private var shareImage: Image?

    var body: some View {
        let language = loc.language
        ZStack {
            AuroraBackground(tint: saint.tint)
            ScrollView {
                VStack(spacing: 16) {
                    SaintArt(saint: saint)
                        .frame(width: 220, height: 275)
                        .clipShape(.rect(cornerRadius: 28))
                        .shadow(color: saint.tint.opacity(0.4), radius: 20)
                    VStack(spacing: 6) {
                        Text(saint.name(in: language))
                            .font(.system(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(saint.years)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        if let date = saint.feastDate(in: 2001) {
                            Label("\(loc.string("ui_saint_feast")): \(loc.format(date, Date.FormatStyle().day().month(.wide)))",
                                  systemImage: "calendar")
                        }
                        Label("\(loc.string("ui_saint_patron")): \(saint.patron(in: language))", systemImage: "hands.and.sparkles")
                        Text(saint.bio(in: language))
                            .font(.body)
                            .lineSpacing(4)
                        if let date = app.saintUnlocks[saint.id] {
                            Text("\(loc.string("ui_saint_collected")): \(loc.format(date, Date.FormatStyle().day().month(.wide).year()))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string("ui_saints"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let shareImage {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareImage, message: Text("\(saint.name(in: language)) – \(saint.bio(in: language))"),
                              preview: SharePreview(saint.name(in: language), image: shareImage)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(loc.string("ui_share"))
                }
            }
        }
        .task(id: language) {
            let card = ShareCard(symbol: SaintArt.symbol(saint.symbol), tint: saint.tint, title: saint.name(in: language),
                                 subtitle: "\(saint.years)\n\(loc.string("ui_saint_patron")): \(saint.patron(in: language))",
                                 caption: "Pray")
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            if let uiImage = renderer.uiImage { shareImage = Image(uiImage: uiImage) }
        }
    }
}

// MARK: - A new card

struct SaintToast: View {
    @Environment(Localizer.self) private var loc
    let saint: Saint

    var body: some View {
        HStack(spacing: 12) {
            SaintArt(saint: saint)
                .frame(width: 40, height: 50)
                .clipShape(.rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(loc.string("ui_saint_new"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                Text(saint.name(in: loc.language))
                    .font(.system(.headline))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.primary)
        .padding(12)
        .glassEffect(.regular.tint(saint.tint.opacity(0.4)).interactive(), in: .capsule)
        .padding(.horizontal, 16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

#Preview("Saint cards") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
            ForEach(Saints.all) { saint in
                SaintArt(saint: saint)
                    .aspectRatio(0.8, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 16))
            }
            SaintArt(saint: nil, locked: true)
                .aspectRatio(0.8, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
        }
        .padding()
    }
}
