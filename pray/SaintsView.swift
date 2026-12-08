import SwiftUI

// MARK: - The picture of a card

/// A card drawn like a stained-glass window: the card's color, rays of light, a golden halo
/// and an emblem in the middle (keys of Peter, lily of Joseph, the ark of Noah…)
struct CardArt: View {
    let card: Card?
    var locked = false

    /// The emblems used in the card data (tools/saints, tools/cards) and their symbols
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
        let tint = locked ? Color.gray : (card?.tint ?? .purple)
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
                Image(systemName: locked ? "questionmark" : Self.symbol(card?.symbol ?? ""))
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

// MARK: - The collection

/// All the albums behind the "Collection" tile, each with its own counter
struct CollectionView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app

    var body: some View {
        let collected = app.cardUnlocks.count
        let total = CardCollection.all.count
        ZStack {
            AuroraBackground(tint: Color(red: 0.85, green: 0.65, blue: 0.25))
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text("\(loc.string("ui_unlocked")): \(collected) / \(total)")
                            .font(.headline)
                        ProgressView(value: Double(collected), total: Double(max(total, 1)))
                            .tint(Color(red: 0.95, green: 0.74, blue: 0.30))
                        Text(loc.string("ui_collection_hint"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(16)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))

                    ForEach(CardCategory.allCases) { category in
                        categoryRow(category)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string("ui_collection"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func categoryRow(_ category: CardCategory) -> some View {
        let cards = CardCollection.byCategory[category] ?? []
        let collected = cards.filter { app.cardUnlocks[$0.id] != nil }
        let recent = collected.sorted { (app.cardUnlocks[$0.id] ?? .distantPast) > (app.cardUnlocks[$1.id] ?? .distantPast) }.prefix(3)
        return NavigationLink(value: Route.cards(category)) {
            HStack(spacing: 14) {
                Image(systemName: category.icon)
                    .font(.title3)
                    .frame(width: 46, height: 46)
                    .glassEffect(.regular.tint(category.tint.opacity(0.55)), in: .circle)
                VStack(alignment: .leading, spacing: 6) {
                    Text(loc.string(category.titleKey))
                        .font(.headline)
                    ProgressView(value: Double(collected.count), total: Double(max(cards.count, 1)))
                        .tint(category.tint)
                    Text("\(collected.count) / \(cards.count)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Color.primary.opacity(0.75))
                }
                HStack(spacing: -10) {
                    ForEach(Array(recent)) { card in
                        CardArt(card: card)
                            .frame(width: 26, height: 32)
                            .clipShape(.rect(cornerRadius: 6))
                    }
                }
                .accessibilityHidden(true)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.6))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One album

/// One album: the collected cards in color, the others as question marks
struct CardsView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    let category: CardCategory

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    var body: some View {
        let cards = CardCollection.byCategory[category] ?? []
        let collected = cards.filter { app.cardUnlocks[$0.id] != nil }.count
        ZStack {
            AuroraBackground(tint: category.tint)
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Text("\(loc.string("ui_unlocked")): \(collected) / \(cards.count)")
                            .font(.headline)
                        ProgressView(value: Double(collected), total: Double(max(cards.count, 1)))
                            .tint(category.tint)
                    }
                    .padding(16)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(cards) { card in
                            if app.cardUnlocks[card.id] != nil {
                                NavigationLink(value: Route.card(card.id)) { tile(card, locked: false) }
                                    .buttonStyle(.plain)
                            } else {
                                tile(card, locked: true)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle(loc.string(category.titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tile(_ card: Card, locked: Bool) -> some View {
        VStack(spacing: 6) {
            CardArt(card: card, locked: locked)
                .aspectRatio(0.8, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
            Text(locked ? hint(card) : card.name(in: loc.language))
                .font(.caption2.weight(locked ? .regular : .semibold))
                .foregroundStyle(locked ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(locked ? "\(loc.string("ui_saint_locked")) – \(hint(card))" : card.name(in: loc.language))
    }

    /// A hidden card shows only where it belongs: the memorial of a saint, the book of the Bible,
    /// the number of a pope
    private func hint(_ card: Card) -> String {
        if let date = card.feastDate(in: 2001) { return loc.format(date, Date.FormatStyle().day().month(.wide)) }
        return card.line(in: loc.language)
    }
}

// MARK: - One card

struct CardDetailView: View {
    @Environment(Localizer.self) private var loc
    @Environment(AppState.self) private var app
    let card: Card
    @State private var shareImage: Image?

    var body: some View {
        let language = loc.language
        ZStack {
            AuroraBackground(tint: card.tint)
            ScrollView {
                VStack(spacing: 16) {
                    CardArt(card: card)
                        .frame(width: 220, height: 275)
                        .clipShape(.rect(cornerRadius: 28))
                        .shadow(color: card.tint.opacity(0.4), radius: 20)
                    VStack(spacing: 6) {
                        Text(card.name(in: language))
                            .font(.system(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        if let subtitle = subtitle(language), !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        switch card.category {
                        case .saints:
                            if let date = card.feastDate(in: 2001) {
                                Label("\(loc.string("ui_saint_feast")): \(loc.format(date, Date.FormatStyle().day().month(.wide)))",
                                      systemImage: "calendar")
                            }
                            Label("\(loc.string("ui_saint_patron")): \(card.line(in: language))", systemImage: "hands.and.sparkles")
                        case .popes:
                            Label("\(loc.string("ui_pontificate")): \(card.years)", systemImage: "calendar")
                        case .biblePeople, .bibleEvents:
                            Label(card.line(in: language), systemImage: "book")
                        }
                        Text(card.bio(in: language))
                            .font(.body)
                            .lineSpacing(4)
                        if let date = app.cardUnlocks[card.id] {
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
        .navigationTitle(loc.string(card.category.titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let shareImage {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareImage, message: Text("\(card.name(in: language)) – \(card.bio(in: language))"),
                              preview: SharePreview(card.name(in: language), image: shareImage)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(loc.string("ui_share"))
                }
            }
        }
        .task(id: language) {
            let share = ShareCard(symbol: CardArt.symbol(card.symbol), tint: card.tint, title: card.name(in: language),
                                  subtitle: subtitle(language) ?? "", caption: "Pray")
            let renderer = ImageRenderer(content: share)
            renderer.scale = 3
            if let uiImage = renderer.uiImage { shareImage = Image(uiImage: uiImage) }
        }
    }

    /// Under the name: the years of a saint, the place in the Bible, the number of a pope
    private func subtitle(_ language: AppLanguage) -> String? {
        switch card.category {
        case .saints: card.years
        case .biblePeople, .bibleEvents, .popes: card.line(in: language)
        }
    }
}

// MARK: - A new card

struct CardToast: View {
    @Environment(Localizer.self) private var loc
    let card: Card

    var body: some View {
        HStack(spacing: 12) {
            CardArt(card: card)
                .frame(width: 40, height: 50)
                .clipShape(.rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(loc.string("ui_card_new")) · \(loc.string(card.category.titleKey))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                Text(card.name(in: loc.language))
                    .font(.system(.headline))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.primary)
        .padding(12)
        .glassEffect(.regular.tint(card.tint.opacity(0.4)).interactive(), in: .capsule)
        .padding(.horizontal, 16)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

#Preview("Cards") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
            ForEach(CardCollection.all.prefix(40)) { card in
                CardArt(card: card)
                    .aspectRatio(0.8, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 16))
            }
            CardArt(card: nil, locked: true)
                .aspectRatio(0.8, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
        }
        .padding()
    }
}
